import 'dart:math' as math;
import 'dart:ui';

import '../../models/weapon_definition.dart';
import '../../services/audio_manager.dart';
import '../camera3d.dart';
import '../combat/damage_system.dart';
import '../game_hud_state.dart';
import 'enemy_ship.dart';
import 'ship_component.dart';

enum _Act { idle, slam, sweep }

/// A sea monster: huge, tough and bound to its lair. It has no cannons.
/// Any ship that sails into its waters is attacked with tentacles: a slam
/// that smashes down on one spot (with a red warning ring first), and,
/// when ships are close, a sweep that lashes everything around the beast.
/// Both hurt every ship they reach, friend or foe, and the player's cannons
/// are the only way to stop it. It is fought like a ship otherwise: hits
/// hurt it and it sinks.
class SeaMonster extends EnemyShip {
  SeaMonster({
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

  /// The waters it guards. It never leaves them.
  double lairX = 0, lairY = 0, lairRadius = 640;

  /// Ties the monster to a lair.
  void bindLair(double x, double y, double radius) {
    lairX = x;
    lairY = y;
    lairRadius = radius;
  }

  _Act _act = _Act.idle;
  double _actTime = 0;
  double _slamCool = 3, _sweepCool = 8;
  double _look = 0, _calm = 0;
  bool _roared = false;
  final List<Offset> _strikes = [];
  final List<_Impact> _impacts = [];

  /// Seconds each attack takes to wind up: time to get out of the way.
  static const double slamWind = 1.15, sweepWind = 1.55;

  /// Reach of a slam from the body, and the radius it smashes.
  double get slamReach => radius + 480;
  static const double slamRadius = 150;

  /// Reach of the all-round sweep, from the middle of the body.
  double get sweepRadius => radius + 400;

  double get _rage => enraged ? 0.6 : 1;

  double _flash = 0;
  final Paint _p = Paint();
  final Paint _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  @override
  void update(double dt) {
    super.update(dt);
    if (_flash > 0) _flash -= dt;
    for (final i in _impacts) {
      i.age += dt;
    }
    _impacts.removeWhere((i) => i.age > 0.9);
  }

  @override
  void onDamaged(DamageResult r, int attacker) {
    _flash = 0.14;
    super.onDamaged(r, attacker);
  }

  double _dist(double x, double y) {
    final dx = x - motion.x, dy = y - motion.y;
    return math.sqrt(dx * dx + dy * dy);
  }

  /// The nearest ship inside the lair (the player a little preferred).
  ShipComponent? _pick() {
    ShipComponent? best;
    var bestScore = double.infinity;
    for (final s in game.allShips) {
      if (identical(s, this) || !s.alive || s.invulnerable > 0) continue;
      if (!game.hostile(this, s)) continue;
      final dl = math.sqrt(
        math.pow(s.motion.x - lairX, 2) + math.pow(s.motion.y - lairY, 2),
      );
      if (dl > lairRadius + s.radius) continue;
      var score = _dist(s.motion.x, s.motion.y);
      if (identical(s, game.player)) score *= 0.85;
      if (score < bestScore) {
        bestScore = score;
        best = s;
      }
    }
    return best;
  }

  @override
  void controlUpdate(double dt) {
    _slamCool -= dt;
    _sweepCool -= dt;
    _look -= dt;
    if (_look <= 0) {
      _look = 0.25;
      target = _pick();
    }
    var t = target;
    if (t != null && (!t.alive || t.isRemoved)) t = target = null;

    // It never strays from its lair: back to the middle if it drifts out.
    final home = math.sqrt(
      math.pow(motion.x - lairX, 2) + math.pow(motion.y - lairY, 2),
    );
    double? want;
    var throttle = 0.0;
    if (home > lairRadius * 0.9) {
      want = math.atan2(lairY - motion.y, lairX - motion.x);
      throttle = 1;
    } else if (t != null) {
      final d = _dist(t.motion.x, t.motion.y);
      want = math.atan2(t.motion.y - motion.y, t.motion.x - motion.x);
      // Closes in to slamming range, then holds there.
      throttle = _act != _Act.idle
          ? 0.0
          : d > radius + 300
          ? 1.0
          : 0.1;
    } else if (home > 90) {
      want = math.atan2(lairY - motion.y, lairX - motion.x);
      throttle = 0.4;
    }
    motion.maxSpeed = def.speed * (enraged ? 1.3 : 1.0) * sailFactor;
    motion.update(dt, desiredHeading: want, throttle: throttle);

    if (t == null) {
      _calm += dt;
      // Out of a fight it slowly mends, so hit-and-run does not work.
      if (_calm > 8 && health.fraction < 1) {
        health.heal(health.max * 0.012 * dt);
      }
      if (_act != _Act.idle) _act = _Act.idle;
      _roared = _calm < 20 ? _roared : false;
      return;
    }
    _calm = 0;
    if (!_roared) {
      _roared = true;
      _roar(t);
    }
    if (!enraged && health.fraction < 0.5) {
      enraged = true;
      game.hud.banner.value = BannerInfo(
        'The ${def.name} is ENRAGED!',
        danger: true,
      );
      game.addShake(9);
    }
    _attack(dt, t);
  }

  void _roar(ShipComponent t) {
    if (!identical(t, game.player)) return;
    game.hud.banner.value = BannerInfo(
      'THE ${def.name.toUpperCase()} RISES! Stay clear of its tentacles!',
      danger: true,
    );
    game.addShake(10);
    game.audio.playSfx(Sfx.warning);
  }

  void _attack(double dt, ShipComponent t) {
    switch (_act) {
      case _Act.idle:
        final d = _dist(t.motion.x, t.motion.y);
        // Several ships close by: sweep them all away.
        var near = 0;
        for (final s in game.allShips) {
          if (identical(s, this) || !s.alive || !game.hostile(this, s)) {
            continue;
          }
          if (_dist(s.motion.x, s.motion.y) < sweepRadius) near++;
        }
        if (near > 0 && _sweepCool <= 0 && d < sweepRadius) {
          _act = _Act.sweep;
          _actTime = 0;
          game.audio.playSfx(Sfx.warning);
        } else if (_slamCool <= 0 && d < slamReach) {
          _act = _Act.slam;
          _actTime = 0;
          _strikes.clear();
          _aimSlams(t);
        }
      case _Act.slam:
        _actTime += dt;
        // Follow the target a little, then lock the spot.
        if (_actTime < slamWind * _rage * 0.55) _aimSlams(t);
        if (_actTime >= slamWind * _rage) {
          for (final p in _strikes) {
            _smash(p.dx, p.dy, slamRadius, 0.16, 1.0, push: 260);
          }
          _slamCool = (2.2 + game.region.index * 0.0) * _rage;
          _act = _Act.idle;
          _strikes.clear();
        }
      case _Act.sweep:
        _actTime += dt;
        if (_actTime >= sweepWind * _rage) {
          _smash(motion.x, motion.y, sweepRadius, 0.11, 0.7, push: 380);
          game.addShake(9);
          _sweepCool = 9 * _rage;
          _slamCool = math.max(_slamCool, 1.2);
          _act = _Act.idle;
        }
    }
  }

  /// Picks where the tentacle(s) will come down: the target, led a little,
  /// and, when enraged, a second spot beside it.
  void _aimSlams(ShipComponent t) {
    _strikes.clear();
    final lead = 0.55;
    final tx = t.motion.x + t.motion.vx * lead;
    final ty = t.motion.y + t.motion.vy * lead;
    _strikes.add(Offset(tx, ty));
    if (enraged) {
      ShipComponent? other;
      var bestD = double.infinity;
      for (final s in game.allShips) {
        if (identical(s, this) || identical(s, t) || !s.alive) continue;
        if (!game.hostile(this, s)) continue;
        final d = _dist(s.motion.x, s.motion.y);
        if (d < slamReach && d < bestD) {
          bestD = d;
          other = s;
        }
      }
      if (other != null) {
        _strikes.add(Offset(other.motion.x, other.motion.y));
      } else {
        final a = math.atan2(ty - motion.y, tx - motion.x) + 0.7;
        _strikes.add(Offset(tx + math.cos(a) * 220, ty + math.sin(a) * 220));
      }
    }
  }

  /// A tentacle comes down: every ship in the circle takes a heavy blow
  /// (a share of its own hull, so it hurts at every level), is thrown back
  /// and has its sails torn. Armour does not help.
  void _smash(
    double cx,
    double cy,
    double r,
    double share,
    double base, {
    required double push,
  }) {
    _impacts.add(_Impact(cx, cy, r));
    game.fx.explosion(cx, cy, scale: r > 250 ? 1.2 : 0.8);
    game.fx.splash(cx, cy);
    game.playSfxAt(Sfx.cannonHeavy, cx, cy);
    game.playSfxAt(Sfx.splash, cx, cy);
    final shake = game.player.alive ? 1 : 0;
    if (shake == 1) {
      final dp = math.sqrt(
        math.pow(game.player.motion.x - cx, 2) +
            math.pow(game.player.motion.y - cy, 2),
      );
      if (dp < 1100) game.addShake(7);
    }
    for (final s in game.allShips.toList()) {
      if (identical(s, this) || !s.alive || !game.hostile(this, s)) continue;
      final dx = s.motion.x - cx, dy = s.motion.y - cy;
      final d = math.sqrt(dx * dx + dy * dy);
      if (d > r + s.radius * 0.5) continue;
      s.hit(damage * base + s.health.max * share, attacker: uid, pierce: true);
      s.applyEffect(const ShotEffect(slow: 0.45, slowSeconds: 3), uid);
      final nx = d < 1 ? 1.0 : dx / d, ny = d < 1 ? 0.0 : dy / d;
      s.motion
        ..pushX += nx * push
        ..pushY += ny * push;
    }
  }

  @override
  void onKilled() {
    super.onKilled();
    game.addShake(10);
  }

  /// Height of the head above the water, in world units.
  double get _height => 150 * style.length * drawScale / 120;

  @override
  void render(Canvas canvas) {
    final sinkT = alive
        ? 0.0
        : (sinkTime / ShipComponent.sinkDuration).clamp(0.0, 1.0);
    // The attacks lie on the water, so they are drawn flat first.
    if (alive) {
      canvas.save();
      _flat(canvas);
      canvas.restore();
    }
    final k = style.length * drawScale / 120;
    canvas.save();
    Camera3D.standUp(canvas);
    canvas.scale(k);
    final t = time + uid;

    // Churned, boiling water around the body, and a dark glow beneath.
    final ring = 0.5 + 0.5 * math.sin(t * 2.2);
    _p.shader = Gradient.radial(const Offset(0, 4), 110, [
      Color.fromRGBO(120, 0, 20, 0.30 + 0.12 * ring),
      const Color(0x00780014),
    ]);
    canvas.drawOval(const Rect.fromLTRB(-120, -24, 120, 34), _p);
    _p.shader = null;
    _p.color = Color.fromRGBO(210, 250, 245, 0.2 + 0.12 * ring);
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(0, 4),
        width: 170 + 10 * ring,
        height: 34 + 4 * ring,
      ),
      _p,
    );

    if (sinkT > 0) {
      _p.color = Color.fromRGBO(255, 255, 255, 1 - sinkT);
      canvas.saveLayer(const Rect.fromLTRB(-260, -480, 260, 60), _p);
      canvas.clipRect(const Rect.fromLTRB(-260, -480, 260, 14));
      canvas.translate(0, sinkT * 120);
    } else if (alive) {
      // Bob and sway as it swims; it rears up while winding up a blow.
      final wind = _act == _Act.idle
          ? 0.0
          : (_actTime / (_act == _Act.slam ? slamWind : sweepWind) / _rage)
                .clamp(0.0, 1.0);
      canvas.translate(0, math.sin(t * 1.9) * 2.5 - wind * 14);
      canvas.rotate(math.sin(t * 1.3) * 0.03);
    }

    _tentacles(canvas, t);
    _head(canvas, t);

    if (sinkT > 0) canvas.restore();
    if (alive) {
      // Name tag and health bar float above the head.
      canvas.translate(0, -_height / k + style.length * 0.62 - 8);
      renderOverlay(canvas);
    }
    canvas.restore();
  }

  /// Warning rings and tentacles lying across the water.
  void _flat(Canvas c) {
    final ox = motion.x, oy = motion.y;
    final wind = _act == _Act.idle
        ? 0.0
        : (_actTime / (_act == _Act.slam ? slamWind : sweepWind) / _rage).clamp(
            0.0,
            1.0,
          );
    if (_act == _Act.slam) {
      for (final p in _strikes) {
        final end = Offset(p.dx - ox, p.dy - oy);
        _flatTentacle(c, end, wind);
        // The red ring that tightens as the blow comes down.
        final pulse = 0.5 + 0.5 * math.sin(time * 18);
        _p
          ..style = PaintingStyle.fill
          ..color = Color.fromRGBO(255, 40, 30, 0.10 + 0.22 * wind);
        c.drawCircle(end, slamRadius, _p);
        _line
          ..strokeWidth = 5
          ..color = Color.fromRGBO(255, 70, 50, 0.55 + 0.4 * pulse);
        c.drawCircle(end, slamRadius, _line);
        _line
          ..strokeWidth = 3
          ..color = const Color(0xAAFFFFFF);
        c.drawCircle(end, slamRadius * (1 - 0.8 * wind), _line);
      }
    } else if (_act == _Act.sweep) {
      final reach = sweepRadius;
      _p
        ..style = PaintingStyle.fill
        ..color = Color.fromRGBO(255, 40, 30, 0.06 + 0.12 * wind);
      c.drawCircle(Offset.zero, reach, _p);
      _line
        ..strokeWidth = 5
        ..color = Color.fromRGBO(
          255,
          70,
          50,
          0.45 + 0.4 * (0.5 + 0.5 * math.sin(time * 16)),
        );
      c.drawCircle(Offset.zero, reach, _line);
      // Tentacles spread out all round, reaching further as it winds up.
      for (var i = 0; i < 8; i++) {
        final a = i / 8 * math.pi * 2 + math.sin(time * 2 + i) * 0.12;
        final len = reach * (0.35 + 0.65 * wind);
        _flatTentacle(c, Offset(math.cos(a) * len, math.sin(a) * len), 1);
      }
    }
    // The shock of a blow that has just landed.
    for (final i in _impacts) {
      final f = (i.age / 0.9).clamp(0.0, 1.0);
      _line
        ..strokeWidth = 7 * (1 - f) + 1
        ..color = Color.fromRGBO(255, 255, 255, 0.8 * (1 - f));
      c.drawCircle(
        Offset(i.x - ox, i.y - oy),
        i.radius * (0.4 + 0.8 * f),
        _line,
      );
      _p
        ..style = PaintingStyle.fill
        ..color = Color.fromRGBO(255, 80, 40, 0.25 * (1 - f));
      c.drawCircle(Offset(i.x - ox, i.y - oy), i.radius * (0.3 + 0.6 * f), _p);
    }
    _p.style = PaintingStyle.fill;
  }

  /// A thick tentacle lying on the water from the monster to [end].
  void _flatTentacle(Canvas c, Offset end, double reach) {
    final to = end * reach.clamp(0.25, 1.0);
    final len = to.distance;
    if (len < 4) return;
    final n = Offset(-to.dy / len, to.dx / len);
    final bend = math.sin(time * 5 + end.dx * 0.01) * len * 0.12;
    final mid = to * 0.5 + n * bend;
    final path = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(mid.dx, mid.dy, to.dx, to.dy);
    _line
      ..strokeWidth = 34
      ..color = const Color(0xFF0C3A33);
    c.drawPath(path, _line);
    _line
      ..strokeWidth = 24
      ..color = _tint(const Color(0xFF2E8F7A));
    c.drawPath(path, _line);
    // Suckers along it.
    _p
      ..style = PaintingStyle.fill
      ..color = const Color(0x88D9FFF0);
    for (var i = 1; i <= 6; i++) {
      final f = i / 7;
      final q = Offset.lerp(
        Offset.lerp(Offset.zero, mid, f),
        Offset.lerp(mid, to, f),
        f,
      )!;
      c.drawCircle(q, 5 * (1.1 - f * 0.5), _p);
    }
    c.drawCircle(to, 14, _p..color = const Color(0xFF1B6B5A));
  }

  void _tentacles(Canvas c, double t) {
    final wind = _act == _Act.idle ? 0.0 : 1.0;
    for (var i = 0; i < 9; i++) {
      final f = i / 8 - 0.5; // -0.5 .. 0.5
      final bx = f * 120;
      final sway = math.sin(t * (2.1 + wind) + i * 1.3);
      final up = (70 + (i.isOdd ? 34 : 0) + 10 * sway) * (1 + wind * 0.25);
      final tipX = bx * 1.7 + sway * 26;
      final path = Path()
        ..moveTo(bx, 4)
        ..cubicTo(
          bx + sway * 34,
          -up * 0.3,
          bx * 1.3 - sway * 30,
          -up * 0.75,
          tipX,
          -up,
        );
      _line
        ..strokeWidth = 17
        ..color = const Color(0xFF0A2F2A);
      c.drawPath(path, _line);
      _line
        ..strokeWidth = 11
        ..color = _tint(const Color(0xFF2A8A74));
      c.drawPath(path, _line);
      // Suckers along the underside and a hooked tip.
      _p.color = const Color.fromRGBO(190, 255, 230, 0.55);
      c.drawCircle(Offset(tipX, -up), 3.4, _p);
      c.drawCircle(Offset(bx + sway * 14, -up * 0.5), 2.4, _p);
      c.drawCircle(Offset(bx * 1.15 + sway * 20, -up * 0.75), 2, _p);
    }
  }

  void _head(Canvas c, double t) {
    // Spines along the crest.
    _p.color = _tint(const Color(0xFF0A2F2A));
    for (var i = -3; i <= 3; i++) {
      c.drawPath(
        Path()
          ..moveTo(i * 14.0 - 7, -96 + i.abs() * 9)
          ..lineTo(i * 14.0, -128 + i.abs() * 13)
          ..lineTo(i * 14.0 + 7, -96 + i.abs() * 9)
          ..close(),
        _p,
      );
    }
    // Domed head, dark and scarred.
    final head = Rect.fromCenter(
      center: const Offset(0, -58),
      width: 106,
      height: 118,
    );
    _p
      ..shader = Gradient.linear(
        const Offset(0, -118),
        const Offset(0, -4),
        [
          _tint(const Color(0xFF3F9F86)),
          _tint(const Color(0xFF16584B)),
          _tint(const Color(0xFF082622)),
        ],
        [0, 0.55, 1],
      )
      ..style = PaintingStyle.fill;
    c.drawOval(head, _p);
    _p.shader = null;
    // Mottled spots and old scars.
    _p.color = const Color(0x40082622);
    for (final (x, y, r) in const [
      (-30.0, -82.0, 8.0),
      (24.0, -90.0, 10.0),
      (-8.0, -30.0, 7.0),
      (34.0, -52.0, 6.0),
    ]) {
      c.drawCircle(Offset(x, y), r, _p);
    }
    _line
      ..strokeWidth = 2.5
      ..color = const Color(0x77D9FFF0);
    c.drawLine(const Offset(-34, -96), const Offset(-18, -72), _line);
    c.drawLine(const Offset(30, -100), const Offset(16, -76), _line);
    // Blazing red eyes with slit pupils, and a glow around them.
    final blink = (t * 0.45) % 1 > 0.96 ? 0.2 : 1.0;
    final glow = 0.7 + 0.3 * math.sin(t * 3.0);
    for (final x in const [-22.0, 22.0]) {
      _p.shader = Gradient.radial(Offset(x, -66), 26, [
        Color.fromRGBO(255, 40, 20, 0.55 * glow),
        const Color(0x00FF2814),
      ]);
      c.drawCircle(Offset(x, -66), 26, _p);
      _p.shader = null;
      _p.color = const Color(0xFFFF3B1F);
      c.drawOval(
        Rect.fromCenter(center: Offset(x, -66), width: 22, height: 20 * blink),
        _p,
      );
      _p.color = const Color(0xFFFFD23F);
      c.drawOval(
        Rect.fromCenter(center: Offset(x, -66), width: 12, height: 12 * blink),
        _p,
      );
      _p.color = const Color(0xFF120000);
      c.drawOval(
        Rect.fromCenter(center: Offset(x, -66), width: 4, height: 17 * blink),
        _p,
      );
    }
    // A wide, gaping mouth with rows of teeth; it opens as it winds up.
    final open = _act == _Act.idle ? 0.0 : 1.0;
    _p.color = const Color(0xFF14070A);
    c.drawPath(
      Path()
        ..moveTo(-34, -40)
        ..quadraticBezierTo(0, -20 + open * 12, 34, -40)
        ..quadraticBezierTo(0, -52 - open * 6, -34, -40),
      _p,
    );
    _p.color = const Color(0xFFF5F8FC);
    for (var i = -4; i <= 4; i++) {
      c.drawPath(
        Path()
          ..moveTo(i * 8.0 - 3.2, -42 + (i.abs() * 0.7))
          ..lineTo(i * 8.0, -33 + (i.abs() * 0.6) + open * 3)
          ..lineTo(i * 8.0 + 3.2, -42 + (i.abs() * 0.7))
          ..close(),
        _p,
      );
    }
    if (_flash > 0) {
      _p.color = Color.fromRGBO(255, 255, 255, 0.55 * (_flash / 0.14));
      c.drawOval(head, _p);
    }
  }

  /// A hit paints the beast lighter for a moment.
  Color _tint(Color base) => _flash > 0
      ? Color.lerp(base, const Color(0xFFFFFFFF), 0.5 * (_flash / 0.14))!
      : base;
}

/// A blow that has just landed, drawn as a fading shock ring.
class _Impact {
  _Impact(this.x, this.y, this.radius);

  final double x, y, radius;
  double age = 0;
}
