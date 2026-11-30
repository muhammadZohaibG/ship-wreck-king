import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../data/enemies_data.dart';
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

/// Runs the ally and cargo missions: puts the allied ship, the cargo crate
/// and the drop ring out at sea, scatters storms, a whirlpool and pirates
/// along the way, and notices when the player gets there. Only while that
/// kind of mission is current.
class MissionSites {
  MissionSites(this.game);

  final ShipWreckGame game;
  final math.Random _rnd = math.Random();

  AllyEnvoy? envoy;
  SiteMarker? _envoyRing;
  CargoCrate? _crate;
  SiteMarker? _dropRing;
  bool carrying = false;

  Offset? _depot, _drop;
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
  Offset? get cargoTarget => carrying ? _drop : _depot;

  /// The crate and the drop ring, for the radar.
  Offset? get depotPoint => carrying ? null : _depot;
  Offset? get dropPoint => _drop;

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
    if (!ally && !cargo) {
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
        _crate?.removeFromParent();
        _crate = null;
        _ambushTimer = 12;
        game.hud.banner.value = BannerInfo(
          'Cargo loaded! Pirates will try to stop you. Reach the green ring.',
          danger: true,
        );
      }
      return;
    }
    _ambushTimer -= dt;
    if (_ambushTimer <= 0) {
      _ambushTimer = 26;
      _ambush();
    }
    if (_dist(p.x, p.y, _drop!.dx, _drop!.dy) < SiteMarker.radius) {
      game.hud.banner.value = BannerInfo('Cargo delivered! Well sailed.');
      _clear(keepMission: true);
      game.onCargoDelivered();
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

  /// A pirate or two come out of the sea ahead, hunting the cargo ship.
  void _ambush() {
    _ambushers.removeWhere((e) => !e.alive || e.isRemoved);
    if (_ambushers.length >= 3 || _drop == null) return;
    final p = game.player.motion;
    final toward = math.atan2(_drop!.dy - p.y, _drop!.dx - p.x);
    for (var k = 0; k < 2; k++) {
      final a = toward + (_rnd.nextDouble() - 0.5) * 1.0;
      final at = game.map.randomOpenPoint(
        _rnd,
        p.x + math.cos(a) * 800,
        p.y + math.sin(a) * 800,
        0,
        160,
        pad: 80,
      );
      if (at == null) continue;
      final ship = game.spawner.spawnAmbush(at.$1, at.$2);
      if (ship != null) {
        _ambushers.add(ship);
        ambushesSent++;
      }
    }
    game.hud.banner.value = BannerInfo('Pirates ahead!', danger: true);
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
      final s = at(0.36, 200);
      game.weather.addStorm(s.dx, s.dy, 950);
    }
    final w = at(0.62, -240);
    final spot = game.map.randomOpenPoint(_rnd, w.dx, w.dy, 0, 300, pad: 200);
    if (spot != null) {
      final pool = game.addWhirlpool(spot.$1, spot.$2, radius: 140);
      _pools.add(pool);
    }
    // A pack of raiders lying in wait around the middle of the way.
    final mid = at(0.5, 0);
    for (var k = 0; k < 3; k++) {
      final spotK = game.map.randomOpenPoint(
        _rnd,
        mid.dx,
        mid.dy,
        0,
        380,
        pad: 90,
      );
      if (spotK == null) continue;
      final ship = game.spawner.spawnAmbush(
        spotK.$1,
        spotK.$2,
        type: game.region.index >= 3 ? EnemyType.elite : EnemyType.raider,
      );
      if (ship != null) _pack.add(ship);
    }
  }

  void _clear({bool keepMission = false}) {
    envoy?.removeFromParent();
    envoy = null;
    _envoyRing?.removeFromParent();
    _envoyRing = null;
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
    carrying = false;
    _depot = null;
    _drop = null;
    _hazards = false;
    if (!keepMission) _forMission = null;
  }
}
