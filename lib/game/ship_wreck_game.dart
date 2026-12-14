import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';

import '../art/ship_25d_painter.dart';
import '../art/ship_look.dart';
import '../data/dialogue_data.dart';
import '../data/factions_data.dart';
import '../data/missions_data.dart';
import '../data/ocean_graph.dart';
import '../data/regions_data.dart';
import '../models/enemy_definition.dart';
import '../models/faction.dart';
import '../models/mission_definition.dart';
import '../models/region_definition.dart';
import '../services/audio_manager.dart';
import '../services/localization.dart';
import '../services/services.dart';
import 'camera3d.dart';
import 'mission_guide.dart';
import 'combat/cannon_projectile.dart';
import 'combat/damage_system.dart';
import 'combat/projectile_renderer.dart';
import 'components/color_grade.dart';
import 'components/sky_backdrop.dart';
import 'components/floating_text.dart';
import 'components/particle_component.dart';
import 'components/storm_overlay.dart';
import 'economy/reward_manager.dart';
import 'game_hud_state.dart';
import 'progression/progression_manager.dart';
import 'mission_sites.dart';
import 'race_manager.dart';
import 'weather.dart';
import 'missions/game_event.dart';
import 'missions/mission_manager.dart';
import 'ships/enemy_ship.dart';
import 'ships/player_ship.dart';
import 'ships/sea_creatures.dart';
import 'ships/ship_component.dart';
import 'spawn_manager.dart';
import 'world/island_component.dart';
import 'world/ocean_world.dart';
import 'world/monster_lair.dart';
import 'world/sea_gate.dart';
import 'world/sea_life.dart';
import 'world/treasure_component.dart';
import '../art/island_art.dart' show IslandKind;
import 'world/world_map.dart';

/// The real-time naval combat game for one sortie in one region.
///
/// Flame owns the world (ocean, islands, ships, projectiles, particles);
/// Flutter widgets observe [hud] and write [input].
class ShipWreckGame extends FlameGame {
  ShipWreckGame({required this.services, required this.region, this.arrivedBy});

  final Services services;
  final RegionDefinition region;

  /// The edge of this sea the captain sailed in through, when arriving by a
  /// cloud gate; null when setting out from port.
  final Compass? arrivedBy;

  final GameHudState hud = GameHudState();
  final PlayerInput input = PlayerInput();
  final ProjectilePool projectiles = ProjectilePool(200);

  /// Every computer-controlled ship: pirates, allies, rogues, bosses.
  final List<EnemyShip> npcs = [];
  final Map<int, ShipComponent> _byUid = {};
  final Set<int> _sunk = {};
  final List<PickupComponent> pickups = [];
  final List<Whirlpool> whirlpools = [];
  final List<Whale> whales = [];

  /// The sky and the storms drifting over the sea.
  late final WeatherSystem weather = WeatherSystem(region);

  /// The ally and cargo missions: far-off ally, crate, drop ring.
  late final MissionSites sites = MissionSites(this);

  /// The race of a racing mission, when one is current.
  late final RaceManager race = RaceManager(this);
  final math.Random _rnd = math.Random();

  late final WorldMap map;

  /// Where the camera looks (follows the player, slightly ahead).
  final Vector2 focus = Vector2.zero();

  /// The ocean, seen through the overhead perspective camera: everything
  /// on the water lives here; ships stand up as camera-facing billboards.
  late final SeaPlane sea = SeaPlane(focus);
  double _sortTimer = 0;
  late final EffectsSystem fx;
  late final RewardManager rewards;
  late final SpawnManager spawner;

  /// Points the way to the current mission's goal.
  late final MissionGuide guide = MissionGuide(this);
  late final PlayerShip player;
  late int quality;

  EnemyShip? boss;
  EnemyShip? lastTargeted;
  bool _ready = false;
  bool _criticalWarned = false;
  int _uid = 0;
  double _shake = 0;
  double _camX = 0, _camY = 0;

  /// World direction the camera looks along; swings round behind the
  /// player's ship when it turns.
  double _look = -math.pi / 2;
  final Vector2 _camPos = Vector2.zero();
  double _lastPx = 0, _lastPy = 0, _distanceAcc = 0;
  double _radarTimer = 0;
  double _treasureTimer = 40;
  double _zoneTimer = 0;

  /// One full day at sea, in seconds of play.
  static const double dayLength = 300;
  bool _wasNight = false;
  Territory? _zone;

  /// Optional ad rewards, each usable once per sortie.
  bool revived = false;
  bool lootDoubled = false;
  double? _victoryTimer;
  double? _defeatTimer;
  final List<MissionCompletion> _pendingCompletions = [];

  AudioManager get audio => services.audio;
  bool get settingsSmartFire => services.profile.settings.aimAssist;
  bool get settingsAutoFire => services.profile.settings.autoFire;
  bool get isReady => _ready;

  int nextUid() => ++_uid;

  /// The player first, then every other ship.
  Iterable<ShipComponent> get allShips sync* {
    yield player;
    yield* npcs;
  }

  ShipComponent? shipByUid(int uid) => _byUid[uid];

  /// Whether [a] and [b] fight each other: by flag, or because one of them
  /// holds a grudge against the other.
  bool hostile(ShipComponent a, ShipComponent b) {
    if (identical(a, b)) return false;
    if (a.grudges.contains(b.uid) || b.grudges.contains(a.uid)) return true;
    return factionsHostile(a.faction, b.faction);
  }

  /// The part of the sea plane on screen, in sea coordinates.
  Rect get seaView => Camera3D.seaView(focus);

  bool isOnScreen(double x, double y, [double margin = 0]) {
    final v = seaView;
    return x > v.left - margin &&
        x < v.right + margin &&
        y > v.top - margin &&
        y < v.bottom + margin;
  }

  /// A sound from somewhere at sea: quieter with distance, silent far away.
  void playSfxAt(Sfx sfx, double x, double y, {double volume = 1}) {
    final dx = x - player.motion.x, dy = y - player.motion.y;
    final d = math.sqrt(dx * dx + dy * dy);
    if (d > 1100) return;
    audio.playSfx(sfx, volume: volume * (1 - 0.75 * d / 1100));
  }

  @override
  Color backgroundColor() => region.deepWater;

  @override
  Future<void> onLoad() async {
    final profile = services.profile;
    final prog = profile.progression;
    quality = profile.settings.graphicsQuality;
    map = WorldMap.generate(region);
    rewards = RewardManager(
      grantCoins: prog.currency.earn,
      grantXp: (xp) {
        if (prog.addXp(xp) > 0) _onLevelUp();
      },
    );
    final cap = const [260, 450, 700][quality.clamp(0, 2)];
    fx = EffectsSystem(
      below: ParticleLayer(cap, priority: 2),
      above: ParticleLayer(cap ~/ 2 + 80, priority: 510),
      quality: quality,
    );

    world.add(sea);
    sea.add(WaterComponent(region, map));
    for (final l in map.lairs) {
      sea.add(MonsterLairComponent(l));
    }
    for (final g in map.gates) {
      sea.add(SeaGateComponent(g, standing: false));
      sea.add(SeaGateComponent(g, standing: true));
    }
    sea.addAll([
      fx.below,
      fx.above,
      ProjectileRenderer(projectiles),
      GuideArrow(),
      GuideMarker(),
    ]);
    _addSeaLife();

    // Through a gate the captain appears just inside the matching edge,
    // already under way; otherwise at the port.
    final entryGate = arrivedBy == null ? null : map.gateOn(arrivedBy!);
    final spawn = entryGate == null
        ? (map.spawnX, map.spawnY)
        : entryGate.inside(SeaGate.arrivalDepth);
    final stats = prog.activeStats;
    var hp = prog.activeHealth;
    if (hp < 1) hp = stats.maxHealth * 0.25;
    final shipId = prog.data.selectedShipId;
    player = PlayerShip(
      def: prog.activeShip,
      // Dressed for its upgrades: more masts, skull sails, gold armour.
      style: ShipLook.style(prog.activeShip, prog.shipUpgradesOf(shipId)),
      stats: stats,
      guns: [
        for (final m in prog.activeShip.mounts)
          for (var i = 0; i < prog.activeShip.slotsAt(m); i++)
            if (prog.mountedWeapon(shipId, m, i) case final w?)
              MountGun(
                mount: m,
                slot: i,
                slotsInMount: prog.activeShip.slotsAt(m),
                weapon: w,
                stats: prog.mountStats(shipId, m, i),
                shots: prog.mountShots(shipId, m, i),
              ),
      ],
      x: spawn.$1,
      y: spawn.$2,
      health: hp,
      uid: nextUid(),
    );
    if (entryGate != null) {
      player.motion.heading = entryGate.side.inwardHeading;
      player.motion.speed = player.motion.maxSpeed * 0.6;
    }
    sea.add(player);
    _byUid[player.uid] = player;
    _streamIslands(0, force: true);
    if (quality > 0) {
      sea.add(SeagullFlock(quality == 2 ? 4 : 3, map.portX, map.portY));
    }
    sea.add(weather);
    camera.viewport.add(StormOverlay());
    camera.viewport.add(ColorGrade());

    _camX = _lastPx = spawn.$1;
    _camY = _lastPy = spawn.$2;
    focus.setValues(_camX, _camY);
    _look = player.motion.heading;
    Camera3D.yaw = -math.pi / 2 - _look;
    camera.backdrop.add(SkyBackdrop());
    camera.viewfinder
      ..anchor = Anchor.center
      ..position = Vector2(_camX, _camY - Camera3D.offsetDown);

    final now = DateTime.now();
    SceneLight.phase = (now.hour + now.minute / 60) / 24;
    _wasNight = SceneLight.night > 0.6;
    spawner = SpawnManager(this)..populate();
    for (var i = 0; i < 3; i++) {
      _spawnTreasure(map.portX, map.portY, 450, 1500);
    }
    // More scattered across the wider sea to explore for.
    for (var i = 0; i < 12; i++) {
      _spawnTreasure(map.portX, map.portY, 1800, map.size * 0.45);
    }
    // Each monster sits on a hoard: rich chests for the captain who dares.
    for (final l in map.lairs) {
      for (var i = 0; i < 2; i++) {
        final a = _rnd.nextDouble() * math.pi * 2;
        final d = l.radius * (0.25 + 0.3 * _rnd.nextDouble());
        _addPickup(
          PickupKind.chest,
          l.x + math.cos(a) * d,
          l.y + math.sin(a) * d,
          (region.treasureReward * (2.5 + _rnd.nextDouble())).round(),
        );
      }
    }
    // Wreck loot left in the water on earlier voyages.
    for (final w
        in profile.data.wreckLoot[region.id] ?? const <List<double>>[]) {
      _addPickup(PickupKind.wreck, w[0], w[1], w[2].round());
    }

    // onLoad runs inside GameWidget's layout; touch Flutter-observed state
    // only after the current frame has finished building.
    await Future<void>.delayed(Duration.zero);
    hud.maxHealth.value = stats.maxHealth;
    hud.health.value = player.health.current;
    hud.coins.value = profile.data.coins;
    hud.level.value = profile.data.level;
    hud.isNight.value = _wasNight;
    _refreshMission();
    _ensureMissionSpawns();
    _checkCritical();

    audio.playMusic(MusicTrack.battle);
    audio.playAmbience(Ambience.ocean);
    services.dialogue.say(DialogueEvent.missionStart, ignoreCooldown: true);
    _ready = true;
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    // Ships read big in the foreground, like an arcade naval game.
    final zoom = (size.x / 370).clamp(0.7, 2.0);
    camera.viewfinder.zoom = zoom;
    Camera3D.configure(size, zoom);
  }

  @override
  void update(double dt) {
    final step = math.min(dt, 1 / 30);
    super.update(step);
    if (!_ready) return;
    _streamIslands(step);
    _projectileStep(step);
    _separateShips();
    _depthSort(step);
    spawner.update(step);
    race.update(step);
    sites.update(step);
    npcs.removeWhere((e) {
      if (!e.isRemoved) return false;
      _byUid.remove(e.uid);
      return true;
    });
    _zoneUpdate(step);
    _gateUpdate(step);
    _advanceDay(step);
    _treasureUpdate(step);
    _cameraUpdate(step);
    _trackDistance();
    guide.update(step);
    _hudUpdate(step);
    _phaseTimers(step);
  }

  // ------------------------------------------------------------ combat

  void _projectileStep(double dt) {
    final p = projectiles;
    p.step(dt, map.size, (i) {
      if (quality > 0 || _rnd.nextBool()) {
        if (isOnScreen(p.x[i], p.y[i], 40)) fx.splash(p.x[i], p.y[i]);
      }
    });
    for (var i = 0; i < p.capacity; i++) {
      if (!p.active[i]) continue;
      final x = p.x[i], y = p.y[i], owner = p.owner[i];
      // A ball hits the first ship whose hull it touches, whoever's it is;
      // only the ship that fired it is safe. The spot it passed through
      // this frame is checked too, so a fast ball cannot skip a thin hull.
      final px = x - p.vx[i] * dt * 0.5, py = y - p.vy[i] * dt * 0.5;
      for (final s in allShips) {
        if (!s.alive || s.uid == owner) continue;
        if (s.hullContains(x, y) || s.hullContains(px, py)) {
          _hitShip(s, i);
          break;
        }
      }
      if (p.active[i] && p.progress(i) > 0.05) {
        // Shot flies over a castle's low island, so the castle in the middle
        // can be hit and can shoot out; every other island stops a ball.
        final o = map.obstacleAt(x, y, -8);
        if (o != null && o.kind != IslandKind.castle) {
          p.kill(i);
          if (isOnScreen(x, y, 40)) fx.splash(x, y);
        }
      }
    }
  }

  void _hitShip(ShipComponent target, int i) {
    final p = projectiles;
    final dmg = p.damage[i], splash = p.splash[i], x = p.x[i], y = p.y[i];
    final owner = p.owner[i];
    final effect = p.effectOf(i);
    // The ball is consumed on its first contact: one hit per projectile.
    p.kill(i);
    final byPlayer = owner == player.uid;
    if (byPlayer && target is EnemyShip) lastTargeted = target;
    final r = target.hit(dmg, attacker: owner);
    target.applyEffect(effect, owner);
    final seen = isOnScreen(x, y, 40);
    if (r.dealt > 0 && seen && !identical(target, player)) {
      _floating(
        '${r.dealt.round()}',
        x,
        y - 10,
        byPlayer ? const Color(0xFFFFF59D) : const Color(0xCCFFFFFF),
        byPlayer ? 15 : 12,
      );
    }
    if (seen) {
      fx.woodHit(x, y);
      if (splash <= 0 && quality > 0) {
        // A small blast on the planks and water thrown up beside the hull.
        fx.explosion(x, y, scale: 0.3);
        fx.splash(x, y);
      }
      if (!identical(target, player)) {
        playSfxAt(Sfx.impactWood, x, y, volume: byPlayer ? 0.6 : 0.35);
      }
    }
    if (splash > 0) {
      if (seen) fx.explosion(x, y, scale: 0.55);
      for (final o in allShips.toList()) {
        if (identical(o, target) || !o.alive || o.uid == owner) continue;
        final dx = o.motion.x - x, dy = o.motion.y - y, rr = splash + o.radius;
        if (dx * dx + dy * dy < rr * rr) {
          o.hit(dmg * 0.6, attacker: owner);
          o.applyEffect(effect, owner);
        }
      }
    }
  }

  /// Every hit the player takes, from cannonballs, splash or fire.
  void onPlayerDamaged(DamageResult r) {
    if (r.dealt <= 0) return;
    hud.health.value = player.health.current;
    final x = player.motion.x, y = player.motion.y;
    if (player.burning && r.dealt < 6) {
      _floating(
        '-${r.dealt.round()}',
        x + 14,
        y - 20,
        const Color(0xFFFFAB40),
        13,
      );
    } else {
      hud.damagePulse.value++;
      _floating('-${r.dealt.round()}', x, y - 12, const Color(0xFFFF5252), 16);
      fx.woodHit(x, y);
      audio.playSfx(Sfx.impactWood);
      addShake(5);
      services.vibrate();
    }
    if (player.alive) {
      services.dialogue.say(DialogueEvent.playerDamaged);
      _checkCritical();
    }
  }

  /// Fire damage ticks show as small orange numbers.
  void onBurnDamage(ShipComponent s, double dealt) {
    if (identical(s, player) || !isOnScreen(s.motion.x, s.motion.y)) return;
    _floating(
      '${dealt.round()}',
      s.motion.x + 12,
      s.motion.y - 18,
      const Color(0xFFFFAB40),
      12,
    );
  }

  /// An allied ship the player kept hitting now fights them.
  void onAllyTurned(EnemyShip e) {
    _floating(
      'Traitor!',
      e.motion.x,
      e.motion.y - 40,
      const Color(0xFF42A5F5),
      18,
    );
    hud.banner.value = BannerInfo(
      '${factionDef(e.faction).name} turned against you!',
      danger: true,
    );
  }

  void _checkCritical() {
    final f = player.health.fraction;
    if (f < 0.3 && player.alive) {
      hud.critical.value = true;
      if (!_criticalWarned) {
        _criticalWarned = true;
        services.dialogue.say(DialogueEvent.lowHealth);
        audio.playSfx(Sfx.warning);
        services.vibrate(heavy: true);
      }
    } else if (f > 0.45) {
      hud.critical.value = false;
      _criticalWarned = false;
    }
  }

  void _separateShips() {
    final n = npcs.length;
    for (var i = -1; i < n; i++) {
      final a = i < 0 ? player : npcs[i];
      if (!a.alive) continue;
      for (var j = i + 1; j < n; j++) {
        final b = npcs[j];
        if (!b.alive) continue;
        final dx = b.motion.x - a.motion.x, dy = b.motion.y - a.motion.y;
        final minD = (a.radius + b.radius) * 0.85;
        final d2 = dx * dx + dy * dy;
        if (d2 >= minD * minD || d2 < 1e-6) continue;
        final d = math.sqrt(d2);
        final over = (minD - d) / 2;
        final nx = dx / d, ny = dy / d;
        a.motion
          ..x -= nx * over
          ..y -= ny * over
          ..speed *= 0.97;
        b.motion
          ..x += nx * over
          ..y += ny * over
          ..speed *= 0.97;
      }
    }
  }

  /// Nearer ships (further down the sea) draw over farther ones.
  void _depthSort(double dt) {
    _sortTimer -= dt;
    if (_sortTimer > 0) return;
    _sortTimer = 0.1;
    final ships = allShips.toList()
      ..sort(
        (a, b) => Camera3D.toView(
          a.motion.x,
          a.motion.y,
        ).dy.compareTo(Camera3D.toView(b.motion.x, b.motion.y).dy),
      );
    for (var i = 0; i < ships.length; i++) {
      final p = 100 + (i < 390 ? i : 390);
      if (ships[i].priority != p) ships[i].priority = p;
    }
  }

  void addShake(double amount) => _shake = math.min(14, _shake + amount);

  void onPlayerFired() => services.dialogue.say(DialogueEvent.cannonFire);

  // ------------------------------------------------------------ events

  void addEnemy(EnemyShip e) {
    npcs.add(e);
    _byUid[e.uid] = e;
    sea.add(e);
  }

  void onEnemySpotted(EnemyShip e) {
    if (!e.isBoss) services.dialogue.say(DialogueEvent.enemySpotted);
  }

  void onBossSpawned(EnemyShip b) {
    boss = b;
    hud.boss.value = TargetInfo(b.def.name, 1, true);
    services.dialogue.say(DialogueEvent.bossIntro);
    audio.playSfx(Sfx.warning);
    services.vibrate(heavy: true);
  }

  void onBossEnraged(EnemyShip b) {
    services.dialogue.say(DialogueEvent.bossHalfHealth);
    addShake(6);
  }

  /// Coins a sunk ship is worth in this region.
  int lootValue(EnemyDefinition def) =>
      (def.coinReward *
              (1 + 0.35 * region.index) *
              (1 + (spawner.experience - 1).clamp(0.0, 2.0) * 0.7))
          .round();

  /// Coins paid at once when the player sinks a ship; the rest of its
  /// treasure floats in the wreck, waiting to be collected.
  int bountyFor(EnemyDefinition def) => (lootValue(def) * 0.5).round();

  void onShipSunk(EnemyShip e) {
    // One wreck per ship, however many times its sinking is reported.
    if (!_sunk.add(e.uid)) return;
    final def = e.def;
    final x = e.motion.x, y = e.motion.y;
    final seen = isOnScreen(x, y, 80);
    if (seen) {
      fx.explosion(x, y, scale: e.isBoss ? 2.2 : 0.9 + def.style.length / 160);
    }
    playSfxAt(Sfx.explosion, x, y);
    playSfxAt(Sfx.shipSink, x, y, volume: 0.7);
    if (seen) addShake(e.isBoss ? 12 : 6);

    // The wreck's treasure stays in the water for whoever sails by.
    final byPlayer =
        e.killerUid == player.uid || (e.isBoss && e.damagedByPlayer);
    final share = byPlayer ? 0.5 + _rnd.nextDouble() * 0.2 : 0.7;
    _addPickup(
      PickupKind.wreck,
      x + _rnd.nextDouble() * 20 - 10,
      y + _rnd.nextDouble() * 20 - 10,
      math.max(5, (lootValue(def) * share).round()),
    );
    if (!byPlayer) {
      if (seen && e.faction == Faction.guard) {
        _floating('Ally lost', x, y - 30, const Color(0xFF90CAF9), 16);
      }
      return;
    }
    // No bounty for sinking an ally.
    if (!factionsHostile(e.faction, Faction.player)) return;
    services.vibrate(heavy: e.isBoss);
    final got = rewards.rewardEnemyKill(
      e.uid,
      coins: bountyFor(def),
      xp: def.xpReward,
    );
    if (got == null) return;
    final profile = services.profile;
    profile.data.totalKills++;
    spawner.sortieKills++;
    _floating('+$got', x, y - 30, const Color(0xFFFFD54F), 20);
    fx.coinBurst(x, y);
    audio.playSfx(Sfx.coin);
    if (e.isBoss) {
      profile.data.bossesDefeated++;
      hud.boss.value = null;
      services.dialogue.say(DialogueEvent.bossDefeated);
      if (def.id == 'boss_king') {
        profile.data.flags['king'] = true;
        services.dialogue.say(DialogueEvent.becameKing);
      }
      for (var k = 0; k < 4; k++) {
        _addPickup(
          PickupKind.barrel,
          x + _rnd.nextDouble() * 80 - 40,
          y + _rnd.nextDouble() * 80 - 40,
          (25 * (1 + region.index * 0.3)).round(),
          lifetime: 30,
        );
      }
    } else {
      services.dialogue.say(DialogueEvent.enemyDestroyed);
    }
    final done = profile.dispatch(
      GameEvent.enemyDestroyed(
        def.type,
        bossId: e.isBoss ? def.id : null,
        nearHarbor: spawner.isNearHarbor(x, y),
      ),
      save: false,
    );
    profile.commit();
    _handleCompletions(done);
  }

  void onPickupCollected(PickupComponent p) {
    final profile = services.profile;
    final x = p.position.x, y = p.position.y;
    fx.coinBurst(x, y, count: p.kind == PickupKind.chest ? 18 : 8);
    if (p.kind == PickupKind.chest) {
      final got = rewards.rewardTreasure(p.uid, p.coins);
      if (got == null) return;
      profile.data.treasuresFound++;
      audio.playSfx(Sfx.treasureOpen);
      services.dialogue.say(DialogueEvent.treasureFound);
      _floating('+$got', x, y - 26, const Color(0xFFFFD54F), 22);
      final done = profile.dispatch(GameEvent.treasureCollected(), save: false);
      if (p.rare) {
        _floating('Rare treasure!', x, y - 54, const Color(0xFFFFE57F), 22);
        done.addAll(
          profile.dispatch(
            GameEvent.landmarkFound(LandmarkKind.rareTreasure),
            save: false,
          ),
        );
      }
      profile.commit();
      _handleCompletions(done);
    } else {
      final got = rewards.rewardPickup(p.uid, p.coins);
      if (got == null) return;
      audio.playSfx(p.kind == PickupKind.wreck ? Sfx.treasureOpen : Sfx.coin);
      _floating('+$got', x, y - 20, const Color(0xFFFFD54F), 16);
      var done = const <MissionCompletion>[];
      if (p.kind == PickupKind.wreck) {
        _saveWrecks();
        done = profile.dispatch(GameEvent.wreckLooted(), save: false);
      }
      profile.commit();
      _handleCompletions(done);
    }
  }

  void onPlayerKilled() {
    final prog = services.profile.progression;
    fx.explosion(player.motion.x, player.motion.y, scale: 1.6);
    audio.playSfx(Sfx.explosion);
    audio.playSfx(Sfx.shipSink);
    addShake(12);
    services.vibrate(heavy: true);
    services.dialogue.say(DialogueEvent.playerDefeated);
    hud.health.value = 0;
    hud.critical.value = false;
    input.reset();
    prog.setHealth(prog.data.selectedShipId, 0);
    prog.salvageAfterDefeat(prog.data.selectedShipId);
    _saveWrecks();
    services.profile.commit();
    _defeatTimer = 2.6;
  }

  /// Ad reward: the ship rises from the wreck with half its hull and a few
  /// seconds of protection, and the battle continues. Once per voyage.
  bool revivePlayer() {
    if (revived || player.alive || hud.phase.value != GamePhase.defeat) {
      return false;
    }
    revived = true;
    final prog = services.profile.progression;
    final hp = player.health.max * 0.5;
    player.revive(hp);
    prog.setHealth(prog.data.selectedShipId, hp);
    services.profile.commit();
    // Clear cannonballs already flying at the wreck.
    for (var i = 0; i < projectiles.capacity; i++) {
      if (!projectiles.active[i]) continue;
      final dx = projectiles.x[i] - player.motion.x;
      final dy = projectiles.y[i] - player.motion.y;
      if (dx * dx + dy * dy < 500 * 500) projectiles.kill(i);
    }
    hud.health.value = hp;
    _criticalWarned = false;
    _checkCritical();
    _floating(
      'REVIVED!',
      player.motion.x,
      player.motion.y - 60,
      const Color(0xFF80DEEA),
      24,
    );
    input.reset();
    hud.phase.value = GamePhase.playing;
    resumeEngine();
    audio.resume();
    audio.playMusic(MusicTrack.battle);
    return true;
  }

  /// Ad reward: pays the coins earned this voyage a second time. Once per
  /// voyage; returns the coins added.
  int doubleLoot() {
    if (lootDoubled) return 0;
    lootDoubled = true;
    final extra = services.profile.progression.currency.earn(
      rewards.sessionCoins,
    );
    rewards.sessionCoins += extra;
    hud.coins.value = services.profile.data.coins;
    services.profile.commit();
    return extra;
  }

  void _onLevelUp() {
    hud.level.value = services.profile.data.level;
    audio.playSfx(Sfx.upgrade);
    _floating(
      'LEVEL ${services.profile.data.level}!',
      player.motion.x,
      player.motion.y - 60,
      const Color(0xFF80DEEA),
      22,
    );
  }

  void _handleCompletions(List<MissionCompletion> done) {
    if (done.isEmpty) return;
    _pendingCompletions.addAll(done);
    audio.playSfx(Sfx.victory);
    services.dialogue.say(DialogueEvent.missionComplete);
    if (services.profile.pendingRegionUnlocks.isNotEmpty) {
      services.dialogue.say(DialogueEvent.regionUnlocked);
    }
    _refreshMission();
    _ensureMissionSpawns();
    _victoryTimer ??= 1.6;
  }

  // ---------------------------------------------------- island streaming

  final Map<int, IslandComponent> _islands = {};
  double _islandTimer = 0;

  /// The seas are wide, so islands are drawn up only while the player is
  /// within sight of them and let go again once left far behind. (Hits and
  /// radar use the map's own list, so they never depend on this.)
  void _streamIslands(double dt, {bool force = false}) {
    _islandTimer -= dt;
    if (!force && _islandTimer > 0) return;
    _islandTimer = 0.4;
    final load = Camera3D.farDy + 800, drop = load + 1400;
    final p = player.motion;
    for (var i = 0; i < map.obstacles.length; i++) {
      final o = map.obstacles[i];
      final dx = o.x - p.x, dy = o.y - p.y;
      final d2 = dx * dx + dy * dy;
      final have = _islands[i];
      final reach = o.artRadius * 2.6;
      if (have == null) {
        final r = load + reach;
        if (d2 < r * r) {
          final island = IslandComponent(
            o,
            region,
            isHarbor: o.seed == WorldMap.harborSeed,
          );
          _islands[i] = island;
          sea.add(island);
        }
      } else {
        final r = drop + reach;
        if (d2 > r * r) {
          have.removeFromParent();
          _islands.remove(i);
        }
      }
    }
  }

  // ------------------------------------------------- landmarks and races

  /// A volcano, a whale or a rare chest was found.
  void onLandmarkFound(LandmarkKind kind, double x, double y) {
    final (text, color) = switch (kind) {
      LandmarkKind.volcano => (
        'Smoking volcano found!',
        const Color(0xFFFF9E40),
      ),
      LandmarkKind.whales => ('Whale spotted!', const Color(0xFF80DEEA)),
      LandmarkKind.rareTreasure => ('Rare treasure!', const Color(0xFFFFD54F)),
    };
    _floating(text, x, y - 50, color, 20);
    audio.playSfx(Sfx.treasureOpen);
    final done = services.profile.dispatch(
      GameEvent.landmarkFound(kind),
      save: false,
    );
    services.profile.commit();
    _handleCompletions(done);
  }

  /// The player reached the waiting ally.
  void onAllyMet() {
    audio.playSfx(Sfx.victory);
    final done = services.profile.dispatch(GameEvent.allyMet(), save: false);
    services.profile.commit();
    _handleCompletions(done);
  }

  /// The cargo was dropped at its destination.
  void onCargoDelivered() {
    audio.playSfx(Sfx.victory);
    final done = services.profile.dispatch(
      GameEvent.cargoDelivered(),
      save: false,
    );
    services.profile.commit();
    _handleCompletions(done);
  }

  /// An enemy captain has been beaten and strikes his colours.
  void onCaptainBeaten(CaptainShip c) {
    audio.playSfx(Sfx.warning);
    hud.banner.value = BannerInfo(
      'The captain surrenders! Sail alongside him to take him prisoner, before he escapes!',
    );
    _floating(
      'Surrender!',
      c.motion.x,
      c.motion.y - 40,
      const Color(0xFFFFFFFF),
      20,
    );
  }

  /// The player's crew boarded the beaten captain and took him prisoner.
  void onCaptainTaken(CaptainShip c) {
    final x = c.motion.x, y = c.motion.y;
    _sunk.add(c.uid);
    c.removeFromParent();
    fx.coinBurst(x, y, count: 18);
    audio.playSfx(Sfx.victory);
    services.vibrate();
    final got = rewards.rewardEnemyKill(
      c.uid,
      coins: bountyFor(c.def) * 2,
      xp: c.def.xpReward,
    );
    if (got != null) {
      _floating(
        'Captain captured! +$got',
        x,
        y - 30,
        const Color(0xFFFFD54F),
        22,
      );
    }
    final profile = services.profile;
    profile.data.totalKills++;
    final done = profile.dispatch(GameEvent.captainTaken(), save: false);
    profile.commit();
    _handleCompletions(done);
  }

  /// The captured captain was set free.
  void onCaptainRescued() {
    audio.playSfx(Sfx.victory);
    final done = services.profile.dispatch(
      GameEvent.captainRescued(),
      save: false,
    );
    services.profile.commit();
    _handleCompletions(done);
  }

  /// A whirlpool set by a mission: it stays until the mission is over.
  Whirlpool addWhirlpool(double x, double y, {double radius = 140}) {
    final w = Whirlpool(x, y, radius: radius, cycles: false);
    whirlpools.add(w);
    sea.add(w);
    return w;
  }

  void removeWhirlpool(Whirlpool w) {
    whirlpools.remove(w);
    w.removeFromParent();
  }

  /// The player crossed the finish line first.
  void onRaceWon() {
    audio.playSfx(Sfx.victory);
    final done = services.profile.dispatch(GameEvent.raceWon(), save: false);
    services.profile.commit();
    _handleCompletions(done);
  }

  /// Puts a mission's special goals in the water: the rare chests a
  /// treasure hunt asks for, out in the far reaches of the sea.
  void _ensureMissionSpawns() {
    final profile = services.profile;
    final m = profile.missions.currentMission;
    if (m == null ||
        m.regionId != region.id ||
        m.objective != MissionObjective.discover ||
        m.landmark != LandmarkKind.rareTreasure) {
      return;
    }
    final have = pickups.where((p) => p.rare && !p.collected).toList();
    var need = m.target - profile.missions.progressOf(m) - have.length;
    for (var tries = 0; need > 0 && tries < 40; tries++) {
      final at = map.randomOpenPoint(
        _rnd,
        map.portX,
        map.portY,
        map.size * 0.25,
        map.size * 0.44,
        pad: 110,
      );
      if (at == null) continue;
      // Far from any other rare chest, so each is a journey.
      final apart = have.every(
        (p) =>
            (p.position.x - at.$1).abs() + (p.position.y - at.$2).abs() > 4500,
      );
      if (!apart) continue;
      final coins = (region.treasureReward * (5 + _rnd.nextDouble() * 2))
          .round();
      _addPickup(PickupKind.chest, at.$1, at.$2, coins, rare: true);
      have.add(pickups.last);
      need--;
    }
  }

  // -------------------------------------------------------------- world

  /// Whirlpools in open water away from the harbour, whales, sharks,
  /// dolphins, turtles, kelp and old wrecks.
  void _addSeaLife() {
    final rnd = math.Random(region.seed * 7 + 3);
    // A wider sea holds more of everything.
    final pools = 3 + (region.index >= 2 ? 1 : 0) + (region.index >= 5 ? 1 : 0);
    for (var i = 0; i < pools; i++) {
      for (var tries = 0; tries < 20; tries++) {
        final p = map.randomOpenPoint(
          rnd,
          map.portX,
          map.portY,
          1000,
          map.size * 0.45,
          pad: 260,
        );
        if (p == null) continue;
        final w = Whirlpool(
          p.$1,
          p.$2,
          radius: 105 + math.min(region.index, 4) * 8.0,
        );
        whirlpools.add(w);
        sea.add(w);
        break;
      }
    }
    for (var i = 0; i < 8 + region.index; i++) {
      final p = map.randomOpenPoint(
        rnd,
        map.portX,
        map.portY,
        700,
        map.size * 0.45,
      );
      if (p != null) {
        final whale = Whale(p.$1, p.$2, rnd.nextDouble() * math.pi * 2);
        whales.add(whale);
        sea.add(whale);
      }
    }
    final volcano = map.volcano;
    if (volcano != null) sea.add(VolcanoLandmark(volcano.x, volcano.y));
    sea.addAll([SeaScenery(), SeaCreatures()]);
  }

  /// Remembers this region's floating wreck loot so it is still there on
  /// the next voyage.
  void _saveWrecks() {
    final list = [
      for (final p in pickups)
        if (p.kind == PickupKind.wreck && !p.collected)
          [p.position.x, p.position.y, p.coins.toDouble()],
    ];
    // Keep the richest wrecks if the sea gets crowded.
    list.sort((a, b) => b[2].compareTo(a[2]));
    services.profile.data.wreckLoot[region.id] = list.take(30).toList();
  }

  /// Moves the sun; the voyage starts at the phone's time of day.
  void _advanceDay(double dt) {
    SceneLight.phase = (SceneLight.phase + dt / dayLength) % 1.0;
    final night = SceneLight.night > 0.6;
    if (night != _wasNight) {
      _wasNight = night;
      hud.isNight.value = night;
      hud.banner.value = BannerInfo(
        night ? 'Night falls over the sea' : 'Dawn breaks',
      );
    }
  }

  bool _inLair = false;
  double _gateHint = 0;
  String? _gateHintFor;

  /// Whether the ocean beyond [g] has been unlocked.
  bool isGateOpen(SeaGate g) =>
      services.profile.progression.isRegionUnlocked(g.toRegionId);

  /// Sailing into a cloud gate takes the ship to the neighbouring ocean; a
  /// sealed gate says what opens it.
  void _gateUpdate(double dt) {
    if (_gateHint > 0) _gateHint -= dt;
    if (hud.phase.value != GamePhase.playing || hud.gateTravel.value != null) {
      return;
    }
    final px = player.motion.x, py = player.motion.y;
    for (final g in map.gates) {
      final (along, depth) = g.frame(px, py, map.size);
      if (along.abs() > SeaGate.halfWidth + 500 || depth > 1100) continue;
      final open = isGateOpen(g);
      if (open && g.passes(px, py, map.size)) {
        hud.banner.value = BannerInfo(
          'Sailing into ${regionById(g.toRegionId).name}…',
        );
        hud.gateTravel.value = GateCrossing(g.toRegionId, g.side.opposite);
        return;
      }
      // A word as the gate comes into reach, once per gate.
      if (_gateHint <= 0 && depth < 800 && along.abs() < SeaGate.halfWidth) {
        if (_gateHintFor == g.toRegionId) continue;
        _gateHintFor = g.toRegionId;
        _gateHint = 6;
        final to = regionById(g.toRegionId);
        if (open) {
          hud.banner.value = BannerInfo(
            '${g.side.label} gate: sail through to ${to.name}',
          );
        } else {
          final req = to.requiredMissionId == null
              ? null
              : missionById(to.requiredMissionId!);
          hud.banner.value = BannerInfo(
            req == null
                ? '${to.name} is still sealed'
                : '${to.name} is sealed — finish "${req.title}" to open it',
            danger: true,
          );
        }
      }
    }
  }

  /// Announces entering and leaving faction waters.
  void _zoneUpdate(double dt) {
    _zoneTimer -= dt;
    if (_zoneTimer > 0) return;
    _zoneTimer = 0.5;
    // A monster's lair is announced the moment the ship sails into it.
    final lair = map.lairAt(player.motion.x, player.motion.y, 1.05);
    if (lair != null && !_inLair) {
      hud.banner.value = BannerInfo(
        'You are in a sea monster\'s lair! Turn back, or fight!',
        danger: true,
      );
      audio.playSfx(Sfx.warning);
    }
    _inLair = lair != null;
    final z = map.territoryAt(player.motion.x, player.motion.y);
    if (identical(z, _zone)) return;
    final was = _zone;
    _zone = z;
    if (z == null) {
      if (was != null && was.faction != Faction.guard) {
        hud.banner.value = BannerInfo('Open sea');
      }
      return;
    }
    final f = factionDef(z.faction);
    hud.banner.value = switch (f.kind) {
      FactionKind.ally => BannerInfo('${f.name} waters — allies nearby'),
      FactionKind.titan => BannerInfo(
        '${f.name} lair — too strong to fight alone!',
        danger: true,
      ),
      _ => BannerInfo('Entering ${f.name} waters', danger: true),
    };
  }

  void _addPickup(
    PickupKind kind,
    double x,
    double y,
    int coins, {
    double? lifetime,
    bool rare = false,
  }) {
    final p = PickupComponent(
      kind: kind,
      uid: nextUid(),
      coins: coins,
      x: x,
      y: y,
      lifetime: lifetime,
      rare: rare,
    );
    pickups.add(p);
    sea.add(p);
  }

  void _spawnTreasure(double cx, double cy, double minD, double maxD) {
    final at = map.randomOpenPoint(_rnd, cx, cy, minD, maxD, pad: 60);
    if (at == null) return;
    final coins = (region.treasureReward * (0.8 + _rnd.nextDouble() * 0.5))
        .round();
    _addPickup(PickupKind.chest, at.$1, at.$2, coins);
  }

  void _treasureUpdate(double dt) {
    _treasureTimer -= dt;
    if (_treasureTimer > 0) return;
    _treasureTimer = 40;
    final chests = pickups
        .where((p) => p.kind == PickupKind.chest && !p.collected)
        .length;
    if (chests < 9) _spawnTreasure(player.motion.x, player.motion.y, 600, 1400);
  }

  void _cameraUpdate(double dt) {
    final m = player.motion;
    final tx = m.x + m.vx * 0.35, ty = m.y + m.vy * 0.35;
    final k = 1 - math.exp(-4 * dt);
    _camX += (tx - _camX) * k;
    _camY += (ty - _camY) * k;
    var sx = 0.0, sy = 0.0;
    if (_shake > 0.05) {
      sx = (_rnd.nextDouble() - 0.5) * 2 * _shake;
      sy = (_rnd.nextDouble() - 0.5) * 2 * _shake;
      _shake *= math.exp(-9 * dt);
    }
    focus.setValues(_camX, _camY);
    // Swing round behind the ship, settling dead astern so the stern is
    // seen square on rather than at a slant.
    var turn = m.heading - _look;
    turn = math.atan2(math.sin(turn), math.cos(turn));
    _look += turn * (1 - math.exp(-2.6 * dt));
    Camera3D.yaw = -math.pi / 2 - _look;
    // The player sits below the screen centre; the horizon near the top.
    // Viewfinder.position returns a copy; assign through the setter.
    camera.viewfinder.position = _camPos
      ..setValues(_camX + sx, _camY - Camera3D.offsetDown + sy);
  }

  void _trackDistance() {
    final m = player.motion;
    final dx = m.x - _lastPx, dy = m.y - _lastPy;
    _lastPx = m.x;
    _lastPy = m.y;
    if (!player.alive) return;
    _distanceAcc += math.sqrt(dx * dx + dy * dy);
    if (_distanceAcc >= 60) {
      final d = _distanceAcc;
      _distanceAcc = 0;
      final profile = services.profile;
      profile.data.distanceSailed += d;
      final done = profile.dispatch(GameEvent.distanceSailed(d));
      _handleCompletions(done);
      _refreshMissionProgress();
    }
  }

  // ---------------------------------------------------------------- HUD

  void _refreshMission() {
    final m = services.profile.missions.currentMission;
    if (m == null) {
      hud.missionTitle.value = 'All missions complete! 👑';
      hud.missionProgress.value = '';
      return;
    }
    hud.missionTitle.value = m.title;
    _refreshMissionProgress();
  }

  void _refreshMissionProgress() {
    final missions = services.profile.missions;
    final m = missions.currentMission;
    if (m == null) return;
    final p = missions.progressOf(m);
    hud.missionFraction.value = m.target <= 0
        ? 0
        : (p / m.target).clamp(0.0, 1.0).toDouble();
    final text = m.target >= 100
        ? '${(p * 100 / m.target).floor()}%'
        : '$p/${m.target}';
    hud.missionObjective.value = m.regionId == region.id
        ? m.description
        : 'In ${_regionName(m.regionId)}: ${m.description}';
    hud.missionProgress.value = m.regionId == region.id
        ? text
        : '$text  •  ${_regionName(m.regionId)}';
  }

  String _regionName(String id) => L.t(regionById(id).name);

  void _hudUpdate(double dt) {
    final data = services.profile.data;
    if (hud.coins.value != data.coins) hud.coins.value = data.coins;
    hud.xp.value = (data.xp / ProgressionManager.xpToNext(data.level)).clamp(
      0.0,
      1.0,
    );
    hud.reload.value = (player.readiness * 20).round() / 20;
    hud.special.value = (player.specialAttack.readiness * 20).round() / 20;
    hud.canDock.value =
        player.alive &&
        map.distanceToNearestHarbor(player.motion.x, player.motion.y) <
            WorldMap.dockRange;
    final t = lastTargeted;
    if (t != null && t.alive && !t.isBoss) {
      hud.target.value = TargetInfo(t.def.name, t.health.fraction, false);
    } else {
      hud.target.value = null;
    }
    final b = boss;
    if (b != null && b.alive) {
      hud.boss.value = TargetInfo(b.def.name, b.health.fraction, true);
    }
    if (spawner.sortieKills > 0 && hud.missionProgress.value.isEmpty) {
      _refreshMissionProgress();
    }
    _radarTimer -= dt;
    if (_radarTimer <= 0) {
      _radarTimer = 0.1;
      hud.radarTick.value++;
      _refreshMissionProgress();
    }
  }

  void _phaseTimers(double dt) {
    if (_defeatTimer != null) {
      _defeatTimer = _defeatTimer! - dt;
      if (_defeatTimer! <= 0) {
        _defeatTimer = null;
        hud.summary = SortieSummary(
          kills: rewards.sessionKills,
          coins: rewards.sessionCoins,
          treasures: rewards.sessionTreasures,
        );
        hud.phase.value = GamePhase.defeat;
        audio.playSfx(Sfx.defeat);
        audio.suspend(keepMusic: true);
        pauseEngine();
      }
      return;
    }
    if (_victoryTimer != null) {
      _victoryTimer = _victoryTimer! - dt;
      if (_victoryTimer! <= 0 && player.alive) {
        _victoryTimer = null;
        hud.summary = SortieSummary(
          kills: rewards.sessionKills,
          coins: rewards.sessionCoins,
          treasures: rewards.sessionTreasures,
          completions: List.of(_pendingCompletions),
          unlockedRegions: List.of(services.profile.pendingRegionUnlocks),
        );
        _pendingCompletions.clear();
        services.profile.pendingRegionUnlocks.clear();
        input.reset();
        hud.phase.value = GamePhase.victory;
        pauseEngine();
      }
    }
  }

  void _floating(String text, double x, double y, Color color, double size) {
    if (sea.children.whereType<FloatingText>().length > 18) return;
    // Text stands up off the sea, facing the camera.
    sea.add(
      FloatingText(
        text,
        at: Vector2(x, y),
        color: color,
        size: size,
        billboard: true,
      ),
    );
  }

  // ------------------------------------------------------- state control

  /// Pauses movement, AI, projectiles, timers and particles.
  void pauseGame() {
    if (hud.phase.value != GamePhase.playing) return;
    input.reset();
    hud.phase.value = GamePhase.paused;
    pauseEngine();
    audio.suspend(keepMusic: true);
    persist();
  }

  void resumeGame() {
    if (hud.phase.value == GamePhase.defeat) return;
    input.reset();
    hud.phase.value = GamePhase.playing;
    resumeEngine();
    audio.resume();
  }

  /// Writes the ship's current health and progress to the save.
  void persist() {
    if (!_ready) return;
    final prog = services.profile.progression;
    if (player.alive) {
      prog.setHealth(prog.data.selectedShipId, player.health.current);
    }
    _saveWrecks();
    services.profile.commit();
  }

  @override
  void onRemove() {
    projectiles.clear();
    super.onRemove();
  }
}
