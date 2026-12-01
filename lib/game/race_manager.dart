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
import '../models/weapon_definition.dart';
import '../services/audio_manager.dart';
import 'world/sea_life.dart' show Whirlpool;

/// The flag buoy at the end of a race course.
class RaceGoal extends Component with HasGameReference<ShipWreckGame> {
  RaceGoal(this.x, this.y) : super(priority: 4);

  final double x, y;
  double _t = 0;

  /// How close a ship must get to cross the line.
  static const double radius = 140;

  @override
  void update(double dt) => _t += dt;

  final Paint _p = Paint();

  @override
  void render(Canvas canvas) {
    if (!game.seaView.inflate(radius * 2).contains(Offset(x, y))) return;
    final pulse = 0.5 + 0.5 * math.sin(_t * 3);
    // The finish circle on the water.
    _p
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = Color.fromRGBO(255, 224, 130, 0.45 + 0.3 * pulse);
    canvas.drawCircle(Offset(x, y), radius, _p);
    _p
      ..strokeWidth = 2
      ..color = const Color(0x88FFFFFF);
    canvas.drawCircle(Offset(x, y), radius * (0.55 + 0.1 * pulse), _p);
    _p.style = PaintingStyle.fill;
    // A buoy with a chequered flag, standing upright.
    canvas.save();
    canvas.translate(x, y);
    Camera3D.standUp(canvas);
    _p.color = const Color(0xFFE53935);
    canvas.drawOval(const Rect.fromLTWH(-12, -6, 24, 14), _p);
    _p.color = const Color(0xFFF5F8FC);
    canvas.drawRect(const Rect.fromLTWH(-2, -64, 4, 60), _p);
    final wave = math.sin(_t * 5) * 3;
    for (var row = 0; row < 3; row++) {
      for (var col = 0; col < 4; col++) {
        _p.color = (row + col).isEven
            ? const Color(0xFF111111)
            : const Color(0xFFF5F8FC);
        canvas.drawRect(
          Rect.fromLTWH(2 + col * 8, -64 + row * 8 + wave * col * 0.2, 8, 8),
          _p,
        );
      }
    }
    canvas.restore();
  }
}

/// A drifting sea mine on the race course. Whoever touches it, the captain
/// or the racer, is thrown back and slowed; the captain's hull is hurt too.
class RaceMine extends Component with HasGameReference<ShipWreckGame> {
  RaceMine(this.x, this.y) : super(priority: 4);

  final double x, y;
  double _t = math.Random().nextDouble() * 6;
  bool spent = false;

  /// How close a hull must come to set it off.
  static const double trigger = 70;

  final Paint _p = Paint();

  @override
  void update(double dt) {
    _t += dt;
    if (spent || !game.isReady) return;
    for (final s in [
      game.player,
      ...?game.race.racer == null ? null : [game.race.racer!],
    ]) {
      if (!s.alive) continue;
      final dx = s.motion.x - x, dy = s.motion.y - y;
      final r = trigger + s.radius * 0.5;
      if (dx * dx + dy * dy > r * r) continue;
      spent = true;
      game.fx.explosion(x, y, scale: 0.9);
      game.fx.splash(x, y);
      game.playSfxAt(Sfx.explosion, x, y);
      final d = math.sqrt(dx * dx + dy * dy);
      final nx = d < 1 ? 1.0 : dx / d, ny = d < 1 ? 0.0 : dy / d;
      s.motion
        ..pushX += nx * 330
        ..pushY += ny * 330
        ..speed *= 0.4;
      s.applyEffect(const ShotEffect(slow: 0.5, slowSeconds: 2.2), 0);
      if (identical(s, game.player)) {
        s.hit(s.health.max * 0.09, pierce: true);
        game.addShake(6);
        game.hud.banner.value = BannerInfo('Mine! Steer clear!', danger: true);
      }
      removeFromParent();
      return;
    }
  }

  @override
  void render(Canvas canvas) {
    if (spent || !game.seaView.inflate(120).contains(Offset(x, y))) return;
    final bob = math.sin(_t * 2.2) * 3;
    canvas.save();
    canvas.translate(x, y);
    Camera3D.standUp(canvas);
    // Shadow on the water.
    _p.color = const Color(0x33000000);
    canvas.drawOval(const Rect.fromLTWH(-22, 2, 44, 12), _p);
    canvas.translate(0, bob - 14);
    // Spikes.
    _p.color = const Color(0xFF2B2F36);
    for (var i = 0; i < 8; i++) {
      final a = i / 8 * math.pi * 2;
      canvas.drawCircle(Offset(math.cos(a) * 20, math.sin(a) * 20), 5, _p);
    }
    // Body.
    _p.shader = Gradient.radial(const Offset(-6, -8), 24, [
      const Color(0xFF6B7380),
      const Color(0xFF1E2228),
    ]);
    canvas.drawCircle(Offset.zero, 17, _p);
    _p.shader = null;
    // The warning light blinks.
    final on = (_t * 2.5) % 1 < 0.5;
    _p.color = on ? const Color(0xFFFF3B30) : const Color(0xFF5A1612);
    canvas.drawCircle(const Offset(0, -17), 4, _p);
    canvas.restore();
  }
}

/// The racer: a fast allied boat that sails for the flag and cannot be
/// sunk, so a race is only ever won by speed and good steering.
class RacerShip extends EnemyShip {
  RacerShip({
    required super.def,
    required super.ai,
    required super.x,
    required super.y,
    required super.uid,
    required this.goalX,
    required this.goalY,
    super.heading,
  }) : super(difficulty: 1, faction: Faction.guard);

  final double goalX, goalY;

  /// How fast the racer goes compared with the player's top speed.
  static const double basePace = 1.0;

  @override
  DamageResult hit(
    double damage, {
    int attacker = 0,
    bool pierce = false,
    bool flash = true,
  }) => const DamageResult(0, false);

  @override
  void controlUpdate(double dt) {
    // Deeper seas, quicker racers.
    final pace =
        game.player.motion.maxSpeed * (basePace + 0.015 * game.region.index);
    motion.maxSpeed = pace * sailFactor;
    motion.update(dt, desiredHeading: _steer(), throttle: 1);
  }

  /// Straight for the flag, swinging round islands and whirlpools in the
  /// way.
  double _steer() {
    final want = math.atan2(goalY - motion.y, goalX - motion.x);
    for (final off in const [0.0, 0.45, -0.45, 0.9, -0.9, 1.4, -1.4]) {
      final a = want + off;
      var clear = true;
      for (final d in const [140.0, 260.0, 380.0]) {
        final px = motion.x + math.cos(a) * d, py = motion.y + math.sin(a) * d;
        if (game.map.isBlocked(px, py, radius + 34)) {
          clear = false;
          break;
        }
        for (final w in game.whirlpools) {
          if (!w.active) continue;
          final dx = px - w.x, dy = py - w.y;
          if (dx * dx + dy * dy < math.pow(w.size * 1.4, 2)) clear = false;
        }
        for (final m in game.race.mines) {
          if (m.spent) continue;
          final dx = px - m.x, dy = py - m.y;
          if (dx * dx + dy * dy < 150 * 150) clear = false;
        }
        if (!clear) break;
      }
      if (clear) return a;
    }
    return want + 1.6;
  }
}

/// Runs the races of a racing mission: a flag across open water and an
/// allied racer to beat to it. Only while that mission is current.
class RaceManager {
  RaceManager(this.game);

  final ShipWreckGame game;
  final math.Random _rnd = math.Random();

  RaceGoal? goal;
  RacerShip? racer;

  /// Sea mines, whirlpools and pirates that make the course a fight.
  final List<RaceMine> mines = [];
  final List<Whirlpool> _pools = [];
  double _wait = 8;

  /// Total races won this sortie (for tests).
  int wins = 0;

  bool get running => goal != null && racer != null;

  bool get _wanted {
    final m = game.services.profile.missions.currentMission;
    return m != null &&
        m.objective == MissionObjective.race &&
        m.regionId == game.region.id &&
        game.player.alive;
  }

  void update(double dt) {
    if (!_wanted) {
      if (goal != null || racer != null) _clear();
      return;
    }
    if (!running) {
      _wait -= dt;
      if (_wait <= 0) _start();
      return;
    }
    final g = goal!, r = racer!;
    final p = game.player.motion;
    if (_dist(p.x, p.y, g.x, g.y) < RaceGoal.radius) {
      _finish(won: true);
    } else if (_dist(r.motion.x, r.motion.y, g.x, g.y) < RaceGoal.radius) {
      _finish(won: false);
    }
  }

  double _dist(double ax, double ay, double bx, double by) =>
      math.sqrt((ax - bx) * (ax - bx) + (ay - by) * (ay - by));

  /// Starts the race at once instead of after the usual wait.
  void startNow() => _start();

  void _start() {
    final map = game.map;
    final p = game.player.motion;
    final end = map.randomOpenPoint(_rnd, p.x, p.y, 3000, 4200, pad: 220);
    if (end == null) {
      _wait = 3;
      return;
    }
    // The racer lines up beside the player.
    final side = p.heading + math.pi / 2;
    (double, double)? start;
    for (final s in const [1.0, -1.0]) {
      final x = p.x + math.cos(side) * 130 * s;
      final y = p.y + math.sin(side) * 130 * s;
      if (!map.isBlocked(x, y, 60)) {
        start = (x, y);
        break;
      }
    }
    if (start == null) {
      _wait = 3;
      return;
    }
    final heading = math.atan2(end.$2 - start.$2, end.$1 - start.$1);
    final def = kRacer;
    final ship = RacerShip(
      def: def,
      ai: EnemyAiController(
        def: def,
        homeX: start.$1,
        homeY: start.$2,
        map: map,
        random: _rnd,
      )..markDestroyed(),
      x: start.$1,
      y: start.$2,
      heading: heading,
      uid: game.nextUid(),
      goalX: end.$1,
      goalY: end.$2,
    );
    racer = ship;
    game.addEnemy(ship);
    goal = RaceGoal(end.$1, end.$2);
    game.sea.add(goal!);
    _laySeaHazards(start, end);
    game.hud.banner.value = BannerInfo(
      'Race! Mines, whirlpools and pirates are on the course. First across the flag wins.',
      danger: true,
    );
  }

  /// Makes the course hard: a field of drifting mines (some right on the
  /// racing line), whirlpools that cannot be flown over, and pirates
  /// lying in wait.
  void _laySeaHazards((double, double) a, (double, double) b) {
    final map = game.map;
    final dx = b.$1 - a.$1, dy = b.$2 - a.$2;
    final len = math.max(1.0, math.sqrt(dx * dx + dy * dy));
    final nx = -dy / len, ny = dx / len;
    (double, double) at(double t, double side) =>
        (a.$1 + dx * t + nx * side, a.$2 + dy * t + ny * side);

    final count = 16 + game.region.index * 2;
    for (var i = 0; i < count; i++) {
      final t = 0.12 + _rnd.nextDouble() * 0.78;
      // About half lie on the racing line itself.
      final side = _rnd.nextDouble() < 0.5
          ? (_rnd.nextDouble() - 0.5) * 90
          : (_rnd.nextDouble() - 0.5) * 520;
      final c = at(t, side);
      if (map.isBlocked(c.$1, c.$2, 90)) continue;
      final m = RaceMine(c.$1, c.$2);
      mines.add(m);
      game.sea.add(m);
    }
    for (final (t, side) in const [(0.38, -150.0), (0.7, 170.0)]) {
      final c = at(t, side);
      final spot = map.randomOpenPoint(_rnd, c.$1, c.$2, 0, 200, pad: 220);
      if (spot == null) continue;
      _pools.add(game.addWhirlpool(spot.$1, spot.$2, radius: 140));
    }
    if (game.weather.stormsEnabled) {
      final c = at(0.55, 120);
      game.weather.addStorm(c.$1, c.$2, 800);
    }
    final mid = at(0.5, 0);
    for (var k = 0; k < 3; k++) {
      final spot = map.randomOpenPoint(_rnd, mid.$1, mid.$2, 0, 420, pad: 90);
      if (spot == null) continue;
      final ship = game.spawner.spawnAmbush(
        spot.$1,
        spot.$2,
        type: game.region.index >= 3 ? EnemyType.elite : EnemyType.raider,
      );
      ship?.aggroTime = 40;
    }
  }

  void _finish({required bool won}) {
    _clear();
    if (won) {
      wins++;
      game.hud.banner.value = BannerInfo('You won the race!');
      game.onRaceWon();
      _wait = 6;
    } else {
      game.hud.banner.value = BannerInfo(
        'Too slow! The racer won. Try again.',
        danger: true,
      );
      _wait = 6;
    }
  }

  void _clear() {
    goal?.removeFromParent();
    goal = null;
    racer?.removeFromParent();
    racer = null;
    for (final m in mines) {
      m.removeFromParent();
    }
    mines.clear();
    for (final w in _pools) {
      game.removeWhirlpool(w);
    }
    _pools.clear();
  }
}

/// A quick allied boat in the Harbour Guard's blue.
final EnemyDefinition kRacer = EnemyDefinition(
  id: 'racer',
  type: EnemyType.guard,
  name: 'Harbour Racer',
  health: 100,
  speed: 180,
  acceleration: 160,
  turnRate: 3.0,
  armor: 0,
  damage: 0,
  reloadSeconds: 99,
  projectileSpeed: 0,
  range: 0,
  detectionRadius: 0,
  coinReward: 0,
  xpReward: 0,
  gunLayout: GunLayout.forward,
  style: kScout.style.recolor(
    sail: const Color(0xFFF5F8FC),
    sailTrim: const Color(0xFF42A5F5),
    flag: const Color(0xFFFFD54F),
  ),
);
