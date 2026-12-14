import 'dart:math' as math;
import 'dart:ui';

/// The Ember Dragon, drawn in detail and facing right. A scaled body with
/// a golden belly, a long neck and tail that sway, dorsal spikes, hind and
/// fore legs with claws, two leathery wings with finger bones, veins and
/// scalloped edges that flap, glowing lava cracks, and a horned head whose
/// jaw opens as fire gathers in the mouth.
///
/// The middle of the body is the origin, up is negative y; about 420 units
/// from the tail tip to the snout and 300 across the wings.
class DragonArt {
  DragonArt._();

  static final Paint _p = Paint();
  static final Paint _s = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  // The colours of the beast.
  static const Color _back = Color(0xFF5E0F12);
  static const Color _mid = Color(0xFFA42222);
  static const Color _hi = Color(0xFFD9452F);
  static const Color _belly = Color(0xFFE9A33A);
  static const Color _bellyDark = Color(0xFFB4601F);
  static const Color _horn = Color(0xFFEDE0C0);
  static const Color _hornDark = Color(0xFF8A7650);
  static const Color _membrane = Color(0xFFB0281E);
  static const Color _membraneDark = Color(0xFF4A0A0C);

  /// A point on the cubic through [a], [b], [c], [d] at [t].
  static Offset _bez(Offset a, Offset b, Offset c, Offset d, double t) {
    final u = 1 - t;
    return a * (u * u * u) +
        b * (3 * u * u * t) +
        c * (3 * u * t * t) +
        d * (t * t * t);
  }

  /// The unit direction of the cubic at [t].
  static Offset _tan(Offset a, Offset b, Offset c, Offset d, double t) {
    final u = 1 - t;
    final v =
        (b - a) * (3 * u * u) + (c - b) * (6 * u * t) + (d - c) * (3 * t * t);
    final l = v.distance;
    return l == 0 ? const Offset(1, 0) : v / l;
  }

  static final List<(double, double, double)> _scales = () {
    final r = math.Random(5);
    return [
      for (var i = 0; i < 90; i++)
        (r.nextDouble(), r.nextDouble(), 0.7 + r.nextDouble() * 0.6),
    ];
  }();

  /// Draws the dragon. [t] is time, [glow] 0..1 how far the fire has
  /// gathered, [flash] 0..1 a hit, [hurt] 0..1 how battered.
  static void paint(
    Canvas c, {
    required double t,
    double glow = 0,
    double hurt = 0,
    double flapSpeed = 5.4,
    double seed = 0,
  }) {
    final flap = math.sin(t * flapSpeed + seed);
    final flap2 = math.sin(t * flapSpeed + seed - 0.7);
    final sway = math.sin(t * 1.7 + seed);
    final sway2 = math.sin(t * 2.3 + seed + 1.0);

    // Skeleton of the curves that sway.
    final tail = [
      const Offset(-60, 4),
      Offset(-118, 20 + sway * 7),
      Offset(-158, -12 - sway2 * 12),
      Offset(-214, 14 + sway * 16),
    ];
    final neck = [
      const Offset(50, -14),
      Offset(92, -28 + sway2 * 3),
      Offset(100, -74 + sway * 4),
      Offset(136, -86 + sway2 * 5),
    ];

    _wing(c, flap2, t, far: true, hurt: hurt);
    _leg(c, near: false, t: t);
    _ribbonTail(c, tail, t);
    _body(c, t, glow, hurt);
    _ribbonNeck(c, neck, t);
    _leg(c, near: true, t: t);
    _head(c, neck, t, glow, hurt);
    _wing(c, flap, t, far: false, hurt: hurt);
    _embers(c, t, glow);
  }

  // ------------------------------------------------------------- ribbons
  /// A tapering band along a cubic, as a polygon, with its outline points.
  static (Path, List<Offset>, List<Offset>) _band(
    List<Offset> k,
    double w0,
    double w1, {
    int n = 26,
    double bulge = 0,
  }) {
    final top = <Offset>[], bot = <Offset>[];
    for (var i = 0; i <= n; i++) {
      final t = i / n;
      final p = _bez(k[0], k[1], k[2], k[3], t);
      final d = _tan(k[0], k[1], k[2], k[3], t);
      final nrm = Offset(-d.dy, d.dx);
      final w =
          (w0 + (w1 - w0) * math.pow(t, 0.85)) *
          (1 + bulge * math.sin(t * math.pi));
      top.add(p - nrm * (w / 2));
      bot.add(p + nrm * (w / 2));
    }
    final path = Path()..moveTo(top.first.dx, top.first.dy);
    for (final q in top.skip(1)) {
      path.lineTo(q.dx, q.dy);
    }
    for (final q in bot.reversed) {
      path.lineTo(q.dx, q.dy);
    }
    path.close();
    return (path, top, bot);
  }

  static void _scaleRows(
    Canvas c,
    List<Offset> top,
    List<Offset> bot,
    double size, {
    double alpha = 0.22,
  }) {
    _s
      ..strokeWidth = 0.9
      ..color = Color.fromRGBO(0, 0, 0, alpha);
    for (var i = 1; i < top.length - 1; i += 2) {
      for (var j = 0; j < 3; j++) {
        final f = 0.2 + j * 0.3 + (i.isOdd ? 0.0 : 0.12);
        final p = Offset.lerp(top[i], bot[i], f)!;
        final sz = size * (1 - i / top.length * 0.6);
        c.drawArc(
          Rect.fromCenter(center: p, width: sz, height: sz * 0.8),
          0.2,
          math.pi - 0.4,
          false,
          _s,
        );
      }
    }
  }

  static void _spikes(
    Canvas c,
    List<Offset> top,
    double size, {
    int every = 2,
  }) {
    for (var i = 1; i < top.length - 1; i += every) {
      final a = top[i], b = top[i + 1];
      final d = b - a;
      final l = d.distance;
      if (l == 0) continue;
      final out = Offset(d.dy, -d.dx) / l;
      final s = size * (1 - i / top.length * 0.7);
      final p = Path()
        ..moveTo(a.dx - d.dx * 0.1, a.dy - d.dy * 0.1)
        ..lineTo(
          (a.dx + b.dx) / 2 + out.dx * s - d.dx * 0.5,
          (a.dy + b.dy) / 2 + out.dy * s - d.dy * 0.5,
        )
        ..lineTo(b.dx + d.dx * 0.2, b.dy + d.dy * 0.2)
        ..close();
      c.drawPath(
        p,
        _p
          ..shader = null
          ..color = _back,
      );
      c.drawPath(
        p,
        _s
          ..strokeWidth = 0.8
          ..color = const Color(0x66E9A33A),
      );
    }
  }

  static void _ribbonTail(Canvas c, List<Offset> k, double t) {
    final (path, top, bot) = _band(k, 26, 3, bulge: 0.0);
    final b = path.getBounds();
    c.drawPath(
      path,
      _p
        ..shader = Gradient.linear(
          b.topCenter,
          b.bottomCenter,
          const [_hi, _mid, _back],
          const [0, 0.4, 1],
        ),
    );
    _p.shader = null;
    _scaleRows(c, top, bot, 7);
    // Pale underside plates.
    _s
      ..strokeWidth = 1
      ..color = const Color(0x55E9A33A);
    for (var i = 2; i < top.length - 2; i += 2) {
      c.drawLine(Offset.lerp(top[i], bot[i], 0.62)!, bot[i], _s);
    }
    _spikes(c, top, 11);
    c.drawPath(
      path,
      _s
        ..strokeWidth = 1.4
        ..color = const Color(0x99200404),
    );
    // The spade at the end of the tail.
    final e = k[3];
    final d = _tan(k[0], k[1], k[2], k[3], 1);
    final n = Offset(-d.dy, d.dx);
    final spade = Path()
      ..moveTo(e.dx - d.dx * 4, e.dy - d.dy * 4)
      ..quadraticBezierTo(
        e.dx + n.dx * 17 + d.dx * 6,
        e.dy + n.dy * 17 + d.dy * 6,
        e.dx + d.dx * 26,
        e.dy + d.dy * 26,
      )
      ..quadraticBezierTo(
        e.dx - n.dx * 17 + d.dx * 6,
        e.dy - n.dy * 17 + d.dy * 6,
        e.dx - d.dx * 4,
        e.dy - d.dy * 4,
      )
      ..close();
    c.drawPath(spade, _p..color = _mid);
    c.drawPath(
      spade,
      _s
        ..strokeWidth = 1.2
        ..color = const Color(0xCC200404),
    );
    c.drawLine(
      e,
      e + d * 22,
      _s
        ..strokeWidth = 1
        ..color = const Color(0x66FFB74D),
    );
  }

  static void _ribbonNeck(Canvas c, List<Offset> k, double t) {
    final (path, top, bot) = _band(k, 30, 18, n: 22);
    final b = path.getBounds();
    c.drawPath(
      path,
      _p
        ..shader = Gradient.linear(
          b.topLeft,
          b.bottomRight,
          const [_hi, _mid, _back],
          const [0, 0.45, 1],
        ),
    );
    _p.shader = null;
    _scaleRows(c, top, bot, 8);
    // Throat plates, golden, across the underside.
    for (var i = 1; i < bot.length - 1; i++) {
      final a = Offset.lerp(top[i], bot[i], 0.5)!;
      final plate = Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(bot[i].dx, bot[i].dy)
        ..lineTo(bot[i + 1].dx, bot[i + 1].dy)
        ..lineTo(
          (a.dx + (top[i + 1].dx + bot[i + 1].dx) / 2) / 2,
          (a.dy + (top[i + 1].dy + bot[i + 1].dy) / 2) / 2,
        )
        ..close();
      c.drawPath(
        plate,
        _p..color = Color.lerp(_belly, _bellyDark, i / bot.length)!,
      );
      c.drawPath(
        plate,
        _s
          ..strokeWidth = 0.7
          ..color = const Color(0x55000000),
      );
    }
    _spikes(c, top, 13);
    c.drawPath(
      path,
      _s
        ..strokeWidth = 1.4
        ..color = const Color(0x99200404),
    );
  }

  // ---------------------------------------------------------------- body
  static void _body(Canvas c, double t, double glow, double hurt) {
    final body = Path()
      ..moveTo(-66, 0)
      ..cubicTo(-70, -30, -30, -44, 12, -42)
      ..cubicTo(48, -42, 72, -30, 74, -4)
      ..cubicTo(74, 26, 46, 42, 6, 42)
      ..cubicTo(-34, 42, -64, 28, -66, 0)
      ..close();
    final b = body.getBounds();
    c.drawPath(
      body,
      _p
        ..shader = Gradient.linear(
          b.topCenter,
          b.bottomCenter,
          const [_hi, _mid, _back],
          const [0, 0.4, 1],
        ),
    );
    _p.shader = null;
    c.save();
    c.clipPath(body);
    // The golden belly, in plates.
    final belly = Path()
      ..moveTo(-68, 20)
      ..quadraticBezierTo(0, 20, 76, 6)
      ..lineTo(80, 50)
      ..lineTo(-70, 50)
      ..close();
    c.drawPath(
      belly,
      _p
        ..shader = Gradient.linear(
          const Offset(0, 8),
          const Offset(0, 44),
          const [_belly, _bellyDark],
        ),
    );
    _p.shader = null;
    _s
      ..strokeWidth = 1.1
      ..color = const Color(0x55000000);
    for (var x = -62.0; x < 76; x += 9) {
      c.drawArc(Rect.fromLTWH(x, 14, 14, 22), 0.1, math.pi - 0.3, false, _s);
    }
    // Scales over the back and flank.
    _s.strokeWidth = 0.9;
    for (final (u, v, sz) in _scales) {
      final x = -62 + u * 130;
      final y = -38 + v * 52;
      if (y > 10 + (x + 62) * 0.08) continue;
      _s.color = const Color(0x2E000000);
      c.drawArc(
        Rect.fromCenter(center: Offset(x, y), width: 9 * sz, height: 7 * sz),
        0.2,
        math.pi - 0.4,
        false,
        _s,
      );
      _s.color = const Color(0x22FFD7A0);
      c.drawArc(
        Rect.fromCenter(
          center: Offset(x, y - 1.5),
          width: 9 * sz,
          height: 7 * sz,
        ),
        math.pi + 0.3,
        math.pi - 0.8,
        false,
        _s,
      );
    }
    // Lava cracks pulse between the plates, brighter as it breathes.
    final pulse = 0.55 + 0.45 * math.sin(t * 3.1);
    final g = (0.35 + 0.4 * pulse + glow * 0.5).clamp(0.0, 1.0);
    for (final crack in const [
      [Offset(-40, -22), Offset(-20, -8), Offset(-4, -16), Offset(18, 0)],
      [Offset(24, -30), Offset(38, -14), Offset(30, 0), Offset(48, 12)],
      [Offset(-56, 4), Offset(-38, 12), Offset(-26, 4)],
    ]) {
      final p = Path()..moveTo(crack.first.dx, crack.first.dy);
      for (final q in crack.skip(1)) {
        p.lineTo(q.dx, q.dy);
      }
      c.drawPath(
        p,
        _s
          ..strokeWidth = 4.5
          ..color = Color.fromRGBO(255, 110, 20, 0.25 * g),
      );
      c.drawPath(
        p,
        _s
          ..strokeWidth = 1.7
          ..color = Color.fromRGBO(255, 205, 90, 0.85 * g),
      );
    }
    // Wounds: scorched, glowing gashes.
    if (hurt > 0.3) {
      for (final (x, y) in const [
        (-20.0, 10.0),
        (30.0, -10.0),
        (-44.0, -16.0),
      ]) {
        c.drawLine(
          Offset(x - 7, y - 5),
          Offset(x + 7, y + 5),
          _s
            ..strokeWidth = 2.6
            ..color = const Color(0xCC1A0404),
        );
        c.drawLine(
          Offset(x - 5, y - 3),
          Offset(x + 5, y + 3),
          _s
            ..strokeWidth = 1
            ..color = const Color(0xCCFF8A1F),
        );
      }
    }
    c.restore();
    c.drawPath(
      body,
      _s
        ..strokeWidth = 1.6
        ..color = const Color(0xAA200404),
    );
    _spikes(
      c,
      [
        for (var i = 0; i <= 12; i++)
          _bez(
            const Offset(-62, -22),
            const Offset(-30, -50),
            const Offset(20, -50),
            const Offset(54, -30),
            i / 12,
          ),
      ],
      13,
      every: 1,
    );
  }

  // ---------------------------------------------------------------- legs
  static void _leg(Canvas c, {required bool near, required double t}) {
    final o = near ? Offset.zero : const Offset(-9, -3);
    final dark = near ? 1.0 : 0.6;
    Color tint(Color x) => Color.lerp(const Color(0xFF200404), x, dark)!;
    // Hind leg: thigh, shin, foot.
    final hind = [
      const Offset(-46, 14) + o,
      const Offset(-34, 40) + o,
      const Offset(-58, 54) + o,
      const Offset(-44, 70) + o,
    ];
    final (hp, ht, hb) = _band(hind, 26, 8, n: 12, bulge: 0.15);
    c.drawPath(hp, _p..color = tint(_mid));
    _scaleRows(c, ht, hb, 6);
    c.drawPath(
      hp,
      _s
        ..strokeWidth = 1.2
        ..color = const Color(0x99200404),
    );
    _claws(c, hind[3], 1, tint);
    // Fore leg, tucked.
    final fore = [
      const Offset(36, 18) + o,
      const Offset(50, 36) + o,
      const Offset(38, 50) + o,
      const Offset(54, 58) + o,
    ];
    final (fp, ft, fb) = _band(fore, 17, 6, n: 10, bulge: 0.1);
    c.drawPath(fp, _p..color = tint(_mid));
    _scaleRows(c, ft, fb, 5);
    c.drawPath(
      fp,
      _s
        ..strokeWidth = 1.1
        ..color = const Color(0x99200404),
    );
    _claws(c, fore[3], 1, tint);
  }

  static void _claws(
    Canvas c,
    Offset at,
    double dir,
    Color Function(Color) tint,
  ) {
    for (var i = 0; i < 3; i++) {
      final a = -0.5 + i * 0.5;
      final tip =
          at + Offset(math.cos(a + 0.5) * 17, math.sin(a + 0.5) * 17 + 4);
      final toe = Path()
        ..moveTo(at.dx - 2, at.dy + i * 2.4 - 2)
        ..quadraticBezierTo(at.dx + 9, at.dy + i * 3 - 1, tip.dx, tip.dy)
        ..quadraticBezierTo(
          at.dx + 8,
          at.dy + i * 3 + 5,
          at.dx - 2,
          at.dy + i * 2.4 + 3,
        )
        ..close();
      c.drawPath(toe, _p..color = tint(_horn));
      c.drawPath(
        toe,
        _s
          ..strokeWidth = 0.9
          ..color = const Color(0xAA3A2A10),
      );
    }
  }

  // ---------------------------------------------------------------- wing
  static void _wing(
    Canvas c,
    double flap,
    double t, {
    required bool far,
    required double hurt,
  }) {
    final k = far ? 0.88 : 1.0;
    final shoulder = far ? const Offset(4, -34) : const Offset(18, -30);
    final a1 = -2.05 + 0.5 * flap;
    final elbow = shoulder + Offset(math.cos(a1), math.sin(a1)) * (52 * k);
    final a2 = -1.0 + 0.95 * flap;
    final wrist = elbow + Offset(math.cos(a2), math.sin(a2)) * (62 * k);
    final fingers = <Offset>[];
    const base = [-3.0, -2.52, -2.08, -1.66];
    const lens = [150.0, 168.0, 150.0, 112.0];
    for (var i = 0; i < 4; i++) {
      final a = base[i] + 0.5 * flap + (i * 0.05) * flap;
      fingers.add(wrist + Offset(math.cos(a), math.sin(a)) * (lens[i] * k));
    }
    final root = far ? const Offset(-30, -14) : const Offset(-38, -10);

    // The membrane, scalloped between the finger tips.
    final m = Path()..moveTo(shoulder.dx, shoulder.dy);
    m.lineTo(elbow.dx, elbow.dy);
    m.lineTo(wrist.dx, wrist.dy);
    m.lineTo(fingers[3].dx, fingers[3].dy);
    for (var i = 3; i > 0; i--) {
      final a = fingers[i], b = fingers[i - 1];
      final mid = Offset.lerp(a, b, 0.5)!;
      final pull = Offset.lerp(mid, wrist, 0.26 + 0.04 * flap)!;
      m.quadraticBezierTo(pull.dx, pull.dy, b.dx, b.dy);
    }
    // Along the trailing edge down to the body.
    final f0 = fingers[0];
    final lowPull = Offset.lerp(Offset.lerp(f0, root, 0.5)!, wrist, 0.22)!;
    m.quadraticBezierTo(lowPull.dx, lowPull.dy, root.dx, root.dy);
    m.lineTo(shoulder.dx, shoulder.dy);
    m.close();
    final bounds = m.getBounds();
    c.drawPath(
      m,
      _p
        ..shader = Gradient.radial(
          wrist,
          bounds.longestSide,
          [
            Color.lerp(_membrane, const Color(0xFFFF7A3C), 0.25)!,
            _membrane,
            _membraneDark,
          ],
          const [0, 0.45, 1],
        )
        ..color = Color.fromRGBO(255, 255, 255, far ? 0.9 : 1.0),
    );
    _p.shader = null;
    // Veins: fine lines from each finger to the trailing edge.
    c.save();
    c.clipPath(m);
    _s
      ..strokeWidth = 1
      ..color = const Color(0x55200404);
    for (var i = 0; i < 4; i++) {
      for (final f in const [0.35, 0.55, 0.78]) {
        final from = Offset.lerp(wrist, fingers[i], f)!;
        final next = i == 3 ? root : fingers[i + 1];
        final to = Offset.lerp(Offset.lerp(wrist, next, f)!, from, 0.5)!;
        c.drawLine(from, to, _s);
      }
    }
    // Light through the membrane, near the bones.
    _s
      ..strokeWidth = 7
      ..color = const Color(0x22FFB36A);
    for (final f in fingers) {
      c.drawLine(wrist, Offset.lerp(wrist, f, 0.9)!, _s);
    }
    // Rips in a battered wing.
    if (hurt > 0.4) {
      for (final i in const [1, 2]) {
        final p = Offset.lerp(wrist, fingers[i], 0.7)!;
        c.drawPath(
          Path()
            ..moveTo(p.dx - 6, p.dy - 3)
            ..lineTo(p.dx + 4, p.dy + 8)
            ..lineTo(p.dx + 8, p.dy - 4)
            ..close(),
          _p..color = const Color(0xFF1A0505),
        );
      }
    }
    c.restore();
    c.drawPath(
      m,
      _s
        ..strokeWidth = 1.4
        ..color = const Color(0xAA200404),
    );
    // The bones: arm and fingers, thick at the wrist and thin at the tip.
    void bone(Offset a, Offset b, double w0, double w1) {
      final d = b - a;
      final l = d.distance;
      if (l == 0) return;
      final n = Offset(-d.dy, d.dx) / l;
      final p = Path()
        ..moveTo(a.dx + n.dx * w0 / 2, a.dy + n.dy * w0 / 2)
        ..lineTo(b.dx + n.dx * w1 / 2, b.dy + n.dy * w1 / 2)
        ..lineTo(b.dx - n.dx * w1 / 2, b.dy - n.dy * w1 / 2)
        ..lineTo(a.dx - n.dx * w0 / 2, a.dy - n.dy * w0 / 2)
        ..close();
      c.drawPath(
        p,
        _p..color = far ? const Color(0xFF4A0F10) : const Color(0xFF7A1A18),
      );
      c.drawLine(
        a - n * (w0 * 0.15),
        b - n * (w1 * 0.15),
        _s
          ..strokeWidth = 0.9
          ..color = const Color(0x55FFB36A),
      );
    }

    bone(shoulder, elbow, 12, 9);
    bone(elbow, wrist, 9, 7);
    for (final f in fingers) {
      bone(wrist, f, 6, 1.2);
    }
    // The joints, and the thumb claw at the wrist.
    c.drawCircle(
      elbow,
      5.4,
      _p..color = far ? const Color(0xFF4A0F10) : const Color(0xFF8E1F1B),
    );
    c.drawCircle(
      wrist,
      6.4,
      _p..color = far ? const Color(0xFF4A0F10) : const Color(0xFF8E1F1B),
    );
    final claw = Path()
      ..moveTo(wrist.dx - 3, wrist.dy - 2)
      ..quadraticBezierTo(
        wrist.dx + 4,
        wrist.dy - 18,
        wrist.dx + 18,
        wrist.dy - 20,
      )
      ..quadraticBezierTo(
        wrist.dx + 8,
        wrist.dy - 10,
        wrist.dx + 4,
        wrist.dy + 2,
      )
      ..close();
    c.drawPath(claw, _p..color = far ? _hornDark : _horn);
    c.drawPath(
      claw,
      _s
        ..strokeWidth = 0.9
        ..color = const Color(0xAA3A2A10),
    );
  }

  // ---------------------------------------------------------------- head
  static void _head(
    Canvas c,
    List<Offset> neck,
    double t,
    double glow,
    double hurt,
  ) {
    final at = neck[3];
    final dir = _tan(neck[0], neck[1], neck[2], neck[3], 1);
    final ang = math.atan2(dir.dy, dir.dx) * 0.4 + 0.18;
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(ang);
    final jaw = glow * 0.55 + 0.06 * math.sin(t * 2.0);

    // Horns, swept back, and the crest of spines.
    for (final (len, spread, w) in const [
      (52.0, -34.0, 11.0),
      (38.0, -14.0, 8.0),
    ]) {
      final horn = Path()
        ..moveTo(10, -14)
        ..quadraticBezierTo(-4, -16 + spread * 0.2, -len * 0.55, spread - 4)
        ..quadraticBezierTo(-len, spread + 2, -len - 8, spread - 12)
        ..quadraticBezierTo(-len + 4, spread + 12, -len * 0.4, spread + 8)
        ..quadraticBezierTo(0, -2, 10 - w * 0.2, -4)
        ..close();
      c.drawPath(
        horn,
        _p
          ..shader = Gradient.linear(
            const Offset(10, -10),
            Offset(-len, spread),
            const [_hornDark, _horn],
          ),
      );
      _p.shader = null;
      c.drawPath(
        horn,
        _s
          ..strokeWidth = 1
          ..color = const Color(0xAA3A2A10),
      );
      for (var r = 1; r < 5; r++) {
        final f = r / 5;
        final px = 10 - (10 + len * 0.7) * f;
        final py = -12 + (spread - 2) * f * 0.9;
        c.drawLine(
          Offset(px, py - 4),
          Offset(px - 1, py + 4),
          _s
            ..strokeWidth = 0.9
            ..color = const Color(0x553A2A10),
        );
      }
    }
    for (var i = 0; i < 4; i++) {
      final x = 14 - i * 9.0;
      c.drawPath(
        Path()
          ..moveTo(x, -15)
          ..lineTo(x - 8, -26 - i * 1.5)
          ..lineTo(x - 5, -13)
          ..close(),
        _p..color = _back,
      );
    }
    // Cheek frill.
    for (var i = 0; i < 3; i++) {
      final y = 4.0 + i * 5;
      c.drawPath(
        Path()
          ..moveTo(4, y)
          ..lineTo(-14 - i * 3, y + 4 + i * 2)
          ..lineTo(5, y + 7)
          ..close(),
        _p..color = i.isEven ? _mid : _back,
      );
    }
    // The lower jaw, hinged near the cheek, opens as fire gathers.
    c.save();
    c.translate(10, 8);
    c.rotate(jaw);
    c.translate(-10, -8);
    final low = Path()
      ..moveTo(-8, 10)
      ..quadraticBezierTo(20, 24, 54, 12)
      ..lineTo(56, 7)
      ..quadraticBezierTo(24, 13, 4, 6)
      ..close();
    c.drawPath(
      low,
      _p
        ..shader = Gradient.linear(
          const Offset(0, 6),
          const Offset(0, 22),
          const [_mid, _back],
        ),
    );
    _p.shader = null;
    c.drawPath(
      low,
      _s
        ..strokeWidth = 1.2
        ..color = const Color(0xAA200404),
    );
    // Lower teeth.
    for (var i = 0; i < 6; i++) {
      final x = 14 + i * 7.0;
      c.drawPath(
        Path()
          ..moveTo(x, 9.5)
          ..lineTo(x + 2.4, 1.5)
          ..lineTo(x + 5, 9)
          ..close(),
        _p..color = _horn,
      );
    }
    c.restore();

    // The inside of the mouth, glowing as the fire gathers.
    if (glow > 0.02) {
      final m = Path()
        ..moveTo(2, 6)
        ..lineTo(56, 4)
        ..lineTo(54, 6 + jaw * 40)
        ..lineTo(6, 10 + jaw * 12)
        ..close();
      c.drawPath(m, _p..color = Color.fromRGBO(255, 100, 20, 0.5 + 0.5 * glow));
    }

    // The skull and snout.
    final skull = Path()
      ..moveTo(-10, -2)
      ..cubicTo(-12, -20, 4, -22, 18, -20)
      ..cubicTo(34, -18, 48, -14, 58, -6)
      ..cubicTo(62, -2, 62, 3, 56, 5)
      ..lineTo(4, 7)
      ..cubicTo(-6, 7, -10, 4, -10, -2)
      ..close();
    c.drawPath(
      skull,
      _p
        ..shader = Gradient.linear(
          const Offset(0, -22),
          const Offset(0, 8),
          const [_hi, _mid, _back],
          const [0, 0.5, 1],
        ),
    );
    _p.shader = null;
    // Scales and ridges on the face.
    _s
      ..strokeWidth = 0.9
      ..color = const Color(0x33000000);
    for (var i = 0; i < 7; i++) {
      c.drawArc(
        Rect.fromLTWH(-2 + i * 7.0, -14 + (i % 2) * 5, 8, 7),
        0.2,
        math.pi - 0.4,
        false,
        _s,
      );
    }
    c.drawPath(
      skull,
      _s
        ..strokeWidth = 1.5
        ..color = const Color(0xAA200404),
    );
    // Brow ridge, nostril and the line of the mouth.
    c.drawPath(
      Path()
        ..moveTo(10, -14)
        ..quadraticBezierTo(22, -20, 34, -12)
        ..lineTo(32, -9)
        ..quadraticBezierTo(22, -14, 12, -9)
        ..close(),
      _p..color = _back,
    );
    c.drawOval(
      Rect.fromLTWH(50, -9, 5, 3.6),
      _p..color = const Color(0xFF140303),
    );
    c.drawPath(
      Path()
        ..moveTo(2, 5)
        ..quadraticBezierTo(30, 11, 56, 4),
      _s
        ..strokeWidth = 1.4
        ..color = const Color(0xFF140303),
    );
    // Upper teeth.
    for (var i = 0; i < 6; i++) {
      final x = 16 + i * 7.0;
      c.drawPath(
        Path()
          ..moveTo(x, 6.4)
          ..lineTo(x + 2.4, 14)
          ..lineTo(x + 5, 6.8)
          ..close(),
        _p..color = _horn,
      );
    }
    // The eye: a glowing slit.
    final eye = const Offset(24, -9);
    c.drawCircle(
      eye,
      11,
      _p
        ..shader = Gradient.radial(eye, 11, [
          Color.fromRGBO(255, 190, 60, 0.55 + 0.4 * glow),
          const Color(0x00FFB300),
        ]),
    );
    _p.shader = null;
    c.drawPath(
      Path()
        ..moveTo(18, -9)
        ..quadraticBezierTo(24, -15, 31, -9)
        ..quadraticBezierTo(24, -4.5, 18, -9)
        ..close(),
      _p
        ..color = Color.lerp(
          const Color(0xFFFFC21A),
          const Color(0xFFFFFFFF),
          glow,
        )!,
    );
    c.drawOval(
      Rect.fromCenter(center: eye.translate(0.5, 0), width: 2.4, height: 8),
      _p..color = const Color(0xFF140303),
    );
    c.drawCircle(
      eye.translate(-2.2, -2.4),
      1.2,
      _p..color = const Color(0xCCFFFFFF),
    );
    // Fire gathering at the mouth, and smoke from the nostril.
    if (glow > 0.02) {
      final mouth = const Offset(58, 8);
      final r = 6 + 22 * glow;
      c.drawCircle(
        mouth,
        r * 1.7,
        _p
          ..shader = Gradient.radial(mouth, r * 1.7, const [
            Color(0x99FFA726),
            Color(0x00FF6D00),
          ]),
      );
      _p.shader = null;
      c.drawCircle(mouth, r, _p..color = const Color(0xCCFF7A1A));
      c.drawCircle(mouth, r * 0.6, _p..color = const Color(0xEEFFC947));
      c.drawCircle(mouth, r * 0.28, _p..color = const Color(0xFFFFF8E1));
    }
    for (var i = 0; i < 3; i++) {
      final ph = (t * 0.6 + i / 3) % 1;
      c.drawCircle(
        Offset(54 + ph * 18, -8 - ph * 22),
        2 + ph * 6,
        _p..color = Color.fromRGBO(60, 60, 64, 0.4 * (1 - ph)),
      );
    }
    c.restore();
  }

  // -------------------------------------------------------------- embers
  static void _embers(Canvas c, double t, double glow) {
    for (var i = 0; i < 16; i++) {
      final ph = (t * (0.35 + (i % 4) * 0.08) + i * 0.173) % 1;
      final x = -80 + (i * 37 % 160) + math.sin(t * 2 + i) * 8;
      final y = -20 - ph * 140;
      final a = (1 - ph) * (0.5 + 0.5 * glow);
      c.drawCircle(
        Offset(x, y),
        1.2 + (i % 3) * 0.7,
        _p..color = Color.fromRGBO(255, 170 + (i % 3) * 20, 60, a),
      );
    }
  }
}
