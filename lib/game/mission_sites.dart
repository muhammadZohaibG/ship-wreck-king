import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../data/enemies_data.dart';
import '../services/audio_manager.dart';
import '../models/enemy_definition.dart';
import '../models/faction.dart';
import '../models/mission_definition.dart';
import 'ai/enemy_ai_controller.dart';
import 'camera3d.dart';
import 'combat/damage_system.dart';
import 'game_hud_state.dart';
import 'ship_wreck_game.dart';
import 'ships/enemy_ship.dart';
import 'world/sea_life.dart';

/// A glowing ring on the water that marks a place to reach: where an ally
/// waits, or where cargo is to be dropped.
class SiteMarker extends Component with HasGameReference<ShipWreckGame> {
  SiteMarker(this.x, this.y, this.color, {this.flag = false})
    : super(priority: 4);

  final double x, y;
  final Color color;

  /// Whether a flag buoy stands in the middle.
  final bool flag;
  double _t = 0;

  /// How close a ship must come to be inside the ring.
  static const double radius = 150;

  @override
  void update(double dt) => _t += dt;

  final Paint _p = Paint();

  @override
  void render(Canvas canvas) {
    if (!game.seaView.inflate(radius * 2).contains(Offset(x, y))) return;
    final pulse = 0.5 + 0.5 * math.sin(_t * 3);
    _p
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = color.withValues(alpha: 0.4 + 0.3 * pulse);
    canvas.drawCircle(Offset(x, y), radius, _p);
    _p
      ..strokeWidth = 2
      ..color = const Color(0x88FFFFFF);
    canvas.drawCircle(Offset(x, y), radius * (0.55 + 0.1 * pulse), _p);
    _p.style = PaintingStyle.fill;
    if (!flag) return;
    canvas.save();
    canvas.translate(x, y);
    Camera3D.standUp(canvas);
    _p.color = const Color(0xFFF5F8FC);
    canvas.drawRect(const Rect.fromLTWH(-2, -64, 4, 60), _p);
    _p.color = color;
    canvas.drawPath(
      Path()
        ..moveTo(2, -64)
        ..lineTo(36 + math.sin(_t * 5) * 3, -54)
        ..lineTo(2, -44)
        ..close(),
      _p,
    );
    _p.color = const Color(0xFFE53935);
    canvas.drawOval(const Rect.fromLTWH(-12, -6, 24, 14), _p);
    canvas.restore();
  }
}

/// The cargo crate floating by the home harbour, waiting to be loaded.
class CargoCrate extends Component with HasGameReference<ShipWreckGame> {
  CargoCrate(this.x, this.y) : super(priority: 4);

  final double x, y;
  double _t = 0;

  /// How close the ship must come to load it.
  static const double reach = 140;

  @override
  void update(double dt) => _t += dt;

  final Paint _p = Paint();

  @override
  void render(Canvas canvas) {
    if (!game.seaView.inflate(200).contains(Offset(x, y))) return;
    final pulse = 0.5 + 0.5 * math.sin(_t * 3);
    _p
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = Color.fromRGBO(255, 213, 79, 0.35 + 0.3 * pulse);
    canvas.drawCircle(Offset(x, y), reach * 0.7 + 6 * pulse, _p);
    _p.style = PaintingStyle.fill;
    canvas.save();
    canvas.translate(x, y + math.sin(_t * 2.4) * 2);
    Camera3D.standUp(canvas);
    // Two stacked crates with rope, bobbing on the water.
    _p.color = const Color(0x33000000);
    canvas.drawOval(const Rect.fromLTWH(-24, 4, 48, 12), _p);
    for (final (dx, dy, s) in const [(-8.0, 0.0, 22.0), (12.0, -6.0, 18.0)]) {
      _p.color = const Color(0xFF9B6A3A);
      canvas.drawRect(Rect.fromLTWH(dx - s / 2, dy - s, s, s), _p);
      _p
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xFF4A2C12);
      canvas.drawRect(Rect.fromLTWH(dx - s / 2, dy - s, s, s), _p);
      canvas.drawLine(Offset(dx - s / 2, dy - s), Offset(dx + s / 2, dy), _p);
      _p.style = PaintingStyle.fill;
    }
    canvas.restore();
  }
}

/// The allied ship waiting far out at sea. It lies at anchor and cannot be
/// sunk; reaching it is the whole mission.
class AllyEnvoy extends EnemyShip {
  AllyEnvoy({
    required super.def,
    required super.ai,
    required super.x,
    required super.y,
    required super.uid,
    super.heading,
  }) : super(difficulty: 1, faction: Faction.guard);

  @override
  DamageResult hit(
    double damage, {
    int attacker = 0,
    bool pierce = false,
    bool flash = true,
  }) => const DamageResult(0, false);

  @override
  void controlUpdate(double dt) {
    // At anchor: it only rocks on the swell.
    motion.speed = 0;
  }
}

/// The allied admiral's flagship.
final EnemyDefinition kEnvoy = EnemyDefinition(
  id: 'envoy',
  type: EnemyType.guard,
  name: 'Allied Admiral',
  health: 400,
  speed: 0,
  acceleration: 0,
  turnRate: 0,
  armor: 0,
  damage: 0,
  reloadSeconds: 99,
  projectileSpeed: 0,
  range: 0,
  detectionRadius: 0,
  coinReward: 0,
  xpReward: 0,
  gunLayout: GunLayout.broadside,
  style: kGuardFrigate.style.recolor(
    sailTrim: const Color(0xFFFFD54F),
    flag: const Color(0xFFFFD54F),
  ),
);

/// The captured captain's ship, held at anchor by the pirates.
final EnemyDefinition kPrisoner = EnemyDefinition(
  id: 'prisoner',
  type: EnemyType.guard,
  name: 'Captured Ship',
  health: 400,
  speed: 0,
  acceleration: 0,
  turnRate: 0,
  armor: 0,
  damage: 0,
  reloadSeconds: 99,
  projectileSpeed: 0,
  range: 0,
  detectionRadius: 0,
  coinReward: 0,
  xpReward: 0,
  gunLayout: GunLayout.broadside,
  style: kGuardFrigate.style.recolor(
    sail: const Color(0xFF6B6B6B),
    sailTrim: const Color(0xFFB0332A),
    flag: const Color(0xFFB0332A),
  ),
);

/// Runs the ally, rescue and cargo missions: puts the allied ship, the cargo crate
/// and the drop ring out at sea, scatters storms, a whirlpool and pirates
/// along the way, and notices when the player gets there. Only while that
/// kind of mission is current.
class MissionSites {
  MissionSites(this.game);

  final ShipWreckGame game;
  final math.Random _rnd = math.Random();

  AllyEnvoy? envoy;

  /// The pirates holding the prisoner, and how long the chains have been
  /// worked on.
  final List<EnemyShip> _guards = [];
  int _guardCount = 0;
  double _freeing = 0, _warn = 0;
  bool _reinforced = false;
  SiteMarker? _envoyRing;
  CargoCrate? _crate;
  SiteMarker? _dropRing;
  bool carrying = false;

  Offset? _depot, _drop;

  /// Buoys the cargo ship must round, in order, before the drop: the way
  /// is a long, winding run, not a straight line.
  final List<Offset> _checks = [];
  final List<SiteMarker> _checkRings = [];
  int _checkIdx = 0;

  /// The cargo's condition: every hit the ship takes damages it, and at
  /// zero it is lost.
  double integrity = 100;
  double _lastHp = 0;
  double _warnedAt = 100;
  final List<Whirlpool> _pools = [];
  final List<EnemyShip> _ambushers = [];
  final List<EnemyShip> _pack = [];

  /// Ships sent after the cargo ship, in all (for tests and the log).
  int ambushesSent = 0;
  double _wait = 4;
  double _ambushTimer = 26;
  bool _hazards = false;
  String? _forMission;

  /// Where the waiting ally lies, once it is out there.
  Offset? get allyPoint =>
      envoy == null ? null : Offset(envoy!.motion.x, envoy!.motion.y);

  /// The place the player should head for in a cargo mission: the crate
  /// first, then the drop ring.
  Offset? get cargoTarget => carrying
      ? (_checkIdx < _checks.length ? _checks[_checkIdx] : _drop)
      : _depot;

  /// The crate and the drop ring, for the radar.
  Offset? get depotPoint => carrying ? null : _depot;
  Offset? get dropPoint => _drop;

  /// The buoy to round next, while carrying cargo.
  Offset? get checkpointPoint =>
      carrying && _checkIdx < _checks.length ? _checks[_checkIdx] : null;

  /// Buoys still to round.
  int get checksLeft => carrying ? _checks.length - _checkIdx : 0;

  MissionDefinition? get _mission =>
      game.services.profile.missions.currentMission;

  bool _is(MissionObjective o) {
    final m = _mission;
    return m != null && m.objective == o && m.regionId == game.region.id;
  }

  double _dist(double ax, double ay, double bx, double by) =>
      math.sqrt((ax - bx) * (ax - bx) + (ay - by) * (ay - by));

  void update(double dt) {
    final ally = _is(MissionObjective.meetAlly);
    final cargo = _is(MissionObjective.deliverCargo);
    final rescue = _is(MissionObjective.rescueCaptain);
    if (!ally && !cargo && !rescue) {
      if (envoy != null || _depot != null) _clear();
      return;
    }
    final id = _mission!.id;
    if (_forMission != id) {
      _clear();
      _forMission = id;
      _wait = 4;
    }
    if (!game.player.alive) {
      // Sunk with the cargo aboard: it is lost, and a fresh crate is set out.
      if (carrying) {
        carrying = false;
        _clear(keepMission: true);
        _wait = 2;
      }
      return;
    }
    if (ally) {
      _updateAlly(dt);
    } else if (rescue) {
      _updateRescue(dt);
    } else {
      _updateCargo(dt);
    }
  }

  // ---------------------------------------------------------------- ally

  void _updateAlly(double dt) {
    if (envoy == null) {
      _wait -= dt;
      if (_wait <= 0) _placeEnvoy();
      return;
    }
    final p = game.player.motion;
    final e = envoy!.motion;
    if (_dist(p.x, p.y, e.x, e.y) < SiteMarker.radius) {
      game.hud.banner.value = BannerInfo('You found the admiral! Well sailed.');
      _clear(keepMission: true);
      game.onAllyMet();
    }
  }

  void _placeEnvoy() {
    final map = game.map;
    // The same far corner every time, so the ally "lives" there.
    final rnd = math.Random(game.region.seed * 17 + 3);
    final at = map.randomOpenPoint(
      rnd,
      map.portX,
      map.portY,
      map.size * 0.33,
      map.size * 0.42,
      pad: 200,
      tries: 400,
    );
    if (at == null) {
      _wait = 3;
      return;
    }
    final ship = AllyEnvoy(
      def: kEnvoy,
      ai: EnemyAiController(
        def: kEnvoy,
        homeX: at.$1,
        homeY: at.$2,
        map: map,
        random: _rnd,
      )..markDestroyed(),
      x: at.$1,
      y: at.$2,
      heading: _rnd.nextDouble() * math.pi * 2,
      uid: game.nextUid(),
    );
    envoy = ship;
    game.addEnemy(ship);
    _envoyRing = SiteMarker(at.$1, at.$2, const Color(0xFF42A5F5));
    game.sea.add(_envoyRing!);
    _addHazards(map.spawnX, map.spawnY, at.$1, at.$2);
    game.hud.banner.value = BannerInfo(
      'An ally waits far out at sea. Follow the arrow!',
    );
  }

  // -------------------------------------------------------------- rescue

  /// Guards of the right strength for the sea.
  EnemyType _guardType(int k) {
    final r = game.region.index;
    if (r >= 5) return k.isEven ? EnemyType.elite : EnemyType.heavy;
    if (r >= 3) return k.isEven ? EnemyType.heavy : EnemyType.raider;
    return k.isEven ? EnemyType.raider : EnemyType.scout;
  }

  void _updateRescue(double dt) {
    _warn -= dt;
    if (envoy == null) {
      _wait -= dt;
      if (_wait <= 0) _placePrison();
      return;
    }
    _guards.removeWhere((g) => !g.alive || g.isRemoved);
    final p = game.player.motion;
    final e = envoy!.motion;
    final near = _dist(p.x, p.y, e.x, e.y);
    // When half the guards are gone, more come out of the mist.
    if (!_reinforced && near < 900 && _guards.length * 2 <= _guardCount) {
      _reinforced = true;
      _spawnGuards(Offset(e.x, e.y), 3, 360);
      game.hud.banner.value = BannerInfo(
        'More pirates are coming to guard the prisoner!',
        danger: true,
      );
    }
    if (near > SiteMarker.radius * 1.3) {
      _freeing = math.max(0, _freeing - dt);
      return;
    }
    if (_guards.isNotEmpty) {
      _freeing = 0;
      if (_warn <= 0) {
        _warn = 6;
        game.hud.banner.value = BannerInfo(
          'The chains hold! Sink the guards first (${_guards.length} left).',
          danger: true,
        );
      }
      return;
    }
    _freeing += dt;
    if (_freeing >= 2.5) {
      game.hud.banner.value = BannerInfo(
        'The chains are cut! Your captain is free. Well sailed!',
      );
      _clear(keepMission: true);
      game.onCaptainRescued();
    } else if (_warn <= 0) {
      _warn = 2;
      game.hud.banner.value = BannerInfo('Cutting the chains... hold still!');
    }
  }

  void _spawnGuards(Offset at, int n, double spread) {
    for (var k = 0; k < n; k++) {
      final spot = game.map.randomOpenPoint(
        _rnd,
        at.dx,
        at.dy,
        120,
        spread,
        pad: 90,
      );
      if (spot == null) continue;
      final ship = game.spawner.spawnAmbush(
        spot.$1,
        spot.$2,
        type: _guardType(k + _guards.length),
      );
      if (ship != null) _guards.add(ship);
    }
    _guardCount = math.max(_guardCount, _guards.length);
  }

  void _placePrison() {
    final map = game.map;
    final rnd = math.Random(game.region.seed * 23 + 5);
    final at = map.randomOpenPoint(
      rnd,
      map.portX,
      map.portY,
      map.size * 0.3,
      map.size * 0.4,
      pad: 260,
      tries: 400,
    );
    if (at == null) {
      _wait = 3;
      return;
    }
    final ship = AllyEnvoy(
      def: kPrisoner,
      ai: EnemyAiController(
        def: kPrisoner,
        homeX: at.$1,
        homeY: at.$2,
        map: map,
        random: _rnd,
      )..markDestroyed(),
      x: at.$1,
      y: at.$2,
      heading: _rnd.nextDouble() * math.pi * 2,
      uid: game.nextUid(),
    );
    envoy = ship;
    game.addEnemy(ship);
    _envoyRing = SiteMarker(at.$1, at.$2, const Color(0xFFE53935));
    game.sea.add(_envoyRing!);
    _guards.clear();
    _reinforced = false;
    _spawnGuards(Offset(at.$1, at.$2), 5 + game.region.index ~/ 2, 420);
    _addHazards(map.spawnX, map.spawnY, at.$1, at.$2);
    game.hud.banner.value = BannerInfo(
      'Your captain is held prisoner far out at sea! Sink the guards, then free him.',
      danger: true,
    );
  }

  // --------------------------------------------------------------- cargo

  void _updateCargo(double dt) {
    if (_depot == null) {
      _wait -= dt;
      if (_wait <= 0) _placeCargo();
      return;
    }
    final p = game.player.motion;
    if (!carrying) {
      if (_dist(p.x, p.y, _depot!.dx, _depot!.dy) < CargoCrate.reach) {
        carrying = true;
        integrity = 100;
        _warnedAt = 100;
        _lastHp = game.player.health.current;
        _checkIdx = 0;
        _crate?.removeFromParent();
        _crate = null;
        _ambushTimer = 7;
        game.hud.banner.value = BannerInfo(
          'Cargo loaded! The ship is heavy and pirates will hunt you. Round every buoy, then reach the green ring.',
          danger: true,
        );
      }
      return;
    }
    _wearCargo();
    if (!carrying) return;
    _ambushTimer -= dt;
    if (_ambushTimer <= 0) {
      _ambushTimer = 13;
      _ambush();
    }
    // The buoys come first, in order.
    if (_checkIdx < _checks.length) {
      final c = _checks[_checkIdx];
      if (_dist(p.x, p.y, c.dx, c.dy) < SiteMarker.radius) {
        _checkRings[_checkIdx].removeFromParent();
        _checkIdx++;
        game.audio.playSfx(Sfx.treasureOpen);
        game.hud.banner.value = BannerInfo(
          _checkIdx < _checks.length
              ? 'Buoy rounded! One more to go.'
              : 'Last buoy rounded! Now make for the green ring.',
        );
      }
      return;
    }
    if (_dist(p.x, p.y, _drop!.dx, _drop!.dy) < SiteMarker.radius) {
      game.hud.banner.value = BannerInfo('Cargo delivered! Well sailed.');
      _clear(keepMission: true);
      game.onCargoDelivered();
    }
  }

  /// Every hit the cargo ship takes damages the cargo too.
  void _wearCargo() {
    final hp = game.player.health.current;
    if (hp < _lastHp) {
      integrity -= (_lastHp - hp) / game.player.health.max * 150;
    }
    _lastHp = hp;
    if (integrity <= 0) {
      game.hud.banner.value = BannerInfo(
        'The cargo is wrecked! A new crate will be set out.',
        danger: true,
      );
      carrying = false;
      _clear(keepMission: true);
      _wait = 4;
      return;
    }
    if (integrity <= _warnedAt - 25) {
      _warnedAt = integrity;
      game.hud.banner.value = BannerInfo(
        'Cargo at ${integrity.round()}%! Keep the pirates off your hull!',
        danger: true,
      );
    }
  }

  void _placeCargo() {
    final map = game.map;
    final rnd = math.Random(game.region.seed * 19 + 7);
    final depot = map.randomOpenPoint(
      rnd,
      map.spawnX,
      map.spawnY,
      200,
      340,
      pad: 70,
      tries: 100,
    );
    if (depot == null || map.outposts.isEmpty) {
      _wait = 3;
      return;
    }
    // The drop is at the outpost farthest from the crate.
    var far = map.outposts.first;
    var farD = 0.0;
    for (final h in map.outposts) {
      final d = _dist(h.x, h.y, depot.$1, depot.$2);
      if (d > farD) {
        farD = d;
        far = h;
      }
    }
    final drop =
        map.randomOpenPoint(rnd, far.x, far.y, 170, 280, pad: 70, tries: 100) ??
        (far.x + 200, far.y);
    _depot = Offset(depot.$1, depot.$2);
    _drop = Offset(drop.$1, drop.$2);
    // Two buoys swing the course out wide to either side, so the run is
    // long and winding and passes through the gangs' waters.
    final dx = drop.$1 - depot.$1, dy = drop.$2 - depot.$2;
    final len = math.max(1.0, math.sqrt(dx * dx + dy * dy));
    final nx = -dy / len, ny = dx / len;
    final side = _rnd.nextBool() ? 1.0 : -1.0;
    for (final (t, w) in [(0.33, 0.28 * side), (0.68, -0.28 * side)]) {
      final bx = depot.$1 + dx * t + nx * len * w;
      final by = depot.$2 + dy * t + ny * len * w;
      final at =
          map.randomOpenPoint(_rnd, bx, by, 0, 350, pad: 120, tries: 60) ??
          (bx, by);
      _checks.add(Offset(at.$1, at.$2));
    }
    for (final c in _checks) {
      _checkRings.add(SiteMarker(c.dx, c.dy, const Color(0xFFFFB74D)));
    }
    game.sea.addAll(_checkRings);
    _crate = CargoCrate(depot.$1, depot.$2);
    _dropRing = SiteMarker(
      drop.$1,
      drop.$2,
      const Color(0xFF66BB6A),
      flag: true,
    );
    game.sea.addAll([_crate!, _dropRing!]);
    _addHazards(depot.$1, depot.$2, drop.$1, drop.$2);
    game.hud.banner.value = BannerInfo(
      'Load the cargo crate, then sail it to the green ring.',
    );
  }

  /// The pirate type that hunts the cargo ship: tougher in deeper seas.
  EnemyType get _hunterType {
    final r = game.region.index;
    final roll = _rnd.nextDouble();
    if (r >= 5) return roll < 0.6 ? EnemyType.elite : EnemyType.heavy;
    if (r >= 3) return roll < 0.5 ? EnemyType.heavy : EnemyType.raider;
    return roll < 0.35 ? EnemyType.heavy : EnemyType.raider;
  }

  /// Pirates come out of the sea ahead and behind, hunting the cargo ship,
  /// wave after wave.
  void _ambush() {
    _ambushers.removeWhere((e) => !e.alive || e.isRemoved);
    if (_ambushers.length >= 5 || _drop == null) return;
    final p = game.player.motion;
    final toward = math.atan2(
      (cargoTarget ?? _drop!).dy - p.y,
      (cargoTarget ?? _drop!).dx - p.x,
    );
    final wave = 2 + (game.region.index >= 3 ? 1 : 0);
    for (var k = 0; k < wave; k++) {
      // Two from ahead, the rest closing in from behind.
      final a = k < 2
          ? toward + (_rnd.nextDouble() - 0.5) * 1.0
          : toward + math.pi + (_rnd.nextDouble() - 0.5) * 0.8;
      final at = game.map.randomOpenPoint(
        _rnd,
        p.x + math.cos(a) * 800,
        p.y + math.sin(a) * 800,
        0,
        160,
        pad: 80,
      );
      if (at == null) continue;
      final ship = game.spawner.spawnAmbush(at.$1, at.$2, type: _hunterType);
      if (ship != null) {
        ship.aggroTime = 60;
        _ambushers.add(ship);
        ambushesSent++;
      }
    }
    game.hud.banner.value = BannerInfo('Pirates closing in!', danger: true);
  }

  // ------------------------------------------------------------- hazards

  /// Storms, a whirlpool and an ambush of pirates between the start and the
  /// goal, so the way there is a fight.
  void _addHazards(double sx, double sy, double ex, double ey) {
    if (_hazards) return;
    _hazards = true;
    final len = math.max(1.0, _dist(sx, sy, ex, ey));
    final nx = -(ey - sy) / len, ny = (ex - sx) / len;
    Offset at(double t, double side) =>
        Offset(sx + (ex - sx) * t + nx * side, sy + (ey - sy) * t + ny * side);

    if (game.weather.stormsEnabled) {
      final s1 = at(0.36, 200);
      game.weather.addStorm(s1.dx, s1.dy, 950);
      final s2 = at(0.72, -220);
      game.weather.addStorm(s2.dx, s2.dy, 850);
    }
    for (final (t, side) in const [(0.62, -240.0), (0.28, 260.0)]) {
      final w = at(t, side);
      final spot = game.map.randomOpenPoint(_rnd, w.dx, w.dy, 0, 300, pad: 200);
      if (spot != null) {
        final pool = game.addWhirlpool(spot.$1, spot.$2, radius: 150);
        _pools.add(pool);
      }
    }
    // Packs of raiders lying in wait around the middle of the way and at
    // the drop itself.
    EnemyType guard() => game.region.index >= 3
        ? EnemyType.elite
        : game.region.index >= 1
        ? EnemyType.heavy
        : EnemyType.raider;
    void pack(Offset centre, int n, double spread) {
      for (var k = 0; k < n; k++) {
        final spotK = game.map.randomOpenPoint(
          _rnd,
          centre.dx,
          centre.dy,
          0,
          spread,
          pad: 90,
        );
        if (spotK == null) continue;
        final ship = game.spawner.spawnAmbush(
          spotK.$1,
          spotK.$2,
          type: k.isEven ? guard() : EnemyType.raider,
        );
        if (ship != null) _pack.add(ship);
      }
    }

    pack(at(0.5, 0), 5, 420);
    pack(Offset(ex, ey), 3, 450);
  }

  void _clear({bool keepMission = false}) {
    envoy?.removeFromParent();
    envoy = null;
    _envoyRing?.removeFromParent();
    _envoyRing = null;
    _guards.clear();
    _guardCount = 0;
    _freeing = 0;
    _reinforced = false;
    _crate?.removeFromParent();
    _crate = null;
    _dropRing?.removeFromParent();
    _dropRing = null;
    for (final w in _pools) {
      game.removeWhirlpool(w);
    }
    _pools.clear();
    _ambushers.clear();
    _pack.clear();
    for (final r in _checkRings) {
      r.removeFromParent();
    }
    _checkRings.clear();
    _checks.clear();
    _checkIdx = 0;
    carrying = false;
    _depot = null;
    _drop = null;
    _hazards = false;
    if (!keepMission) _forMission = null;
  }
}
