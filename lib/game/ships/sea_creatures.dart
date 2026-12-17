import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import '../../art/castle_art.dart';
import '../../art/dragon_art.dart';
import '../../models/weapon_definition.dart';
import '../../services/audio_manager.dart';
import '../camera3d.dart';
import '../combat/cannon_projectile.dart';
import '../combat/damage_system.dart';
import '../combat/weapon_system.dart' show Angles;
import '../game_hud_state.dart';
import 'enemy_ship.dart';
import 'ship_component.dart';

/// Shared bits of the creatures and the castle: they are fought like ships
/// (cannon balls hurt them, they sink) but move and attack in their own way.
mixin _Hostile on EnemyShip {
  double dist(double x, double y) {
    final dx = x - motion.x, dy = y - motion.y;
    return math.sqrt(dx * dx + dy * dy);
  }

  /// The nearest living ship this one is hostile to, within [reach]; the
  /// player is a little preferred.
  ShipComponent? nearestFoe(double reach) {
    ShipComponent? best;
    var bestScore = double.infinity;
    for (final s in game.allShips) {
      if (identical(s, this) || !s.alive || s.invulnerable > 0) continue;
      if (!game.hostile(this, s)) continue;
      final d = dist(s.motion.x, s.motion.y);
      if (d > reach) continue;
      final score = identical(s, game.player) ? d * 0.85 : d;
      if (score < bestScore) {
        bestScore = score;
        best = s;
      }
    }
    return best;
  }
}

// ------------------------------------------------------------------ shark

enum _Swim { circle, dash, retreat }

/// A shark. It has no guns: it circles a ship, then dashes in and bites.
/// Fast and hard to hit, but it dies to a few cannon balls.
class Shark extends EnemyShip with _Hostile {
  Shark({
    required super.def,
    required super.ai,
    required super.x,
    required super.y,
    required super.difficulty,
    required super.uid,
    super.heading,
    super.faction,
    super.squad,
    super.leash,
  });

  _Swim _mode = _Swim.circle;
  double _modeT = 2, _bite = 0, _look = 0, _wander = 0, _wanderAng = 0;
  double _dir = 1;
  final math.Random _r = math.Random();
  final Paint _p = Paint();

  @override
  void controlUpdate(double dt) {
    _look -= dt;
    _bite -= dt;
    _modeT -= dt;
    if (_look <= 0) {
      _look = 0.3;
      target = nearestFoe(def.detectionRadius);
    }
    var t = target;
    if (t != null && (!t.alive || t.isRemoved)) t = target = null;
    double? want;
    var throttle = 0.0;
    if (t == null) {
      _wander -= dt;
      if (_wander <= 0) {
        _wander = 2 + _r.nextDouble() * 3;
        _wanderAng = motion.heading + (_r.nextDouble() - 0.5) * 1.8;
      }
      want = _wanderAng;
      throttle = 0.4;
    } else {
      final d = dist(t.motion.x, t.motion.y);
      final toward = math.atan2(t.motion.y - motion.y, t.motion.x - motion.x);
      switch (_mode) {
        case _Swim.circle:
          want = toward + _dir * (d > 360 ? 0.7 : 1.45);
          throttle = 0.8;
          if (_modeT <= 0) {
            _mode = _Swim.dash;
            _modeT = 2.2;
          }
        case _Swim.dash:
          want = toward;
          throttle = 1;
          if (d < radius + t.radius * 0.7 + 12 && _bite <= 0) {
            _bitten(t);
            _mode = _Swim.retreat;
            _modeT = 1.2;
          } else if (_modeT <= 0) {
            _mode = _Swim.circle;
            _modeT = 1.5 + _r.nextDouble() * 1.5;
            _dir = -_dir;
          }
        case _Swim.retreat:
          want = toward + math.pi + _dir * 0.5;
          throttle = 1;
          if (_modeT <= 0) {
            _mode = _Swim.circle;
            _modeT = 2 + _r.nextDouble() * 1.5;
          }
      }
    }
    motion.maxSpeed = def.speed * sailFactor;
    motion.update(dt, desiredHeading: want, throttle: throttle);
  }

  /// The bite: a hit that ignores armour and tears the sails.
  void _bitten(ShipComponent t) {
    _bite = 1.4;
    t.hit(damage + t.health.max * 0.04, attacker: uid, pierce: true);
    t.applyEffect(const ShotEffect(slow: 0.3, slowSeconds: 2), uid);
    game.fx.splash(t.motion.x, t.motion.y);
    game.playSfxAt(Sfx.splash, t.motion.x, t.motion.y);
    if (identical(t, game.player)) game.addShake(4);
  }

  @override
  void render(Canvas canvas) {
    final sinkT = alive
        ? 0.0
        : (sinkTime / ShipComponent.sinkDuration).clamp(0.0, 1.0);
    final a = 1 - sinkT;
    final swim = math.sin(time * 9 + uid);
    // The body, seen through the water.
    canvas.save();
    canvas.rotate(motion.heading);
    _p.color = Color.fromRGBO(30, 50, 66, 0.45 * a);
    canvas.drawOval(const Rect.fromLTRB(-26, -8, 26, 8), _p);
    _p.color = Color.fromRGBO(30, 50, 66, 0.4 * a);
    canvas.drawPath(
      Path()
        ..moveTo(-24, 0)
        ..lineTo(-40, -10 + swim * 5)
        ..lineTo(-36, 0)
        ..lineTo(-40, 10 + swim * 5)
        ..close(),
      _p,
    );
    canvas.restore();
    // The fin cutting the surface, with a white wake behind.
    canvas.save();
    Camera3D.standUp(canvas);
    _p.color = Color.fromRGBO(255, 255, 255, 0.5 * a);
    canvas.drawOval(const Rect.fromLTRB(-20, -3, 14, 3), _p);
    _p.color = Color.fromRGBO(84, 104, 118, a);
    canvas.drawPath(
      Path()
        ..moveTo(-8, 0)
        ..quadraticBezierTo(-4, -16, 8 + swim, -26)
        ..quadraticBezierTo(8, -12, 12, 0)
        ..close(),
      _p,
    );
    _p.color = Color.fromRGBO(190, 205, 214, 0.9 * a);
    canvas.drawPath(
      Path()
        ..moveTo(2, -2)
        ..quadraticBezierTo(4, -10, 8 + swim, -22)
        ..quadraticBezierTo(6, -10, 7, -2)
        ..close(),
      _p,
    );
    if (alive && _mode == _Swim.dash) {
      _p.color = const Color(0xCCFFFFFF);
      canvas.drawOval(const Rect.fromLTRB(2, -2, 22, 3), _p);
    }
    if (alive) {
      canvas.translate(0, -style.length * 0.35);
      renderOverlay(canvas);
    }
    canvas.restore();
  }

  @override
  void onKilled() {
    super.onKilled();
    game.fx.splash(motion.x, motion.y);
  }
}

// ----------------------------------------------------------------- dragon

class _Meteor {
  _Meteor(this.x, this.y, this.t);
  final double x, y;
  double t;
}

/// The dragon of the volcano. It flies over the sea, not on it: it keeps
/// circling a ship, breathes a wide fan of fire after a warning glow, and
/// rains burning rocks down on spots marked with red rings. It mends when
/// left alone, so it has to be fought to the end.
class Dragon extends EnemyShip with _Hostile {
  Dragon({
    required super.def,
    required super.ai,
    required super.x,
    required super.y,
    required super.difficulty,
    required super.uid,
    super.heading,
    super.faction,
    super.squad,
    super.leash,
  });

  double homeX = 0, homeY = 0;

  /// Ties the dragon to its volcano.
  void bindHome(double x, double y) {
    homeX = x;
    homeY = y;
  }

  /// How far from the volcano it will chase a ship.
  static const double leashRadius = 2100;
  static const double windUp = 1.1;
  static const double rainWind = 1.4;

  double _look = 0, _orbit = 0, _calm = 0, _flash = 0;
  double _breathCool = 3, _rainCool = 9;
  double _breathT = -1, _aim = 0;
  bool _roared = false;
  final List<_Meteor> _meteors = [];
  final List<_Meteor> _impacts = [];
  final Paint _p = Paint();
  final Paint _line = Paint()..style = PaintingStyle.stroke;

  double get _rage => enraged ? 0.65 : 1;

  @override
  void update(double dt) {
    super.update(dt);
    if (_flash > 0) _flash -= dt;
    for (final i in _impacts) {
      i.t += dt;
    }
    _impacts.removeWhere((i) => i.t > 0.8);
  }

  @override
  void onDamaged(DamageResult r, int attacker) {
    _flash = 0.14;
    super.onDamaged(r, attacker);
  }

  @override
  void controlUpdate(double dt) {
    _breathCool -= dt;
    _rainCool -= dt;
    _look -= dt;
    _orbit += dt * (enraged ? 0.9 : 0.6);
    if (_look <= 0) {
      _look = 0.3;
      final foe = nearestFoe(def.detectionRadius);
      target =
          foe != null &&
              math.sqrt(
                    math.pow(foe.motion.x - homeX, 2) +
                        math.pow(foe.motion.y - homeY, 2),
                  ) <
                  leashRadius
          ? foe
          : null;
    }
    var t = target;
    if (t != null && (!t.alive || t.isRemoved)) t = target = null;
    _meteorUpdate(dt);

    double? want;
    var throttle = 0.0;
    if (t == null) {
      // Back to the volcano, circling it slowly.
      final dh = dist(homeX, homeY);
      final around = _orbit + math.pi / 2;
      want = dh > 460
          ? math.atan2(homeY - motion.y, homeX - motion.x)
          : math.atan2(homeY - motion.y, homeX - motion.x) + around * 0 + 1.2;
      throttle = dh > 460 ? 0.8 : 0.35;
      _calm += dt;
      _breathT = -1;
      _roared = _calm < 20 ? _roared : false;
      if (_calm > 10 && health.fraction < 1) {
        health.heal(health.max * 0.01 * dt);
      }
    } else {
      _calm = 0;
      if (!_roared) {
        _roared = true;
        if (identical(t, game.player)) {
          game.hud.banner.value = BannerInfo(
            'THE ${def.name.toUpperCase()} ROARS! Watch the red rings and the glow!',
            danger: true,
          );
          game.addShake(8);
          game.audio.playSfx(Sfx.warning);
        }
      }
      if (!enraged && health.fraction < 0.5) {
        enraged = true;
        game.hud.banner.value = BannerInfo(
          'The ${def.name} is ENRAGED!',
          danger: true,
        );
        game.addShake(8);
      }
      final d = dist(t.motion.x, t.motion.y);
      final toward = math.atan2(t.motion.y - motion.y, t.motion.x - motion.x);
      if (_breathT >= 0) {
        // Hangs in the air, head on the target, while the fire gathers.
        want = toward;
        throttle = 0.12;
        _breathT += dt;
        _aim += Angles.diff(_aim, toward).clamp(-0.6 * dt, 0.6 * dt);
        if (_breathT >= windUp * _rage) _breathe();
      } else {
        // Circles the ship at a distance, closing in to breathe.
        final spot = Offset(
          t.motion.x + math.cos(_orbit * 1.4) * 430,
          t.motion.y + math.sin(_orbit * 1.4) * 430,
        );
        want = math.atan2(spot.dy - motion.y, spot.dx - motion.x);
        throttle = dist(spot.dx, spot.dy) > 140 ? 1 : 0.5;
        if (_breathCool <= 0 && d < 600) {
          _breathT = 0;
          _aim = toward;
        } else if (_rainCool <= 0 && d < 950) {
          _rainCool = 11 * _rage;
          _aimRain(t);
        }
      }
    }
    motion.maxSpeed = def.speed * (enraged ? 1.25 : 1) * sailFactor;
    motion.update(dt, desiredHeading: want, throttle: throttle);
  }

  /// The breath: a wide fan of burning balls.
  void _breathe() {
    _breathT = -1;
    _breathCool = 4.4 * _rage;
    final n = enraged ? 9 : 7;
    for (var k = 0; k < n; k++) {
      final a = _aim + (k - (n - 1) / 2) * 0.1;
      game.projectiles.spawn(
        x: motion.x + math.cos(_aim) * 60,
        y: motion.y + math.sin(_aim) * 60,
        angle: a,
        speed: 330,
        damage: damage,
        range: def.range * 1.15,
        team: ProjectilePool.teamEnemy,
        owner: uid,
        effect: const ShotEffect(burnDps: 11, burnSeconds: 4),
      );
    }
    game.fx.explosion(
      motion.x + math.cos(_aim) * 70,
      motion.y + math.sin(_aim) * 70,
      scale: 0.9,
    );
    game.playSfxAt(Sfx.cannonHeavy, motion.x, motion.y);
    if (game.player.alive &&
        dist(game.player.motion.x, game.player.motion.y) < 900) {
      game.addShake(5);
    }
  }

  /// Marks spots around the target for burning rocks to fall on.
  void _aimRain(ShipComponent t) {
    final n = enraged ? 5 : 4;
    for (var k = 0; k < n; k++) {
      final a = k * math.pi * 2 / n + _orbit;
      final spread = k == 0 ? 0.0 : 190.0;
      final lead = k == 0 ? 0.8 : 0.0;
      _meteors.add(
        _Meteor(
          t.motion.x + t.motion.vx * lead + math.cos(a) * spread,
          t.motion.y + t.motion.vy * lead + math.sin(a) * spread,
          0,
        ),
      );
    }
  }

  void _meteorUpdate(double dt) {
    for (final m in _meteors) {
      m.t += dt;
    }
    final fall = _meteors.where((m) => m.t >= rainWind * _rage).toList();
    for (final m in fall) {
      _meteors.remove(m);
      _impacts.add(_Meteor(m.x, m.y, 0));
      game.fx.explosion(m.x, m.y, scale: 1.1);
      game.playSfxAt(Sfx.explosion, m.x, m.y);
      for (final s in game.allShips.toList()) {
        if (identical(s, this) || !s.alive || !game.hostile(this, s)) continue;
        if (math.sqrt(
              math.pow(s.motion.x - m.x, 2) + math.pow(s.motion.y - m.y, 2),
            ) >
            130 + s.radius * 0.4) {
          continue;
        }
        s.hit(damage * 0.9 + s.health.max * 0.06, attacker: uid, pierce: true);
        s.applyEffect(const ShotEffect(burnDps: 9, burnSeconds: 3), uid);
      }
    }
    if (_impacts.isNotEmpty && game.player.alive) game.addShake(1.5);
  }

  @override
  void onKilled() {
    super.onKilled();
    game.addShake(12);
    game.hud.banner.value = BannerInfo('The ${def.name} has fallen!');
  }

  double get _k => style.length * drawScale / 350;
  double get _lift => (120 + math.sin(time * 2.2) * 6) * _k;

  @override
  void render(Canvas canvas) {
    final sinkT = alive
        ? 0.0
        : (sinkTime / ShipComponent.sinkDuration).clamp(0.0, 1.0);
    if (alive) {
      canvas.save();
      _flat(canvas);
      canvas.restore();
    }
    final k = _k;
    // The shadow on the water.
    _p.color = Color.fromRGBO(0, 20, 40, 0.28 * (1 - sinkT));
    canvas.drawOval(Rect.fromLTRB(-120 * k, -22 * k, 120 * k, 26 * k), _p);

    canvas.save();
    Camera3D.standUp(canvas);
    canvas.scale(k);
    if (sinkT > 0) {
      _p.color = Color.fromRGBO(255, 255, 255, 1 - sinkT);
      canvas.saveLayer(const Rect.fromLTRB(-340, -420, 340, 200), _p);
      canvas.translate(0, sinkT * 160);
      canvas.rotate(sinkT * 0.9);
    }
    final facing = math.cos(motion.heading + Camera3D.yaw) >= 0 ? 1.0 : -1.0;
    canvas.translate(0, -_lift / k);
    canvas.scale(facing, 1);
    final glow = _breathT >= 0 ? (_breathT / windUp).clamp(0.0, 1.0) : 0.0;
    DragonArt.paint(
      canvas,
      t: time,
      glow: glow,
      hurt: _flash > 0 ? _flash / 0.14 : 0,
      seed: uid.toDouble(),
    );
    if (sinkT > 0) canvas.restore();
    canvas.restore();
    if (alive) {
      canvas.save();
      Camera3D.standUp(canvas);
      canvas.translate(0, -_lift - 150 * k);
      renderOverlay(canvas);
      canvas.restore();
    }
  }

  /// Warnings drawn on the water: the fan of fire, and the red rings where
  /// burning rocks are about to fall.
  void _flat(Canvas c) {
    final ox = motion.x, oy = motion.y;
    if (_breathT >= 0) {
      final w = (_breathT / windUp).clamp(0.0, 1.0);
      _p.color = Color.fromRGBO(255, 90, 20, 0.08 + 0.2 * w);
      c.drawPath(
        Path()
          ..moveTo(0, 0)
          ..lineTo(
            math.cos(_aim - 0.34) * def.range * 1.1,
            math.sin(_aim - 0.34) * def.range * 1.1,
          )
          ..lineTo(
            math.cos(_aim + 0.34) * def.range * 1.1,
            math.sin(_aim + 0.34) * def.range * 1.1,
          )
          ..close(),
        _p,
      );
    }
    for (final m in _meteors) {
      final w = (m.t / (rainWind * _rage)).clamp(0.0, 1.0);
      final at = Offset(m.x - ox, m.y - oy);
      final pulse = 0.5 + 0.5 * math.sin(time * 18);
      _p.color = Color.fromRGBO(255, 60, 20, 0.1 + 0.22 * w);
      c.drawCircle(at, 130, _p);
      _line
        ..strokeWidth = 5
        ..color = Color.fromRGBO(255, 90, 40, 0.55 + 0.4 * pulse);
      c.drawCircle(at, 130, _line);
      _line
        ..strokeWidth = 3
        ..color = const Color(0xAAFFFFFF);
      c.drawCircle(at, 130 * (1 - 0.8 * w), _line);
    }
    for (final i in _impacts) {
      final f = (i.t / 0.8).clamp(0.0, 1.0);
      _line
        ..strokeWidth = 6 * (1 - f)
        ..color = Color.fromRGBO(255, 170, 60, 0.8 * (1 - f));
      c.drawCircle(Offset(i.x - ox, i.y - oy), 130 * (0.4 + 0.8 * f), _line);
    }
  }
}

// ----------------------------------------------------------------- castle

/// A castle on the coast. It cannot move, but its cannons reach a long way:
/// every ship that comes within range is shelled, friend or foe of its
/// flag. Sink it with cannon fire from out of its reach or by braving it.
class Castle extends EnemyShip with _Hostile {
  Castle({
    required super.def,
    required super.ai,
    required super.x,
    required super.y,
    required super.difficulty,
    required super.uid,
    super.heading,
    super.faction,
    super.squad,
    super.leash,
  }) : _fx = x,
       _fy = y;

  final double _fx, _fy;
  double _look = 0, _cool = 2, _aim = 0, _flash = 0, _muzzle = 0;
  final Paint _p = Paint();
  @override
  bool get removeWhenSunk => true;

  /// The whole castle is one solid target: a ball that reaches its walls hits
  /// it, from any side. It never turns, only its guns do.
  @override
  bool hullContains(double x, double y, {double pad = 5}) {
    final dx = x - _fx, dy = y - _fy;
    final r = style.length * 0.6 * drawScale + pad;
    return dx * dx + dy * dy <= r * r;
  }

  @override
  void update(double dt) {
    // A castle stands where it was built, whatever bumps it.
    motion
      ..x = _fx
      ..y = _fy
      ..heading = 0
      ..speed = 0
      ..pushX = 0
      ..pushY = 0;
    super.update(dt);
    motion
      ..x = _fx
      ..y = _fy
      ..heading = 0;
    position.setValues(_fx, _fy);
    if (_flash > 0) _flash -= dt;
    if (_muzzle > 0) _muzzle -= dt;
  }

  @override
  void onDamaged(DamageResult r, int attacker) {
    _flash = 0.14;
    super.onDamaged(r, attacker);
  }

  @override
  void controlUpdate(double dt) {
    _cool -= dt;
    _look -= dt;
    motion.speed = 0;
    if (_look <= 0) {
      _look = 0.35;
      target = nearestFoe(def.range * 0.98);
    }
    var t = target;
    if (t != null && (!t.alive || t.isRemoved)) t = target = null;
    if (t == null) return;
    final d = dist(t.motion.x, t.motion.y);
    // Leads the target, as a gunner would.
    final flight = d / def.projectileSpeed;
    final ax = t.motion.x + t.motion.vx * flight;
    final ay = t.motion.y + t.motion.vy * flight;
    _aim = math.atan2(ay - motion.y, ax - motion.x);
    if (_cool > 0) return;
    _cool = def.reloadSeconds * (health.fraction < 0.4 ? 0.75 : 1);
    _muzzle = 0.2;
    final n = def.shots;
    for (var k = 0; k < n; k++) {
      final a =
          _aim + (k - (n - 1) / 2) * 0.09 + (_rnd2.nextDouble() - 0.5) * 0.05;
      game.projectiles.spawn(
        x: motion.x + math.cos(a) * 90,
        y: motion.y + math.sin(a) * 90,
        angle: a,
        speed: def.projectileSpeed,
        damage: damage,
        range: def.range * 1.1,
        team: ProjectilePool.teamEnemy,
        owner: uid,
      );
    }
    game.fx.muzzle(
      motion.x + math.cos(_aim) * 90,
      motion.y + math.sin(_aim) * 90,
      _aim,
    );
    game.playSfxAt(Sfx.cannonHeavy, motion.x, motion.y, volume: 0.6);
  }

  final math.Random _rnd2 = math.Random();

  @override
  void onKilled() {
    super.onKilled();
    game.addShake(9);
    game.fx.explosion(motion.x, motion.y, scale: 2.2);
  }

  @override
  void render(Canvas canvas) {
    final sinkT = alive
        ? 0.0
        : (sinkTime / ShipComponent.sinkDuration).clamp(0.0, 1.0);
    final k = style.length * drawScale / 300;
    canvas.save();
    Camera3D.standUp(canvas);
    canvas.scale(k);
    if (sinkT > 0) {
      // The walls crumble into rubble and the smoke drifts off.
      _p.color = Color.fromRGBO(255, 255, 255, 1 - sinkT * 0.6);
      canvas.saveLayer(CastleArt.bounds.inflate(40), _p);
      canvas.clipRect(const Rect.fromLTRB(-220, -400, 220, 20));
      canvas.translate(0, sinkT * 150);
    }
    canvas.drawPicture(CastleArt.still);
    CastleArt.paintLive(
      canvas,
      t: time,
      aim: Offset(math.cos(_aim), math.sin(_aim)),
      muzzle: _muzzle > 0 ? _muzzle / 0.2 : 0,
      hurt: 1 - health.fraction,
      alive: alive,
    );
    if (flashWhite > 0) {
      _p.color = Color.fromRGBO(255, 255, 255, 0.35 * flashWhite);
      canvas.drawRect(CastleArt.bounds, _p);
    }
    if (sinkT > 0) canvas.restore();
    if (alive) {
      canvas.translate(0, -360);
      renderOverlay(canvas);
    }
    canvas.restore();
  }

  double get flashWhite => _flash > 0 ? _flash / 0.14 : 0;
}

// ---------------------------------------------------------------- captain

/// An enemy captain. He fights like an elite ship; once he is beaten he
/// strikes his colours instead of sinking, and any ship that comes
/// alongside takes him prisoner. If nobody does, he mends and fights on.
class CaptainShip extends EnemyShip {
  CaptainShip({
    required super.def,
    required super.ai,
    required super.x,
    required super.y,
    required super.difficulty,
    required super.uid,
    super.heading,
    super.faction,
    super.squad,
    super.leash,
  });

  /// Health fraction at which he gives up.
  static const double yieldAt = 0.28;

  /// Seconds alongside needed to take him, and how long he waits for it.
  static const double boardTime = 2.2, patience = 30;

  bool surrendered = false;
  double _wait = 0, _board = 0;
  bool taken = false;
  final Paint _p = Paint();

  @override
  DamageResult hit(
    double damage, {
    int attacker = 0,
    bool pierce = false,
    bool flash = true,
  }) {
    if (!alive || invulnerable > 0 || surrendered) {
      return const DamageResult(0, false);
    }
    // A blow never sinks him outright: it leaves him beaten.
    final room = health.current - health.max * 0.05;
    if (room <= 0) {
      _yield();
      return const DamageResult(0, false);
    }
    final r = super.hit(
      math.min(damage, room),
      attacker: attacker,
      pierce: pierce,
      flash: flash,
    );
    if (alive && !surrendered && health.fraction <= yieldAt) _yield();
    return r;
  }

  void _yield() {
    if (surrendered) return;
    surrendered = true;
    _wait = 0;
    _board = 0;
    invulnerable = 9999;
    burnTime = 0;
    motion.speed = 0;
    game.onCaptainBeaten(this);
  }

  /// He mends and fights again when nobody came to take him.
  void _recover() {
    surrendered = false;
    invulnerable = 0;
    health.heal(health.max * 0.35);
    game.hud.banner.value = BannerInfo(
      'The captain has escaped and is fighting again!',
      danger: true,
    );
  }

  @override
  void controlUpdate(double dt) {
    if (!surrendered) {
      super.controlUpdate(dt);
      return;
    }
    // Dead in the water, white flag up.
    motion.maxSpeed = 0;
    motion.update(dt, desiredHeading: null, throttle: 0);
    _wait += dt;
    final p = game.player;
    if (p.alive && _gap(p) < radius + p.radius + 60) {
      _board += dt;
      if (_board >= boardTime) {
        taken = true;
        game.onCaptainTaken(this);
        return;
      }
    } else {
      _board = math.max(0, _board - dt * 0.5);
    }
    if (_wait > patience) _recover();
  }

  double _gap(ShipComponent o) {
    final dx = o.motion.x - motion.x, dy = o.motion.y - motion.y;
    return math.sqrt(dx * dx + dy * dy);
  }

  /// How far the boarding party has got, 0..1.
  double get boarding => (_board / boardTime).clamp(0.0, 1.0);

  /// Seconds before he escapes.
  double get timeLeft => math.max(0, patience - _wait);

  late final TextPainter _white = TextPainter(
    text: const TextSpan(
      text: 'SURRENDERED - sail alongside!',
      style: TextStyle(
        fontFamily: 'Lilita',
        fontSize: 12,
        color: Color(0xFFFFFFFF),
        shadows: [Shadow(color: Color(0xFF000000), blurRadius: 3)],
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void renderOverlay(Canvas canvas) {
    if (!surrendered) {
      super.renderOverlay(canvas);
      return;
    }
    if (!alive) return;
    // A white flag, the prompt and the boarding bar.
    _p.color = const Color(0xFFFFFFFF);
    final w = math.sin(time * 6) * 3;
    canvas.drawPath(
      Path()
        ..moveTo(0, -16)
        ..lineTo(22 + w, -10)
        ..lineTo(0, -4)
        ..close(),
      _p,
    );
    _white.paint(canvas, Offset(-_white.width / 2, 6));
    _p.color = const Color(0xCC071827);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-40, 24, 80, 7),
        const Radius.circular(3),
      ),
      _p,
    );
    _p.color = const Color(0xFF66BB6A);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-39, 25, 78 * boarding, 5),
        const Radius.circular(2),
      ),
      _p,
    );
  }
}
