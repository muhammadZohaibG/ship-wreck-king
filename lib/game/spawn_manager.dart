import 'dart:math' as math;

import '../data/enemies_data.dart';
import '../data/factions_data.dart';
import '../models/enemy_definition.dart';
import '../models/faction.dart';
import '../models/mission_definition.dart';
import 'ai/enemy_ai_controller.dart';
import 'ship_wreck_game.dart';
import 'ships/enemy_ship.dart';
import 'ships/sea_creatures.dart';
import 'ships/sea_monster.dart';
import 'world/world_map.dart';

/// Populates a region's waters: the Harbour Guard near the port, two pirate
/// gangs in their own territories, lone rogues roaming the sea and a
/// dreadnought in its lair. Lost ships are replaced after a while, mission
/// targets are mixed in, and boss encounters are triggered.
class SpawnManager {
  SpawnManager(this.game);

  final ShipWreckGame game;
  final math.Random _rnd = math.Random();
  final List<Squad> squads = [];
  int _squadIds = 0;
  double elapsed = 0;
  int sortieKills = 0;
  bool bossSpawned = false;

  /// Enemies stronger as the sortie goes on (+2% per kill, capped).
  double get _sortieRamp => 1 + math.min(0.3, sortieKills * 0.02);

  /// Missions the captain has completed: the sea starts gentle for a new
  /// captain and toughens as the story goes on.
  int get _done => game.services.profile.missions.completedCount;

  /// Enemy strength from the captain's progress: 60% on the first voyage,
  /// full strength after eight missions, and on up to more than double by
  /// the last missions, so the sea keeps up with a captain's upgraded ship.
  double get experience {
    final d = _done;
    return d < 8 ? 0.6 + 0.05 * d : math.min(2.2, 1 + (d - 8) * 0.014);
  }

  /// Ships near the harbour are weaker, those far out at sea tougher.
  double distanceFactor(double x, double y) {
    final d = game.map.distanceToPort(x, y);
    final far = game.map.size * 0.45;
    final t = ((d - 1200) / (far - 1200)).clamp(0.0, 1.0);
    return 0.8 + 0.45 * t;
  }

  /// How far up the ladder of ship types may sail at (x, y): only the
  /// region's weakest near home, one step up in the middle waters and
  /// everything out in the deep. New captains meet nothing past one step.
  int _ladderAt(double x, double y) {
    final d = game.map.distanceToPort(x, y);
    final s = game.map.size;
    final ring = d < s * 0.18
        ? 0
        : d < s * 0.3
        ? 1
        : 9;
    return _done < 3 ? math.min(ring, 1) : ring;
  }

  /// Ships a gang sends out together; the rest of the gang patrols alone.
  int get _packSize => _done < 4
      ? 2
      : _done < 10
      ? 3
      : 4;

  int get _r => game.region.index;

  MissionDefinition? get _mission =>
      game.services.profile.missions.currentMission;

  bool get _harborRaid =>
      _mission?.objective == MissionObjective.defendHarbor &&
      _mission?.regionId == game.region.id;

  EnemyType? get _bountyType {
    final m = _mission;
    if (m == null || m.regionId != game.region.id) return null;
    if (m.objective == MissionObjective.captureCaptain) {
      return EnemyType.captain;
    }
    // Monsters, dragons and castles keep to their own places; they are
    // never sent out as bounty.
    if (m.enemyType == EnemyType.monster ||
        m.enemyType == EnemyType.dragon ||
        m.enemyType == EnemyType.fortress) {
      return null;
    }
    return m.objective == MissionObjective.destroyType ? m.enemyType : null;
  }

  /// The monster of each lair, and when a lost one comes back.
  final List<_Keeper> _keepers = [];

  /// A monster hunt is on: lairs refill sooner.
  bool get _hunting {
    final m = _mission;
    return m != null &&
        m.objective == MissionObjective.destroyType &&
        m.enemyType == EnemyType.monster;
  }

  /// Ships each flag keeps at sea in this region.
  int sizeOf(Faction f) {
    final low = game.quality == 0 ? 1 : 0;
    return switch (f) {
      Faction.guard => _r >= 2 ? 3 : 2,
      Faction.crimson ||
      Faction.blackTide => math.max(2, math.min(4, 2 + (_r + 1) ~/ 2) - low),
      Faction.titan => 1,
      _ => 1,
    };
  }

  /// Creates every squad and fills it, away from the player.
  void populate() {
    for (final zone in game.map.territories) {
      final f = zone.faction;
      // The outposts keep a single guard each.
      final outpost =
          f == Faction.guard &&
          (zone.x != game.map.portX || zone.y != game.map.portY);
      final n = outpost ? 1 : sizeOf(f);
      if (f == Faction.crimson || f == Faction.blackTide) {
        // One pack sails together; the others patrol the same waters on
        // their own, so not every fight is against the whole gang.
        final pack = math.max(1, math.min(n - 1, _packSize));
        squads.add(Squad(++_squadIds, f, zone: zone, size: pack));
        for (var i = pack; i < n; i++) {
          squads.add(Squad(++_squadIds, f, zone: zone, size: 1));
        }
      } else {
        squads.add(Squad(++_squadIds, f, zone: zone, size: n));
      }
    }
    // Lone rogues roam the open sea; bigger seas get more of them.
    final rogues =
        2 +
        _r ~/ 2 +
        (game.map.size >= 10000 ? 1 : 0) +
        (game.map.size >= 12000 ? 1 : 0) +
        (_bountyType != null ? 1 : 0) -
        (game.quality == 0 ? 1 : 0);
    // A hunt for sharks or captains sends out a small pack of them.
    final packed = _bountyType == EnemyType.shark
        ? 3
        : _bountyType == EnemyType.captain
        ? 2
        : 1;
    for (var i = 0; i < rogues; i++) {
      squads.add(
        Squad(++_squadIds, Faction.rogue, size: i == rogues - 1 ? packed : 1),
      );
    }
    if (_harborRaid) {
      squads.add(Squad(++_squadIds, Faction.crimson, size: 3)..raid = true);
    }
    for (final sq in squads) {
      for (var i = 0; i < sq.size; i++) {
        _spawnMember(sq);
      }
    }
    // A monster in every lair.
    for (final l in game.map.lairs) {
      final k = _Keeper(l);
      k.monster = _makeMonster(l);
      _keepers.add(k);
    }
    // A castle on every fort site, and the dragon at its volcano.
    for (final f in game.map.forts) {
      _forts.add(_Post(f)..castle = _makeCastle(f));
    }
    final v = game.map.volcano;
    if (v != null) _dragon = _makeDragon(v);
  }

  final List<_Post> _forts = [];
  Dragon? _dragon;
  double _dragonRespawn = 0;

  Castle _makeCastle(Fort f) =>
      _create(kFortress, f.x, f.y, faction: Faction.rogue) as Castle;

  Dragon _makeDragon(Obstacle v) {
    final e = _create(kDragon, v.x, v.y - 260, faction: Faction.monster);
    return (e as Dragon)..bindHome(v.x, v.y);
  }

  bool get _huntingFort {
    final m = _mission;
    return m != null &&
        m.objective == MissionObjective.destroyType &&
        m.enemyType == EnemyType.fortress;
  }

  bool get _huntingDragon {
    final m = _mission;
    return m != null &&
        m.objective == MissionObjective.destroyType &&
        m.enemyType == EnemyType.dragon;
  }

  /// Castles are rebuilt and a slain dragon is replaced a while after
  /// the fall, once nobody is near.
  void _updateFixtures(double dt) {
    final p = game.player.motion;
    for (final f in _forts) {
      final c = f.castle;
      if (c != null && !c.isRemoved && c.alive) continue;
      if (c != null) {
        f.castle = null;
        f.respawn = _huntingFort ? 80 : 240;
      }
      f.respawn -= dt;
      if (f.respawn > 0) continue;
      final dx = f.fort.x - p.x, dy = f.fort.y - p.y;
      if (dx * dx + dy * dy < 1500 * 1500) {
        f.respawn = 5;
        continue;
      }
      f.castle = _makeCastle(f.fort);
    }
    final v = game.map.volcano;
    final d = _dragon;
    if (v == null) return;
    if (d != null && !d.isRemoved && d.alive) return;
    if (d != null) {
      _dragon = null;
      _dragonRespawn = _huntingDragon ? 90 : 240;
    }
    _dragonRespawn -= dt;
    if (_dragonRespawn > 0) return;
    final dx = v.x - p.x, dy = v.y - p.y;
    if (dx * dx + dy * dy < 1800 * 1800) {
      _dragonRespawn = 5;
      return;
    }
    _dragon = _makeDragon(v);
  }

  SeaMonster _makeMonster(Lair l) {
    final e = _create(kSeaSerpent, l.x, l.y, faction: Faction.monster);
    return (e as SeaMonster)..bindLair(l.x, l.y, l.radius);
  }

  /// Lairs refill a while after their monster is slain, once nobody is
  /// sailing in them.
  void _updateLairs(double dt) {
    final p = game.player.motion;
    for (final k in _keepers) {
      final m = k.monster;
      if (m != null && !m.isRemoved && m.alive) continue;
      if (m != null) {
        k.monster = null;
        k.respawn = _hunting ? 70 : 160;
      }
      k.respawn -= dt;
      if (k.respawn > 0) continue;
      if (k.lair.contains(p.x, p.y, 1.4)) {
        k.respawn = 5;
        continue;
      }
      k.monster = _makeMonster(k.lair);
    }
  }

  void update(double dt) {
    elapsed += dt;
    _updateLairs(dt);
    _updateFixtures(dt);
    _maybeSpawnBoss();
    _recycleRogues(dt);
    for (final sq in squads) {
      sq.members.removeWhere((m) => m.isRemoved);
      if (sq.alive.length >= sq.size) {
        sq.respawn = _respawnDelay(sq);
        continue;
      }
      sq.respawn -= dt;
      if (sq.respawn > 0) continue;
      // Spawning failed (the player is camping the spot): try again soon.
      sq.respawn = _spawnMember(sq) == null ? 3 : _respawnDelay(sq);
    }
  }

  double _respawnDelay(Squad sq) => switch (sq.faction) {
    Faction.titan => 120,
    Faction.guard => 30,
    Faction.rogue => 14 + _rnd.nextDouble() * 8,
    _ => sq.raid ? 8 : 18 + _rnd.nextDouble() * 8,
  };

  /// Rough strength order of the ship types, weakest first.
  static int _rank(EnemyType t) => switch (t) {
    EnemyType.scout => 0,
    EnemyType.raider || EnemyType.guard => 1,
    EnemyType.heavy => 2,
    EnemyType.elite => 3,
    EnemyType.titan => 4,
    EnemyType.monster => 3,
    EnemyType.shark => 2,
    EnemyType.captain => 3,
    EnemyType.fortress => 3,
    EnemyType.dragon => 5,
    EnemyType.boss => 5,
  };

  EnemyType _typeFor(Squad sq, double x, double y) {
    final bounty = _bountyType;
    if (sq.faction == Faction.rogue &&
        bounty != null &&
        identical(sq, squads.lastWhere((s) => s.faction == Faction.rogue))) {
      return bounty;
    }
    final def = factionDef(sq.faction);
    if (def.memberTypes.length == 1) return def.memberTypes.keys.first;
    final region = game.region.enemyWeights;
    var w = <EnemyType, double>{};
    if (def.memberTypes.isEmpty) {
      w = {...region};
    } else {
      def.memberTypes.forEach((t, v) {
        final rw = region[t];
        if (rw != null) w[t] = v * rw;
      });
      if (w.isEmpty) w = {...region};
    }
    // Keep the bigger ships out in the deep (a mission's target type is
    // always allowed, so it can be found).
    final ranks = w.keys.map(_rank).toSet().toList()..sort();
    final cut = ranks[math.min(_ladderAt(x, y), ranks.length - 1)];
    w.removeWhere((t, _) => _rank(t) > cut && t != bounty);
    if (bounty != null && w.containsKey(bounty)) w[bounty] = w[bounty]! + 0.6;
    final total = w.values.fold(0.0, (a, b) => a + b);
    var roll = _rnd.nextDouble() * total;
    for (final e in w.entries) {
      roll -= e.value;
      if (roll <= 0) return e.key;
    }
    return w.keys.first;
  }

  /// Adds one ship to [sq] at a sensible spot; null if none was found.
  EnemyShip? _spawnMember(Squad sq) {
    final map = game.map;
    final p = game.player.motion;
    final zone = sq.zone;
    (double, double)? at;
    for (var i = 0; i < 10 && at == null; i++) {
      final (double, double)? c;
      if (sq.raid) {
        c = map.randomOpenPoint(_rnd, map.portX, map.portY, 850, 1200);
      } else if (sq.faction == Faction.guard) {
        c = map.randomOpenPoint(
          _rnd,
          zone?.x ?? map.portX,
          zone?.y ?? map.portY,
          170,
          300,
        );
      } else if (zone != null) {
        c = map.randomOpenPoint(_rnd, zone.x, zone.y, 0, zone.radius * 0.8);
      } else {
        c = map.randomOpenPoint(_rnd, p.x, p.y, 800, 1400);
      }
      if (c == null) continue;
      // Nobody sets up house in a monster's lair.
      if (map.lairAt(c.$1, c.$2, 1.25) != null) continue;
      final dp = math.sqrt(math.pow(c.$1 - p.x, 2) + math.pow(c.$2 - p.y, 2));
      // Guards share the harbour with the player's spawn; keep them from
      // appearing on top of (or right across the bow of) the player.
      if (sq.faction == Faction.guard && dp < 240) continue;
      if (sq.faction != Faction.guard) {
        // Never right next to the player; keep the harbour itself safe.
        if (dp < 680) continue;
        if (!sq.raid && map.distanceToNearestHarbor(c.$1, c.$2) < 650) continue;
      }
      at = c;
    }
    if (at == null) return null;
    final e = _create(
      enemyByType(_typeFor(sq, at.$1, at.$2)),
      at.$1,
      at.$2,
      faction: sq.faction,
      squad: sq,
    );
    sq.members.add(e);
    return e;
  }

  /// A pirate placed on purpose, already hunting the player: an ambush on
  /// the way to a mission goal.
  EnemyShip? spawnAmbush(
    double x,
    double y, {
    EnemyType type = EnemyType.raider,
  }) {
    final e = _create(enemyByType(type), x, y, faction: Faction.rogue);
    e
      ..aggroUid = game.player.uid
      ..aggroTime = 30;
    return e;
  }

  /// Puts one ship of [type] at (x, y) (for missions and tests).
  EnemyShip spawnOf(EnemyType type, double x, double y) => _create(
    enemyByType(type),
    x,
    y,
    faction: type == EnemyType.dragon ? Faction.monster : Faction.rogue,
  );

  /// A lone rogue near the player (also used by tests).
  EnemyShip? spawnRegular() {
    final sq = Squad(++_squadIds, Faction.rogue, size: 0);
    final e = _spawnMember(sq);
    if (e != null) squads.add(sq);
    return e;
  }

  EnemyShip _create(
    EnemyDefinition def,
    double x,
    double y, {
    required Faction faction,
    Squad? squad,
  }) {
    final zone = squad?.zone;
    final raid = squad?.raid ?? false;
    final map = game.map;
    final homeX = raid ? map.portX : zone?.x ?? x;
    final homeY = raid ? map.portY : zone?.y ?? y;
    final ai = EnemyAiController(
      def: def,
      homeX: homeX,
      homeY: homeY,
      map: map,
      random: _rnd,
      aggressive: raid,
      // The guard circles close round the port, clear of the player's
      // starting berth; gangs roam their whole waters.
      patrolRadius: faction == Faction.guard
          ? 230
          : zone != null
          ? zone.radius * 0.75
          : raid
          ? 260
          : 700,
    );
    final make = switch (def.type) {
      EnemyType.monster => SeaMonster.new,
      EnemyType.shark => Shark.new,
      EnemyType.dragon => Dragon.new,
      EnemyType.fortress => Castle.new,
      EnemyType.captain => CaptainShip.new,
      _ => EnemyShip.new,
    };
    final e = make(
      def: def,
      ai: ai,
      x: x,
      y: y,
      heading: _rnd.nextDouble() * math.pi * 2,
      // Allies keep full strength; enemies scale with the captain's
      // experience and how far from home they sail.
      difficulty: faction == Faction.guard
          ? game.region.difficulty
          : game.region.difficulty *
                experience *
                (def.isBoss ? 1 : _sortieRamp * distanceFactor(x, y)),
      uid: game.nextUid(),
      faction: faction,
      squad: squad,
      leash: raid ? null : zone,
    );
    game.addEnemy(e);
    return e;
  }

  void _maybeSpawnBoss() {
    if (bossSpawned) return;
    final m = _mission;
    if (m == null ||
        m.objective != MissionObjective.defeatBoss ||
        m.regionId != game.region.id) {
      return;
    }
    if (sortieKills < 2 && elapsed < 35) return;
    final p = game.player.motion;
    final at = game.map.randomOpenPoint(_rnd, p.x, p.y, 700, 900, pad: 120);
    if (at == null) return;
    bossSpawned = true;
    final boss = _create(
      bossById(m.bossId!),
      at.$1,
      at.$2,
      faction: Faction.boss,
    );
    boss.motion.heading = math.atan2(p.y - at.$2, p.x - at.$1);
    game.onBossSpawned(boss);
  }

  /// Rogues that drifted far from the player are moved back into play.
  void _recycleRogues(double dt) {
    final p = game.player.motion;
    for (final sq in squads) {
      if (sq.faction != Faction.rogue) continue;
      for (final e in sq.members) {
        if (!e.alive) continue;
        final dx = e.motion.x - p.x, dy = e.motion.y - p.y;
        if (dx * dx + dy * dy > 2600 * 2600) {
          e.farTime += dt;
          if (e.farTime > 8) e.removeFromParent();
        } else {
          e.farTime = 0;
        }
      }
    }
  }

  bool isNearHarbor(double x, double y) =>
      game.map.distanceToPort(x, y) < WorldMap.harborDefenseRange;
}

/// The monster of one lair, and the time left before a slain one returns.
class _Keeper {
  _Keeper(this.lair);

  final Lair lair;
  SeaMonster? monster;
  double respawn = 0;
}

/// A coastal castle site and the time left before a fallen one is rebuilt.
class _Post {
  _Post(this.fort);

  final Fort fort;
  Castle? castle;
  double respawn = 0;
}
