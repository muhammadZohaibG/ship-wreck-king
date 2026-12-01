import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../art/ship_25d_painter.dart' show SceneLight;
import '../camera3d.dart';
import '../../models/mission_definition.dart';
import '../game_hud_state.dart';
import '../ship_wreck_game.dart';
import 'treasure_component.dart';

/// Draws [draw] upright at sea point (x, y): undoes the sea plane's squash
/// so heights point straight up the screen.
void _upright(Canvas c, double x, double y, void Function() draw) {
  c.save();
  c.translate(x, y);
  Camera3D.standUp(c);
  draw();
  c.restore();
}

// --------------------------------------------------------------- whirlpool

enum _Swirl { gap, grow, live, fade }

/// A whirlpool: drags every ship toward its eye in a spiral and grinds
/// down the hull of every ship inside it, gently at the edge and hard in
/// the eye.
class Whirlpool extends Component with HasGameReference<ShipWreckGame> {
  Whirlpool(this.x, this.y, {this.radius = 190, this.cycles = true})
    : super(priority: 3) {
    if (cycles) {
      // A sea starts with its whirlpools already turning, each with a
      // different time left, so they do not all vanish together.
      _left = 20 + _rnd.nextDouble() * 35;
    }
  }

  /// Where it is now. A whirlpool of the sea does not stay put: when it
  /// dies away it opens again somewhere else.
  double x, y;

  /// Radius at full size; the whirlpool grows to it and shrinks away.
  final double radius;

  /// Whether it fades away and comes back (the sea's own ones). A whirlpool
  /// set by a mission stays until the mission is over.
  final bool cycles;

  final math.Random _rnd = math.Random();

  /// 0 = gone, 1 = full size.
  double scale = 1;
  _Swirl _phase = _Swirl.live;
  double _left = 1e9;

  /// Seconds to form and to die away.
  static const double _grow = 4;

  /// The size it is right now.
  double get size => radius * scale;

  /// True while it is big enough to matter: it pulls, hurts, shows on the
  /// radar and is steered round.
  bool get active => scale > 0.2;

  double _t = 0;
  final Map<int, double> _grind = {};
  double _warnCooldown = 0;

  /// Hull damage per second at the rim and in the eye (ignores armour). It
  /// grows toward the eye, so the deeper a ship is dragged the faster it
  /// breaks up.
  static const double rimDps = 7, eyeDps = 48;

  bool covers(double px, double py, [double factor = 1]) {
    final dx = px - x, dy = py - y, r = size * factor;
    return dx * dx + dy * dy < r * r;
  }

  /// Picks a new place anywhere in the ocean, sometimes close to the
  /// captain, so one can open up out of nowhere.
  void _moveAway() {
    final map = game.map;
    final p = game.player.motion;
    for (var i = 0; i < 12; i++) {
      final near = _rnd.nextDouble() < 0.4 && game.player.alive;
      final at = near
          ? map.randomOpenPoint(_rnd, p.x, p.y, 550, 1500, pad: 220)
          : map.randomOpenPoint(
              _rnd,
              map.portX,
              map.portY,
              1000,
              map.size * 0.46,
              pad: 220,
            );
      if (at == null) continue;
      // Never right in front of the harbour, and clear of other whirlpools.
      if (map.distanceToNearestHarbor(at.$1, at.$2) < 700) continue;
      var clear = true;
      for (final w in game.whirlpools) {
        if (identical(w, this)) continue;
        if ((w.x - at.$1).abs() + (w.y - at.$2).abs() < 700) clear = false;
      }
      if (!clear) continue;
      x = at.$1;
      y = at.$2;
      return;
    }
  }

  /// Tells the captain when one opens nearby.
  void _announce() {
    if (!game.isReady || !game.player.alive) return;
    final dx = game.player.motion.x - x, dy = game.player.motion.y - y;
    if (dx * dx + dy * dy < 1300 * 1300) {
      game.hud.banner.value = BannerInfo(
        'A whirlpool opens in the sea! Keep clear!',
        danger: true,
      );
    }
  }

  /// Forms, rages, dies away, rests, and forms again somewhere new.
  void _cycle(double dt) {
    if (!cycles) return;
    _left -= dt;
    switch (_phase) {
      case _Swirl.gap:
        scale = 0;
        if (_left <= 0) {
          _phase = _Swirl.grow;
          _left = _grow;
          _announce();
        }
      case _Swirl.grow:
        scale = (1 - _left / _grow).clamp(0.0, 1.0);
        if (_left <= 0) {
          _phase = _Swirl.live;
          _left = 25 + _rnd.nextDouble() * 30;
        }
      case _Swirl.live:
        scale = 1;
        if (_left <= 0) {
          _phase = _Swirl.fade;
          _left = _grow;
        }
      case _Swirl.fade:
        scale = (_left / _grow).clamp(0.0, 1.0);
        if (_left <= 0) {
          _phase = _Swirl.gap;
          _left = 6 + _rnd.nextDouble() * 22;
          _moveAway();
        }
    }
  }

  @override
  void update(double dt) {
    _t += dt;
    _cycle(dt);
    if (_warnCooldown > 0) _warnCooldown -= dt;
    if (!active) return;
    final r = size;
    for (final s in game.allShips) {
      if (!s.alive) continue;
      final dx = x - s.motion.x, dy = y - s.motion.y;
      final d = math.sqrt(dx * dx + dy * dy);
      final reach = r * 1.35;
      if (d > reach) continue;
      final f = 1 - d / reach;
      // Right in the eye there is no direction to pull; just spin.
      final nx = d < 1 ? 0.0 : dx / d, ny = d < 1 ? 0.0 : dy / d;
      // Inward pull plus a counter-clockwise swirl.
      final pull = 70 * f * scale, swirl = 95 * f * scale;
      s.motion
        ..pushX += (nx * pull - ny * swirl) * dt
        ..pushY += (ny * pull + nx * swirl) * dt;
      if (identical(s, game.player) && _warnCooldown <= 0 && f > 0.25) {
        _warnCooldown = 8;
        game.hud.banner.value = BannerInfo(
          'Whirlpool! Steer hard away!',
          danger: true,
        );
      }
      if (d < r) {
        final depth = 1 - d / r;
        final dps = rimDps + (eyeDps - rimDps) * math.pow(depth, 1.5);
        final g = (_grind[s.uid] ?? 0) + dt;
        if (g >= 0.4) {
          _grind[s.uid] = 0;
          s.hit(dps * g, pierce: true);
        } else {
          _grind[s.uid] = g;
        }
      }
    }
  }

  final Paint _p = Paint();
  final Paint _arm = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  @override
  void render(Canvas canvas) {
    if (!active && scale < 0.03) return;
    if (!game.seaView.inflate(size * 1.4).contains(Offset(x, y))) return;
    final c = Offset(x, y);
    final rim = size * 1.1;
    // A soft darkening of the water around it.
    _p.shader = Gradient.radial(
      c,
      size * 1.35,
      [const Color(0x50062A3A), const Color(0x00062A3A)],
      [0.8, 1],
    );
    canvas.drawCircle(c, size * 1.35, _p);
    _p.shader = null;

    // The funnel, seen through its opening: the far wall is lit and
    // slopes down to an eye that sits low toward the near rim (the near
    // wall drops away out of sight), with foam spiralling into it.
    canvas.save();
    canvas.translate(x, y);
    // Work in view space so the eye always sits toward the viewer.
    canvas.rotate(-Camera3D.yaw);
    final open = Path()
      ..addOval(Rect.fromCircle(center: Offset.zero, radius: rim));
    canvas.save();
    canvas.clipPath(open);
    final eye = Offset(0, rim * 0.42);
    _p.shader = Gradient.radial(
      eye,
      rim * 1.5,
      [
        const Color(0xFF000306),
        const Color(0xFF01131E),
        const Color(0xFF07384A),
        const Color(0xFF1A7F96),
        const Color(0xFF59C3D2),
      ],
      [0, 0.2, 0.42, 0.74, 1],
    );
    canvas.drawRect(Rect.fromCircle(center: Offset.zero, radius: rim), _p);
    _p.shader = null;
    // Terraces of water stepping down into the dark: each ring sits a
    // little nearer the eye and a little darker, like a hole dug deep.
    for (var k = 1; k <= 6; k++) {
      final t = k / 7;
      final c = Offset.lerp(Offset.zero, eye, t * 0.95)!;
      final r = rim * (1 - t * 0.86);
      _p.color = Color.fromRGBO(0, 18, 28, 0.10 + 0.06 * t);
      canvas.drawCircle(c, r, _p);
      _arm
        ..strokeWidth = 1.6
        ..color = Color.fromRGBO(170, 235, 250, 0.16 * (1 - t));
      canvas.drawCircle(c, r, _arm);
    }
    // Foam streaks spiralling down, thinning and fading into the dark.
    const arms = 4, steps = 40;
    for (var arm = 0; arm < arms; arm++) {
      Offset? prev;
      for (var k = 0; k <= steps; k++) {
        final f = k / steps; // 0 at the rim, 1 at the eye
        final a = arm / arms * math.pi * 2 + _t * (1.2 + 1.5 * f) + f * 4.2;
        final rimPt = Offset(math.cos(a) * rim, math.sin(a) * rim);
        // Ease toward the eye: fast at first, then a tight spiral.
        final e = 1 - math.pow(1 - f, 1.6).toDouble();
        final pt = Offset.lerp(rimPt, eye, e)!;
        if (prev != null) {
          _arm
            ..strokeWidth = 3 * (1 - f) + 0.5
            ..color = Color.fromRGBO(
              225,
              248,
              255,
              0.45 * math.pow(1 - f, 1.5),
            );
          canvas.drawLine(prev, pt, _arm);
        }
        prev = pt;
      }
    }
    // Glow of churning spray in the throat.
    _p.shader = Gradient.radial(eye, rim * 0.22, [
      const Color(0x33BFEFFF),
      const Color(0x00BFEFFF),
    ]);
    canvas.drawCircle(eye, rim * 0.22, _p);
    // The overhanging near lip throws the near slope into shadow.
    _p.shader = Gradient.linear(Offset(0, rim * 0.35), Offset(0, rim), [
      const Color(0x00000000),
      const Color(0xB3000A12),
    ]);
    canvas.drawRect(Rect.fromCircle(center: Offset.zero, radius: rim), _p);
    // Sunlit upper edge of the far wall.
    _p.shader = Gradient.linear(Offset(0, -rim), Offset(0, -rim * 0.45), [
      const Color(0x66E9FFFF),
      const Color(0x00E9FFFF),
    ]);
    canvas.drawRect(Rect.fromCircle(center: Offset.zero, radius: rim), _p);
    _p.shader = null;
    canvas.restore();
    // Thin foam edge.
    _arm
      ..strokeWidth = 2.5
      ..color = const Color(0x99F0FFFC);
    canvas.drawCircle(Offset.zero, rim, _arm);
    canvas.restore();
  }
}

// ----------------------------------------------------------------- whales

class Whale extends Component with HasGameReference<ShipWreckGame> {
  Whale(this.x, this.y, this.heading, {this.length = 150}) : super(priority: 3);

  double x, y, heading;
  final double length;
  double _t = math.Random().nextDouble() * 20;
  static const double period = 24, surfaceTime = 6;

  bool get surfaced => _t % period < surfaceTime;

  /// Whether the captain has already sighted this whale.
  bool spotted = false;

  /// How close the player must come to a surfaced whale to spot it.
  static const double spotRange = 230;

  @override
  void update(double dt) {
    _t += dt;
    if (!spotted && surfaced && game.isReady && game.player.alive) {
      final dx = game.player.motion.x - x, dy = game.player.motion.y - y;
      if (dx * dx + dy * dy < spotRange * spotRange) {
        spotted = true;
        game.onLandmarkFound(LandmarkKind.whales, x, y);
      }
    }
    final speed = surfaced ? 22.0 : 34.0;
    x += math.cos(heading) * speed * dt;
    y += math.sin(heading) * speed * dt;
    final m = game.map;
    if (!m.inBounds(x, y, 300) || m.obstacleAt(x, y, 120) != null) {
      heading += math.pi * 0.75;
    }
    if (!surfaced) return;
    // Ships bump off a surfaced whale.
    for (final s in game.allShips) {
      if (!s.alive) continue;
      final dx = s.motion.x - x, dy = s.motion.y - y;
      final r = length * 0.38 + s.radius;
      final d2 = dx * dx + dy * dy;
      if (d2 > r * r || d2 < 1) continue;
      final d = math.sqrt(d2);
      s.motion
        ..pushX += dx / d * 120 * dt * 6
        ..pushY += dy / d * 120 * dt * 6
        ..speed *= 0.9;
    }
  }

  final Paint _p = Paint();
  final Paint _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  /// Top-down outline of the body at [w] of its full width: a rounded
  /// head tapering to the tail stock (heading along +x).
  static Path _body(double L, double B, double w, double l) => Path()
    ..moveTo(L * 0.5 * l, 0)
    ..cubicTo(
      L * 0.5 * l,
      -B * 0.5 * w,
      L * 0.2 * l,
      -B * 0.55 * w,
      -L * 0.05 * l,
      -B * 0.45 * w,
    )
    ..quadraticBezierTo(
      -L * 0.35 * l,
      -B * 0.22 * w,
      -L * 0.48 * l,
      -B * 0.06 * w,
    )
    ..lineTo(-L * 0.48 * l, B * 0.06 * w)
    ..quadraticBezierTo(
      -L * 0.35 * l,
      B * 0.22 * w,
      -L * 0.05 * l,
      B * 0.45 * w,
    )
    ..cubicTo(
      L * 0.2 * l,
      B * 0.55 * w,
      L * 0.5 * l,
      B * 0.5 * w,
      L * 0.5 * l,
      0,
    )
    ..close();

  @override
  void render(Canvas canvas) {
    if (!game.seaView.inflate(length).contains(Offset(x, y))) return;
    final phase = _t % period;
    final L = length, B = length * 0.3;
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(heading);
    if (!surfaced) {
      // A dark shape gliding under the surface, and rings above it.
      _p.color = const Color(0x40021520);
      canvas.drawPath(_body(L, B, 1, 1), _p);
      final r = 20 + (phase * 6) % 50;
      _line
        ..strokeWidth = 2
        ..color = const Color(0x33FFFFFF);
      canvas.drawCircle(Offset.zero, r, _line);
      canvas.restore();
      return;
    }
    // Rise at the start; at the end it arches and dives, tail up.
    final up = math.min(1.0, phase / 1.5);
    final dive = ((phase - (surfaceTime - 2.6)) / 2.6).clamp(0.0, 1.0);
    final back = up * (1 - dive);
    // Body under the water.
    _p.color = const Color(0x66021A26);
    canvas.drawPath(_body(L, B, 1.05, 1.02), _p);
    // Wake and foam where the back breaks the surface.
    _line
      ..strokeWidth = 2.4
      ..color = Color.fromRGBO(255, 255, 255, 0.55 * back);
    for (final side in [-1.0, 1.0]) {
      canvas.drawLine(
        Offset(-L * 0.2, side * B * 0.4),
        Offset(-L * 0.75, side * B * 1.1),
        _line,
      );
    }
    _line.color = Color.fromRGBO(255, 255, 255, 0.5 * back);
    canvas.drawPath(_body(L, B, 1.1 * back + 0.1, 0.95 * back + 0.1), _line);
    // The back: slices rising off the water, darker below, a lit ridge.
    final h = B * 0.42 * back;
    if (h > 0.5) {
      final n = math.max(3, (h / 1.8).ceil());
      for (var i = 0; i <= n; i++) {
        final u = i / n;
        final w = math.sqrt(1 - u * u) * back;
        final col = Color.lerp(
          const Color(0xFF13303F),
          const Color(0xFF5E8098),
          u,
        )!;
        _p.shader = Gradient.linear(
          Offset(0, -B * 0.5),
          Offset(0, B * 0.5),
          [
            Color.lerp(col, const Color(0xFFDDEEFF), 0.18)!,
            col,
            Color.lerp(col, const Color(0xFF000000), 0.3)!,
          ],
          [0, 0.5, 1],
        );
        canvas.save();
        canvas.transform(Camera3D.lift(h * u));
        canvas.drawPath(_body(L * 0.92, B, w, 0.55 + 0.45 * w), _p);
        canvas.restore();
      }
      _p.shader = null;
      // Barnacle spots and the blowhole on top.
      canvas.save();
      canvas.transform(Camera3D.lift(h));
      _p.color = const Color(0x99B9C9D2);
      for (final (bx, by, br) in [
        (0.18, -0.05, 2.4),
        (0.1, 0.08, 1.8),
        (-0.05, -0.02, 2.0),
      ]) {
        canvas.drawCircle(Offset(L * bx, B * by), br, _p);
      }
      _p.color = const Color(0xFF0B1A22);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(L * 0.28, 0), width: 5, height: 3),
        _p,
      );
      canvas.restore();
    }
    canvas.restore();

    // Tail: flukes swaying at the surface, raised high as it dives.
    final tx = x - math.cos(heading) * L * 0.5;
    final ty = y - math.sin(heading) * L * 0.5;
    final raise = math.sin(dive * math.pi);
    _upright(canvas, tx, ty, () {
      final sway = math.sin(_t * 2) * 0.2;
      final hgt = 6 + 48 * raise;
      final span = L * 0.22;
      canvas.rotate(sway * (1 - raise));
      // Tail stock.
      _p.color = const Color(0xFF1C3C4E);
      canvas.drawPath(
        Path()
          ..moveTo(-5, 0)
          ..lineTo(-2.5, -hgt)
          ..lineTo(2.5, -hgt)
          ..lineTo(5, 0)
          ..close(),
        _p,
      );
      // Flukes.
      final f = Path()
        ..moveTo(0, -hgt)
        ..quadraticBezierTo(
          -span * 0.6,
          -hgt - 4,
          -span,
          -hgt - 12 * (0.4 + raise),
        )
        ..quadraticBezierTo(-span * 0.5, -hgt + 3, 0, -hgt + 4)
        ..quadraticBezierTo(
          span * 0.5,
          -hgt + 3,
          span,
          -hgt - 12 * (0.4 + raise),
        )
        ..quadraticBezierTo(span * 0.6, -hgt - 4, 0, -hgt)
        ..close();
      _p.color = const Color(0xFF26495E);
      canvas.drawPath(f, _p);
      _p.color = const Color(0x55C9DDE8);
      canvas.drawPath(
        Path()
          ..moveTo(-span * 0.9, -hgt - 10 * (0.4 + raise))
          ..quadraticBezierTo(-span * 0.5, -hgt - 1, 0, -hgt + 1)
          ..quadraticBezierTo(
            -span * 0.5,
            -hgt + 3,
            -span * 0.9,
            -hgt - 8 * (0.4 + raise),
          )
          ..close(),
        _p,
      );
      // Water streaming off a raised tail.
      if (raise > 0.2) {
        for (var i = 0; i < 6; i++) {
          final fx = (i / 5 - 0.5) * span * 1.6;
          final drop = ((_t * 2 + i * 0.37) % 1.0);
          _p.color = Color.fromRGBO(230, 248, 255, 0.7 * (1 - drop) * raise);
          canvas.drawCircle(Offset(fx, -hgt + drop * hgt), 1.6, _p);
        }
      }
      // Splash ring at the waterline.
      _p.color = Color.fromRGBO(255, 255, 255, 0.5);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 22 + 10 * raise, height: 5),
        _p,
      );
    });

    // Spout from the blowhole, every few seconds.
    final spout = (phase % 3.2) / 3.2;
    if (back > 0.8 && spout < 0.6) {
      final bx = x + math.cos(heading) * L * 0.28;
      final by = y + math.sin(heading) * L * 0.28;
      _upright(canvas, bx, by, () {
        canvas.translate(0, -h * Camera3D.c);
        final hgt = 55 * math.sin(spout / 0.6 * math.pi);
        for (var i = 0; i < 14; i++) {
          final f = i / 13;
          final spread = (i.isEven ? 1 : -1) * f * 14;
          _p.color = Color.fromRGBO(235, 250, 255, 0.75 * (1 - f * 0.6));
          canvas.drawCircle(
            Offset(spread, -hgt * (1 - f * 0.35)),
            3 + f * 4,
            _p,
          );
        }
      });
    }
  }
}

// --------------------------------------------- sharks, dolphins and turtles

class _Shark {
  _Shark(this.ax, this.ay, this.angle, this.orbit, this.speed);
  double ax, ay, angle, orbit, speed;
  double tx = 0, ty = 0, retarget = 0;
  double get x => ax + math.cos(angle) * orbit;
  double get y => ay + math.sin(angle) * orbit;
}

class _Dolphin {
  _Dolphin(this.x, this.y, this.heading, this.offset);
  double x, y, heading, offset;
}

class _Turtle {
  _Turtle(this.x, this.y, this.heading);
  double x, y, heading;
}

/// Ambient sea creatures. Sharks circle and gather around floating wreck
/// treasure; dolphins leap in pods near the player; turtles paddle slowly.
class SeaCreatures extends Component with HasGameReference<ShipWreckGame> {
  SeaCreatures() : super(priority: 3);

  final math.Random _rnd = math.Random();
  final List<_Shark> _sharks = [];
  final List<_Turtle> _turtles = [];
  List<_Dolphin> _pod = [];
  double _podTime = 0, _podCooldown = 4, _t = 0;
  double _podX = 0, _podY = 0, _podHeading = 0;

  @override
  Future<void> onLoad() async {
    final m = game.map;
    for (var i = 0; i < 6; i++) {
      final p = m.randomOpenPoint(
        _rnd,
        m.size / 2,
        m.size / 2,
        500,
        m.size * 0.45,
      );
      if (p == null) continue;
      _sharks.add(
        _Shark(
          p.$1,
          p.$2,
          _rnd.nextDouble() * 6,
          40 + _rnd.nextDouble() * 50,
          0.5 + _rnd.nextDouble() * 0.4,
        ),
      );
    }
    for (var i = 0; i < 5; i++) {
      final o = m.obstacles[_rnd.nextInt(m.obstacles.length)];
      final p = m.randomOpenPoint(
        _rnd,
        o.x,
        o.y,
        o.radius + 60,
        o.radius + 260,
      );
      if (p != null) _turtles.add(_Turtle(p.$1, p.$2, _rnd.nextDouble() * 6));
    }
  }

  @override
  void update(double dt) {
    _t += dt;
    for (final s in _sharks) {
      s.angle += s.speed * dt;
      s.retarget -= dt;
      if (s.retarget <= 0) {
        s.retarget = 4;
        // Drawn to the nearest floating wreck within smelling range.
        PickupComponent? best;
        var bd = 900.0 * 900;
        for (final p in game.pickups) {
          if (p.kind != PickupKind.wreck || p.collected) continue;
          final dx = p.position.x - s.ax, dy = p.position.y - s.ay;
          final d = dx * dx + dy * dy;
          if (d < bd) {
            bd = d;
            best = p;
          }
        }
        if (best != null) {
          s
            ..tx = best.position.x
            ..ty = best.position.y;
        } else {
          s
            ..tx = s.ax + (_rnd.nextDouble() - 0.5) * 400
            ..ty = s.ay + (_rnd.nextDouble() - 0.5) * 400;
        }
      }
      if (s.tx != 0 || s.ty != 0) {
        s.ax += (s.tx - s.ax) * math.min(1, dt * 0.15);
        s.ay += (s.ty - s.ay) * math.min(1, dt * 0.15);
      }
    }
    for (final t in _turtles) {
      t.heading += math.sin(_t * 0.3 + t.x) * dt * 0.3;
      t.x += math.cos(t.heading) * 9 * dt;
      t.y += math.sin(t.heading) * 9 * dt;
      if (game.map.obstacleAt(t.x, t.y, 20) != null) t.heading += math.pi;
    }
    // Dolphin pods appear near the player now and then.
    if (_pod.isEmpty) {
      _podCooldown -= dt;
      if (_podCooldown <= 0) _spawnPod();
    } else {
      _podTime += dt;
      for (final d in _pod) {
        d.x += math.cos(d.heading) * 85 * dt;
        d.y += math.sin(d.heading) * 85 * dt;
      }
      if (_podTime > 9) {
        _pod = [];
        _podCooldown = 10 + _rnd.nextDouble() * 10;
      }
    }
  }

  void _spawnPod() {
    final p = game.player.motion;
    final a = _rnd.nextDouble() * math.pi * 2;
    _podX = p.x + math.cos(a) * 320;
    _podY = p.y + math.sin(a) * 320;
    if (game.map.isBlocked(_podX, _podY, 40)) {
      _podCooldown = 3;
      return;
    }
    _podHeading = a + math.pi / 2;
    _podTime = 0;
    _pod = [
      for (var i = 0; i < 3; i++)
        _Dolphin(
          _podX - math.cos(_podHeading) * i * 30 + (i - 1) * 14,
          _podY - math.sin(_podHeading) * i * 30,
          _podHeading,
          i * 0.45,
        ),
    ];
  }

  final Paint _p = Paint();
  final Paint _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  @override
  void render(Canvas canvas) {
    final view = game.seaView.inflate(60);
    for (final t in _turtles) {
      if (!view.contains(Offset(t.x, t.y))) continue;
      canvas.save();
      canvas.translate(t.x, t.y);
      canvas.rotate(t.heading);
      final paddle = math.sin(_t * 3) * 0.5;
      _p.color = const Color(0xCC4E7D3A);
      for (final (fx, fy, r) in [
        (5.0, -7.0, -0.6 + paddle),
        (5.0, 7.0, 0.6 - paddle),
        (-6.0, -6.0, -2.4),
        (-6.0, 6.0, 2.4),
      ]) {
        canvas.save();
        canvas.translate(fx, fy);
        canvas.rotate(r);
        canvas.drawOval(const Rect.fromLTWH(0, -2, 8, 4), _p);
        canvas.restore();
      }
      canvas.drawCircle(const Offset(10, 0), 3, _p);
      _p.color = const Color(0xCC6B5A2E);
      canvas.drawOval(const Rect.fromLTWH(-8, -6, 16, 12), _p);
      _p.color = const Color(0x664E3B1A);
      canvas.drawOval(const Rect.fromLTWH(-5, -4, 10, 8), _p);
      canvas.restore();
    }
    for (final s in _sharks) {
      final x = s.x, y = s.y;
      if (!view.contains(Offset(x, y))) continue;
      final dir = s.angle + math.pi / 2;
      final cx = math.cos(dir), cy = math.sin(dir);
      // V-shaped wake trailing the fin.
      _line
        ..strokeWidth = 1.6
        ..color = const Color(0x77FFFFFF);
      for (final side in [-1.0, 1.0]) {
        canvas.drawLine(
          Offset(x, y),
          Offset(x - cx * 26 - cy * side * 9, y - cy * 26 + cx * side * 9),
          _line,
        );
      }
      // Shadow of the body below the surface.
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(dir);
      _p.color = const Color(0x33021018);
      canvas.drawOval(const Rect.fromLTWH(-22, -5, 36, 10), _p);
      canvas.restore();
      _upright(canvas, x, y, () {
        _p.color = const Color(0xFF4A5A66);
        final lean = cx * 4;
        canvas.drawPath(
          Path()
            ..moveTo(-7, 0)
            ..quadraticBezierTo(-2 + lean, -9, 2 + lean, -15)
            ..quadraticBezierTo(4, -6, 7, 0)
            ..close(),
          _p,
        );
        _p.color = const Color(0xFF2E3A44);
        canvas.drawPath(
          Path()
            ..moveTo(2, 0)
            ..quadraticBezierTo(4, -6, 2 + lean, -15)
            ..lineTo(7, 0)
            ..close(),
          _p,
        );
      });
    }
    for (final d in _pod) {
      if (!view.contains(Offset(d.x, d.y))) continue;
      // Each dolphin leaps in a 1.6 s cycle.
      final cyc = ((_podTime + d.offset) % 1.6) / 1.6;
      final airborne = cyc < 0.55;
      if (!airborne) {
        _line
          ..strokeWidth = 1.4
          ..color = const Color(0x55FFFFFF);
        canvas.drawCircle(Offset(d.x, d.y), 6 + cyc * 10, _line);
        continue;
      }
      final f = cyc / 0.55;
      final h = math.sin(f * math.pi) * 28;
      final tilt = math.cos(f * math.pi) * 0.9;
      // Shadow on the water.
      _p.color = const Color(0x33021018);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(d.x, d.y), width: 22, height: 8),
        _p,
      );
      _upright(canvas, d.x, d.y, () {
        canvas.translate(0, -h);
        canvas.rotate(math.cos(d.heading) >= 0 ? -tilt : tilt);
        final dirX = math.cos(d.heading) >= 0 ? 1.0 : -1.0;
        canvas.scale(dirX, 1);
        _p.color = const Color(0xFF6E8FA6);
        canvas.drawOval(const Rect.fromLTWH(-13, -4, 26, 8), _p);
        _p.color = const Color(0xFFCFE0EA);
        canvas.drawOval(const Rect.fromLTWH(-9, 0, 18, 3.5), _p);
        _p.color = const Color(0xFF55728A);
        canvas.drawPath(
          Path()
            ..moveTo(-1, -3.5)
            ..lineTo(-5, -9)
            ..lineTo(3, -3.5)
            ..close(),
          _p,
        );
        canvas.drawPath(
          Path()
            ..moveTo(-12, 0)
            ..lineTo(-18, -5)
            ..lineTo(-17, 4)
            ..close(),
          _p,
        );
        canvas.drawCircle(const Offset(15, 0.5), 2, _p);
      });
    }
  }
}

// ----------------------------------------------------------------- scenery

/// Kelp beds swaying under the surface, the masts of old wrecks sticking
/// out of the water, and barrels and crates drifting on the swell.
class SeaScenery extends Component with HasGameReference<ShipWreckGame> {
  SeaScenery() : super(priority: 2);

  final List<(double, double, int)> _kelp = [];
  final List<(double, double, double)> _masts = [];
  final List<(double, double, int)> _flotsam = [];
  double _t = 0;

  @override
  Future<void> onLoad() async {
    final m = game.map;
    final rnd = math.Random(game.region.seed * 13);
    // Kelp beds and old wrecks spread in proportion to the sea's area.
    for (var i = 0; i < (m.size * m.size / 5e6).round(); i++) {
      final p = m.randomOpenPoint(
        rnd,
        m.size / 2,
        m.size / 2,
        300,
        m.size * 0.48,
      );
      if (p != null) _kelp.add((p.$1, p.$2, rnd.nextInt(1 << 16)));
    }
    for (var i = 0; i < (m.size * m.size / 2e7).round(); i++) {
      final p = m.randomOpenPoint(
        rnd,
        m.size / 2,
        m.size / 2,
        600,
        m.size * 0.46,
      );
      if (p != null) _masts.add((p.$1, p.$2, (rnd.nextDouble() - 0.5) * 0.8));
    }
    // About one bit of flotsam for every 1500 x 1500 of sea.
    final count = (m.size * m.size / 2.2e6).round();
    for (var i = 0; i < count; i++) {
      final p = m.randomOpenPoint(
        rnd,
        m.size / 2,
        m.size / 2,
        250,
        m.size * 0.47,
        pad: 40,
      );
      if (p != null) _flotsam.add((p.$1, p.$2, rnd.nextInt(1 << 16)));
    }
  }

  @override
  void update(double dt) => _t += dt;

  final Paint _p = Paint();
  final Paint _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  @override
  void render(Canvas canvas) {
    final view = game.seaView.inflate(120);
    for (final (x0, y0, seed) in _flotsam) {
      // Each piece drifts round a slow little circle.
      final ph = (seed % 628) / 100;
      final x = x0 + math.cos(_t * 0.05 + ph) * 40;
      final y = y0 + math.sin(_t * 0.05 + ph) * 40;
      if (!view.contains(Offset(x, y))) continue;
      _flotsamPiece(canvas, x, y, seed);
    }
    for (final (x, y, seed) in _kelp) {
      if (!view.contains(Offset(x, y))) continue;
      final r = math.Random(seed);
      for (var i = 0; i < 9; i++) {
        final ox = x + (r.nextDouble() - 0.5) * 90;
        final oy = y + (r.nextDouble() - 0.5) * 60;
        final len = 20 + r.nextDouble() * 30;
        final ph = r.nextDouble() * 6;
        final path = Path()..moveTo(ox, oy);
        for (var s = 1; s <= 5; s++) {
          path.lineTo(ox + len * s / 5, oy + math.sin(_t * 1.4 + ph + s) * 4);
        }
        _line
          ..strokeWidth = 3
          ..color = const Color(0x664F7A2E);
        canvas.drawPath(path, _line);
      }
    }
    for (final (x, y, lean) in _masts) {
      if (!view.contains(Offset(x, y))) continue;
      // Dark hull just under the water.
      _p.color = const Color(0x55100A06);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: 120, height: 44),
        _p,
      );
      _line
        ..strokeWidth = 2
        ..color = const Color(0x55FFFFFF);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: 30, height: 12),
        _line,
      );
      _upright(canvas, x, y, () {
        canvas.rotate(lean);
        _line
          ..strokeWidth = 5
          ..color = const Color(0xFF3B2617);
        canvas.drawLine(Offset.zero, const Offset(0, -70), _line);
        _line.strokeWidth = 3.5;
        canvas.drawLine(const Offset(-18, -52), const Offset(20, -56), _line);
        // Torn sail rag.
        final flap = math.sin(_t * 3) * 4;
        _p.color = const Color(0xCCB7AE96);
        canvas.drawPath(
          Path()
            ..moveTo(-16, -51)
            ..lineTo(18, -55)
            ..lineTo(12 + flap, -34)
            ..lineTo(4, -40)
            ..lineTo(-4 + flap, -28)
            ..lineTo(-14, -38)
            ..close(),
          _p,
        );
      });
    }
  }

  /// A barrel (or a crate) bobbing half out of the water.
  void _flotsamPiece(Canvas canvas, double x, double y, int seed) {
    final crate = seed % 3 == 0;
    final ph = (seed % 997) / 100;
    final bob = math.sin(_t * 2.1 + ph) * 1.6;
    final roll = math.sin(_t * 1.3 + ph) * 0.18;
    // Ring of foam and a dark reflection where it sits.
    _p.color = const Color(0x332A1A0E);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(x, y + 3), width: 26, height: 12),
      _p,
    );
    _line
      ..strokeWidth = 1.6
      ..color = Color.fromRGBO(
        255,
        255,
        255,
        0.45 + 0.2 * math.sin(_t * 3 + ph),
      );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(x, y), width: 28, height: 11),
      _line,
    );
    _upright(canvas, x, y, () {
      canvas.translate(0, bob);
      canvas.rotate(roll);
      if (crate) {
        const r = Rect.fromLTWH(-9, -14, 18, 16);
        _p.color = const Color(0xFF8A6034);
        canvas.drawRect(r, _p);
        _p.color = const Color(0xFFA9783F);
        canvas.drawRect(const Rect.fromLTWH(-9, -14, 18, 4), _p);
        _line
          ..strokeWidth = 1.4
          ..color = const Color(0xFF4A3018);
        canvas.drawRect(r, _line);
        canvas.drawLine(const Offset(-9, -14), const Offset(9, 2), _line);
      } else {
        final body = RRect.fromRectAndRadius(
          const Rect.fromLTWH(-8, -17, 16, 19),
          const Radius.circular(6),
        );
        _p.color = const Color(0xFF8B5A2B);
        canvas.drawRRect(body, _p);
        // Lit staves on the sunny side.
        _p.color = const Color(0x33FFE6B0);
        canvas.drawRect(const Rect.fromLTWH(-6, -16, 4, 17), _p);
        _line
          ..strokeWidth = 1.8
          ..color = const Color(0xFF3A3530);
        canvas.drawLine(const Offset(-8, -12), const Offset(8, -12), _line);
        canvas.drawLine(const Offset(-8, -3), const Offset(8, -3), _line);
      }
    });
    // Water lapping over the bottom edge.
    _p.color = const Color(0x8C1C6E8C);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(x, y + 1), width: 22, height: 7),
      _p,
    );
  }
}

// ----------------------------------------------------------------- volcano

/// The smoking volcano of the Volcano Isles: a rugged mountain with a
/// glowing crater, forest on its lower slopes and around its foot, and
/// rivers of lava that run down through the trees and into the sea, where
/// the water glows and steams. Sailing near it finds it.
class VolcanoLandmark extends Component with HasGameReference<ShipWreckGame> {
  VolcanoLandmark(this.x, this.y) : super(priority: 4);

  final double x, y;
  double _t = 0;
  bool found = false;

  /// How close the player must come to find it.
  static const double findRange = 430;

  /// The mountain and its forest, drawn once.
  late final Picture _body;

  /// Lava rivers from the crater to the shore, and where each meets the sea.
  late final List<Path> _flows;
  late final List<PathMetric> _metrics;
  late final List<Offset> _mouths;

  @override
  Future<void> onLoad() async {
    _flows = [
      // Left, centre and right rivers: crater rim -> down the face ->
      // across the foothills -> into the water at the shore.
      Path()
        ..moveTo(-20, -246)
        ..cubicTo(-52, -190, -82, -122, -88, -40)
        ..cubicTo(-94, 10, -96, 50, -80, 72),
      Path()
        ..moveTo(2, -248)
        ..cubicTo(-6, -170, 12, -96, 8, -20)
        ..cubicTo(4, 22, 16, 62, 10, 86),
      Path()
        ..moveTo(24, -250)
        ..cubicTo(58, -172, 96, -110, 100, -30)
        ..cubicTo(104, 20, 90, 60, 62, 78),
    ];
    _metrics = [for (final f in _flows) f.computeMetrics().first];
    _mouths = [
      const Offset(-80, 72),
      const Offset(10, 86),
      const Offset(62, 78),
    ];
    final rec = PictureRecorder();
    _paintBody(Canvas(rec));
    _body = rec.endRecording();
  }

  @override
  void update(double dt) {
    _t += dt;
    if (found || !game.isReady || !game.player.alive) return;
    final dx = game.player.motion.x - x, dy = game.player.motion.y - y;
    if (dx * dx + dy * dy < findRange * findRange) {
      found = true;
      game.onLandmarkFound(LandmarkKind.volcano, x, y);
    }
  }

  // -------------------------------------------------------- the mountain

  /// Half the width of the island at height [h] above the water line, where
  /// the foothills and the forest can stand.
  static double _halfWidth(double h) => h >= 0
      ? 168 - h * 0.25
      : 150 * math.sqrt(math.max(0.0, 1 - h * h / 7600));

  void _paintBody(Canvas c) {
    final rnd = math.Random(777);
    double jit(double a) => (rnd.nextDouble() - 0.5) * a;

    // The silhouette: a jagged left flank, a broken crater rim and a right
    // flank with a ledge in it.
    final pts = <Offset>[];
    for (var i = 0; i <= 11; i++) {
      final t = i / 11;
      final edge = i == 0 || i == 11;
      pts.add(
        Offset(
          -176 + 128 * t + (edge ? 0 : jit(12)),
          22 - 266 * math.pow(t, 0.82) + (edge ? 0 : jit(10)),
        ),
      );
    }
    pts.addAll(const [
      Offset(-40, -268),
      Offset(-28, -256),
      Offset(-12, -250),
      Offset(8, -253),
      Offset(24, -264),
      Offset(42, -258),
      Offset(54, -246),
    ]);
    for (var i = 1; i <= 11; i++) {
      final t = i / 11;
      final edge = i == 11;
      // A ledge about two-thirds of the way down breaks the slope.
      final ledge = (t > 0.45 && t < 0.62)
          ? -16 * math.sin((t - 0.45) * 18)
          : 0;
      pts.add(
        Offset(
          54 + 124 * t + (edge ? 0 : jit(12)) + ledge,
          -246 + 268 * math.pow(t, 1.12) + (edge ? 0 : jit(10)),
        ),
      );
    }
    final body = Path()..addPolygon(pts, true);
    final p = Paint();

    // Shadow of the mountain on the water at its foot.
    p.color = const Color(0x33000000);
    c.drawOval(const Rect.fromLTWH(-200, 2, 400, 54), p);

    c.save();
    c.clipPath(body);
    p
      ..color =
          const Color(0xFFFFFFFF) // a shader is dimmed by the colour
      ..shader = Gradient.linear(
        const Offset(0, -270),
        const Offset(0, 24),
        const [Color(0xFF6B5A52), Color(0xFF3A2E2C), Color(0xFF1F1816)],
        const [0, 0.55, 1],
      );
    c.drawRect(const Rect.fromLTRB(-200, -280, 200, 30), p);
    p.shader = null;
    // The sunlit left face and the shaded right face.
    p.color = const Color(0x55E2C3A0);
    c.drawPath(
      Path()
        ..moveTo(-12, -252)
        ..lineTo(-180, 24)
        ..lineTo(-24, 24)
        ..close(),
      p,
    );
    p.color = const Color(0x66000000);
    c.drawPath(
      Path()
        ..moveTo(10, -252)
        ..lineTo(180, 24)
        ..lineTo(34, 24)
        ..close(),
      p,
    );
    // Gullies and ridges running down the slopes.
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var k = 0; k < 11; k++) {
      final x0 = -44 + k * 8.4 + jit(5);
      final x1 = x0 * (3.4 + rnd.nextDouble() * 1.2);
      final bend = jit(26);
      final path = Path()
        ..moveTo(x0, -250 + jit(6))
        ..quadraticBezierTo(
          (x0 + x1) / 2 + bend,
          -120 + jit(30),
          x1,
          10 + jit(10),
        );
      final lit = k.isEven;
      line
        ..strokeWidth = 1.5 + rnd.nextDouble() * 3
        ..color = lit ? const Color(0x1EFFFFFF) : const Color(0x3A000000);
      c.drawPath(path, line);
    }
    // Rock bands across the face.
    for (var k = 0; k < 7; k++) {
      final y = -220 + k * 34 + jit(10);
      final half = 30 + (y + 250) * 0.5;
      line
        ..strokeWidth = 1.5
        ..color = const Color(0x14000000);
      c.drawPath(
        Path()
          ..moveTo(-half, y)
          ..quadraticBezierTo(0, y + jit(16), half, y + jit(8)),
        line,
      );
    }
    // The forest creeps up the lower slopes: a ragged tree line.
    final tree = <Offset>[];
    for (var i = 0; i <= 28; i++) {
      final x = -190 + i * 13.6;
      tree.add(Offset(x, -92 + jit(30) - (x.abs() < 40 ? 22 : 0)));
    }
    final forest = Path()
      ..moveTo(-200, 30)
      ..lineTo(tree.first.dx, tree.first.dy)
      ..addPolygon(tree, false)
      ..lineTo(200, 30)
      ..close();
    p
      ..color = const Color(0xFFFFFFFF)
      ..shader = Gradient.linear(
        const Offset(0, -112),
        const Offset(0, 24),
        const [Color(0xFF3C7A3E), Color(0xFF28602F), Color(0xFF173F20)],
        const [0, 0.5, 1],
      );
    c.drawPath(forest, p);
    p.shader = null;
    c.restore();

    // Pines stand along the ragged tree line, softening it.
    for (final t in tree) {
      if (t.dx.abs() > _halfWidth(t.dy) - 6) continue;
      _pine(c, t.dx, t.dy + 6, 11 + rnd.nextDouble() * 6, rnd);
    }

    // The forest around the foot, on the island's lower ground, in rows
    // from the back to the front. Lava courses keep clear of the trunks.
    final lane = <Offset>[
      for (final m in _metrics)
        for (var d = 0.0; d < m.length; d += 6)
          m.getTangentForOffset(d)!.position,
    ];
    bool nearLava(double px, double py) {
      for (final q in lane) {
        final dx = q.dx - px, dy = q.dy - py;
        if (dx * dx + dy * dy < 20 * 20) return true;
      }
      return false;
    }

    for (var row = 0; row < 8; row++) {
      final yy = -58.0 + row * 17;
      final half = _halfWidth(yy) - 14;
      if (half <= 20) continue;
      final n = 7 + (row * 1.5).round();
      for (var i = 0; i < n; i++) {
        final tx = -half + (i + rnd.nextDouble()) / n * half * 2;
        final ty = yy + jit(8);
        if (ty > 80 || nearLava(tx, ty)) continue;
        final size = 15 + row * 1.6 + rnd.nextDouble() * 7;
        // Palms right at the water's edge, pines inland.
        if (ty > 52 && rnd.nextBool()) {
          _palm(c, tx, ty, size, rnd);
        } else {
          _pine(c, tx, ty, size, rnd);
        }
      }
    }
  }

  void _pine(Canvas c, double x, double y, double h, math.Random rnd) {
    final p = Paint();
    final shade = rnd.nextInt(3);
    final greens = [
      const Color(0xFF1E5A2A),
      const Color(0xFF2A7338),
      const Color(0xFF357F40),
    ];
    p.color = const Color(0xFF4A3220);
    c.drawRect(
      Rect.fromLTWH(x - h * 0.06, y - h * 0.22, h * 0.12, h * 0.26),
      p,
    );
    for (var k = 0; k < 3; k++) {
      final w = h * (0.52 - k * 0.1);
      final top = y - h * (0.35 + k * 0.28) - h * 0.28;
      final base = y - h * (0.18 + k * 0.28);
      p.color = Color.lerp(greens[shade], const Color(0xFF000000), 0.08 * k)!;
      c.drawPath(
        Path()
          ..moveTo(x, top)
          ..lineTo(x + w, base)
          ..lineTo(x - w, base)
          ..close(),
        p,
      );
    }
    // Sun on the left of the crown.
    p.color = const Color(0x22FFFFFF);
    c.drawPath(
      Path()
        ..moveTo(x, y - h * 1.0)
        ..lineTo(x - h * 0.25, y - h * 0.3)
        ..lineTo(x, y - h * 0.32)
        ..close(),
      p,
    );
  }

  void _palm(Canvas c, double x, double y, double h, math.Random rnd) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.4
      ..color = const Color(0xFF6B4A2B);
    final lean = (rnd.nextDouble() - 0.5) * h * 0.4;
    c.drawPath(
      Path()
        ..moveTo(x, y)
        ..quadraticBezierTo(
          x + lean * 0.3,
          y - h * 0.5,
          x + lean,
          y - h * 0.95,
        ),
      p,
    );
    final top = Offset(x + lean, y - h * 0.95);
    p
      ..strokeWidth = 2.6
      ..color = const Color(0xFF3E9A48);
    for (var k = 0; k < 6; k++) {
      final a = -math.pi + k * math.pi / 5;
      c.drawPath(
        Path()
          ..moveTo(top.dx, top.dy)
          ..quadraticBezierTo(
            top.dx + math.cos(a) * h * 0.28,
            top.dy + math.sin(a) * h * 0.28 - h * 0.12,
            top.dx + math.cos(a) * h * 0.52,
            top.dy + math.sin(a) * h * 0.4 + h * 0.1,
          ),
        p,
      );
    }
  }

  // ------------------------------------------------------------- the fire

  final Paint _p = Paint();
  final Paint _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  @override
  void render(Canvas canvas) {
    if (!game.seaView.inflate(600).contains(Offset(x, y))) return;
    final glow = 0.5 + 0.5 * math.sin(_t * 2.4);
    final night = SceneLight.night;
    _upright(canvas, x, y, () {
      canvas.drawPicture(_body);

      // Lava glow on the sea where each river meets it.
      for (var i = 0; i < _mouths.length; i++) {
        final m = _mouths[i];
        final pulse = 0.5 + 0.5 * math.sin(_t * 2.1 + i * 1.7);
        _p.shader = Gradient.radial(m + const Offset(0, 8), 46 + 8 * pulse, [
          Color.fromRGBO(255, 150, 50, 0.55 + 0.2 * pulse),
          const Color(0x00FF7A1F),
        ]);
        canvas.drawOval(
          Rect.fromCenter(
            center: m + const Offset(0, 8),
            width: 110,
            height: 40,
          ),
          _p,
        );
        _p.shader = null;
      }

      // The rivers: a wide red glow, an orange flow and a bright core, with
      // bright blobs of fresh lava running down them.
      for (var i = 0; i < _flows.length; i++) {
        final pulse = 0.5 + 0.5 * math.sin(_t * 2.6 + i * 2.0);
        _line
          ..strokeWidth = 12
          ..color = Color.fromRGBO(
            255,
            70,
            20,
            0.12 + 0.1 * pulse + 0.1 * night,
          );
        canvas.drawPath(_flows[i], _line);
        _line
          ..strokeWidth = 6 + i % 2
          ..color = Color.fromRGBO(255, 100 + (40 * pulse).round(), 24, 0.9);
        canvas.drawPath(_flows[i], _line);
        _line
          ..strokeWidth = 2
          ..color = const Color(0xFFFFD98A);
        canvas.drawPath(_flows[i], _line);
        // A wider tongue of lava where it meets the water.
        _p.color = const Color(0xCCFF6E1E);
        canvas.drawOval(
          Rect.fromCenter(center: _mouths[i], width: 22, height: 8),
          _p,
        );
        final m = _metrics[i];
        for (var k = 0; k < 5; k++) {
          final f = (_t * 0.11 + k / 5 + i * 0.13) % 1.0;
          final pos = m.getTangentForOffset(m.length * f)?.position;
          if (pos == null) continue;
          _p.color = Color.fromRGBO(255, 244, 190, 0.85 * (1 - f * 0.4));
          canvas.drawCircle(pos, 3.4 - f * 1.2, _p);
        }
      }

      // The crater: a lake of lava with a hot haze above it.
      _p.shader = Gradient.radial(const Offset(0, -255), 90, [
        Color.fromRGBO(255, 140, 40, 0.42 + 0.2 * glow + 0.2 * night),
        const Color(0x00FF7A1F),
      ]);
      canvas.drawCircle(const Offset(0, -255), 90, _p);
      _p.shader = null;
      _p.color = Color.fromRGBO(255, 150 + (50 * glow).round(), 40, 0.95);
      canvas.drawOval(const Rect.fromLTWH(-30, -262, 60, 16), _p);
      _p.color = const Color(0xFFFFE9A0);
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(-6, -255), width: 22, height: 6),
        _p,
      );

      // Steam boiling off where the lava hits the sea.
      for (var i = 0; i < _mouths.length; i++) {
        final m = _mouths[i];
        for (var k = 0; k < 6; k++) {
          final f = (_t * 0.35 + k / 6 + i * 0.31) % 1.0;
          final px = m.dx + math.sin(k * 2.1 + i + f * 4) * 12;
          final py = m.dy - f * 56;
          _p.color = Color.fromRGBO(238, 244, 248, 0.5 * (1 - f));
          canvas.drawCircle(Offset(px, py), 6 + f * 14, _p);
        }
      }

      // A column of ash-grey smoke leaning with the wind, and embers.
      for (var i = 0; i < 8; i++) {
        final f = ((_t * 0.1 + i / 8) % 1.0);
        final px = math.sin(i * 2.3 + f * 3) * 30 + f * 80;
        final py = -262 - f * 260;
        _p.color = Color.fromRGBO(66, 58, 58, 0.58 * (1 - f));
        canvas.drawCircle(Offset(px, py), 24 + f * 50, _p);
      }
      for (var i = 0; i < 7; i++) {
        final f = ((_t * 0.5 + i * 0.37) % 1.0);
        _p.color = Color.fromRGBO(255, 170, 60, 0.9 * (1 - f));
        canvas.drawCircle(
          Offset(math.sin(i * 5.1) * 44 * f, -262 - f * 130),
          2.4,
          _p,
        );
      }
    });
  }
}
