import 'dart:math' as math;
import 'dart:ui';

/// A coastal castle, drawn in detail: a rocky plinth with grass, a curtain
/// wall of laid stone with battlements, arrow slits and gun ports, a
/// gatehouse with a portcullis and banners, round corner towers with tiled
/// roofs, a tall keep with turrets, and lit windows. The still parts are
/// recorded once into a [Picture]; flags, torches, cannons, flames and
/// battle damage are drawn over it each frame by [paintLive].
///
/// Drawn in its own units: the middle of the foot is the origin, up is
/// negative y, about 380 wide and 330 tall.
class CastleArt {
  CastleArt._();

  static const Rect bounds = Rect.fromLTRB(-200, -340, 200, 60);

  /// Where the flags fly: pole top and the way the cloth is cut.
  static const List<(Offset, double, int)> flags = [
    (Offset(0, -338), 40, 0),
    (Offset(-150, -262), 30, 1),
    (Offset(150, -262), 30, 1),
    (Offset(-96, -246), 24, 2),
    (Offset(96, -246), 24, 2),
  ];

  /// The gun ports in the curtain wall, where the cannons stand.
  static const List<Offset> gunPorts = [
    Offset(-100, -50),
    Offset(-72, -50),
    Offset(72, -50),
    Offset(100, -50),
  ];

  /// Torches beside the gate.
  static const List<Offset> torches = [Offset(-34, -62), Offset(34, -62)];

  /// Spots where a battered castle burns.
  static const List<Offset> burnSpots = [
    Offset(-96, -104),
    Offset(60, -112),
    Offset(-20, -146),
    Offset(142, -176),
    Offset(-150, -150),
  ];

  static Picture? _still;

  /// The castle at rest.
  static Picture get still => _still ??= _build();

  // ---------------------------------------------------------------- colours
  static const Color _stoneLight = Color(0xFFD2CEC4);
  static const Color _stoneMid = Color(0xFFADA89D);
  static const Color _stoneDark = Color(0xFF7E796E);
  static const Color _stoneShade = Color(0xFF4D4A44);
  static const Color _roofLight = Color(0xFFC8453A);
  static const Color _roofDark = Color(0xFF7A1F1A);
  static const Color _wood = Color(0xFF6B4A2B);
  static const Color _iron = Color(0xFF2A2C30);

  static Paint _fill(Color c) => Paint()..color = c;

  static Paint _grad(
    Rect r,
    List<Color> colors, {
    bool vertical = false,
  }) => Paint()
    ..shader = Gradient.linear(
      vertical ? r.topCenter : r.centerLeft,
      vertical ? r.bottomCenter : r.centerRight,
      colors,
      colors.length == 2
          ? null
          : [for (var i = 0; i < colors.length; i++) i / (colors.length - 1)],
    );

  static Paint _line(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round;

  // ------------------------------------------------------------------ build
  static Picture _build() {
    final rec = PictureRecorder();
    final c = Canvas(rec, bounds);
    final rnd = math.Random(11);
    _groundShadow(c);
    _plinth(c, rnd);
    _rearTowers(c, rnd);
    _keep(c, rnd);
    _wall(c, rnd);
    _gatehouse(c, rnd);
    _cornerTower(c, rnd, -146);
    _cornerTower(c, rnd, 146);
    _foreground(c, rnd);
    return rec.endRecording();
  }

  static void _groundShadow(Canvas c) {
    c.drawOval(
      const Rect.fromLTRB(-190, -10, 200, 40),
      _fill(const Color(0x33000000)),
    );
  }

  /// The rocky foot: layered cliff, a grass cap, boulders and bushes.
  static void _plinth(Canvas c, math.Random rnd) {
    final path = Path()..moveTo(-186, -4);
    for (var x = -186.0; x <= 186; x += 12) {
      path.lineTo(x, -6 + rnd.nextDouble() * 6 - 3);
    }
    path.lineTo(188, 18);
    for (var x = 186.0; x >= -186; x -= 14) {
      path.lineTo(x, 26 + rnd.nextDouble() * 12);
    }
    path.lineTo(-190, 16);
    path.close();
    const r = Rect.fromLTRB(-190, -10, 190, 40);
    c.drawPath(
      path,
      _grad(r, const [
        Color(0xFF9A8870),
        Color(0xFF6E5E4A),
        Color(0xFF3F352B),
      ], vertical: true),
    );
    // Rock strata and cracks.
    c.save();
    c.clipPath(path);
    for (var i = 0; i < 5; i++) {
      final y = 2.0 + i * 7;
      final p = Path()..moveTo(-190, y);
      for (var x = -190.0; x < 190; x += 24) {
        p.quadraticBezierTo(
          x + 12,
          y + rnd.nextDouble() * 5 - 2,
          x + 24,
          y + rnd.nextDouble() * 3,
        );
      }
      c.drawPath(p, _line(const Color(0x33000000), 1.4));
      c.drawPath(
        p.shift(const Offset(0, 1.6)),
        _line(const Color(0x22FFFFFF), 1),
      );
    }
    for (var i = 0; i < 18; i++) {
      final x = -180 + rnd.nextDouble() * 360;
      final y = -2 + rnd.nextDouble() * 30;
      c.drawLine(
        Offset(x, y),
        Offset(x + rnd.nextDouble() * 6 - 3, y + 6 + rnd.nextDouble() * 6),
        _line(const Color(0x44000000), 1.2),
      );
    }
    c.restore();
    // The grass cap.
    final cap = Path()..moveTo(-186, -4);
    for (var x = -186.0; x <= 188; x += 10) {
      cap.lineTo(x, -9 + rnd.nextDouble() * 5);
    }
    cap.lineTo(188, 1);
    for (var x = 188.0; x >= -186; x -= 13) {
      cap.lineTo(x, 3 + rnd.nextDouble() * 5);
    }
    cap.close();
    c.drawPath(
      cap,
      _grad(const Rect.fromLTRB(-190, -12, 190, 8), const [
        Color(0xFF86B454),
        Color(0xFF4F7F2E),
      ], vertical: true),
    );
    for (var i = 0; i < 70; i++) {
      final x = -184 + rnd.nextDouble() * 368;
      final y = -8 + rnd.nextDouble() * 8;
      c.drawLine(
        Offset(x, y),
        Offset(x + rnd.nextDouble() * 3 - 1.5, y - 3 - rnd.nextDouble() * 4),
        _line(
          Color.lerp(
            const Color(0xFF9CCB62),
            const Color(0xFF3E6B24),
            rnd.nextDouble(),
          )!,
          1.2,
        ),
      );
    }
    // Boulders at the base, lit from the left.
    for (var i = 0; i < 9; i++) {
      final x = -176 + i * 44 + rnd.nextDouble() * 18;
      final w = 16 + rnd.nextDouble() * 16;
      final h = 9 + rnd.nextDouble() * 7;
      final b = Rect.fromCenter(
        center: Offset(x, 22 + rnd.nextDouble() * 8),
        width: w,
        height: h,
      );
      c.drawOval(b.shift(const Offset(2, 3)), _fill(const Color(0x44000000)));
      c.drawOval(b, _grad(b, const [Color(0xFFB8AC98), Color(0xFF5E5242)]));
      c.drawArc(
        b.deflate(2),
        math.pi * 1.05,
        math.pi * 0.7,
        false,
        _line(const Color(0x66FFFFFF), 1.2),
      );
    }
  }

  // ------------------------------------------------------------ masonry
  /// Fills [clip] (inside [r]) with laid stone: a lit-from-the-left
  /// gradient, rows of mortar, staggered joints and stray darker and
  /// lighter blocks.
  static void _stone(
    Canvas c,
    Path clip,
    Rect r,
    math.Random rnd, {
    Color light = _stoneLight,
    Color mid = _stoneMid,
    Color dark = _stoneDark,
    double course = 8,
    double haze = 0,
  }) {
    c.save();
    c.clipPath(clip);
    Color h(Color x) =>
        haze == 0 ? x : Color.lerp(x, const Color(0xFF8FA3B8), haze)!;
    c.drawRect(r, _grad(r, [h(light), h(mid), h(dark)]));
    final rows = (r.height / course).ceil();
    for (var row = 0; row < rows; row++) {
      final y = r.top + row * course;
      c.drawLine(
        Offset(r.left, y),
        Offset(r.right, y),
        _line(const Color(0x30000000), 0.9),
      );
      c.drawLine(
        Offset(r.left, y + 0.9),
        Offset(r.right, y + 0.9),
        _line(const Color(0x1AFFFFFF), 0.7),
      );
      var x = r.left + (row.isOdd ? course * 0.9 : 0);
      while (x < r.right) {
        final bw = course * (1.5 + rnd.nextDouble() * 1.4);
        c.drawLine(
          Offset(x, y),
          Offset(x, y + course),
          _line(const Color(0x28000000), 0.9),
        );
        // A block a little darker or lighter than its neighbours.
        if (rnd.nextDouble() < 0.18) {
          c.drawRect(
            Rect.fromLTWH(x + 1, y + 1, bw - 1, course - 1),
            _fill(
              rnd.nextBool()
                  ? const Color(0x14000000)
                  : const Color(0x14FFFFFF),
            ),
          );
        }
        x += bw;
      }
    }
    c.restore();
  }

  /// Weathering: dark streaks running down from [r]'s top.
  static void _streaks(Canvas c, Rect r, math.Random rnd, int n) {
    for (var i = 0; i < n; i++) {
      final x = r.left + 4 + rnd.nextDouble() * (r.width - 8);
      final len = 8 + rnd.nextDouble() * (r.height * 0.5);
      c.drawLine(
        Offset(x, r.top + 1),
        Offset(x, r.top + len),
        _line(const Color(0x1C000000), 1.6),
      );
    }
  }

  /// A row of merlons along the top of a wall from [x0] to [x1] at [y].
  static void _battlements(
    Canvas c,
    double x0,
    double x1,
    double y,
    math.Random rnd, {
    double w = 12,
    double gap = 7,
    double h = 13,
    double haze = 0,
  }) {
    Color hz(Color x) =>
        haze == 0 ? x : Color.lerp(x, const Color(0xFF8FA3B8), haze)!;
    for (var x = x0; x + w <= x1 + 0.1; x += w + gap) {
      final m = Rect.fromLTWH(x, y - h, w, h + 1);
      c.drawRect(m, _grad(m, [hz(_stoneLight), hz(_stoneMid), hz(_stoneDark)]));
      // Lit top edge, shadowed right edge, a seam.
      c.drawRect(
        Rect.fromLTWH(x, y - h, w, 2.4),
        _fill(const Color(0x66FFFFFF)),
      );
      c.drawRect(
        Rect.fromLTWH(x + w - 2.4, y - h + 2.4, 2.4, h),
        _fill(const Color(0x33000000)),
      );
      c.drawLine(
        Offset(x + 1, y - h / 2),
        Offset(x + w - 1, y - h / 2),
        _line(const Color(0x22000000), 0.8),
      );
    }
    // The parapet under them.
    final p = Rect.fromLTRB(x0 - 2, y, x1 + 2, y + 5);
    c.drawRect(p, _grad(p, [hz(_stoneLight), hz(_stoneDark)]));
    c.drawRect(
      Rect.fromLTRB(x0 - 2, y + 5, x1 + 2, y + 9),
      _fill(const Color(0x40000000)),
    );
  }

  /// An arched window with a lit pane, a stone frame and a sill.
  static void _window(
    Canvas c,
    Offset at,
    double w,
    double h, {
    bool lit = true,
  }) {
    final p = Path()
      ..moveTo(at.dx - w / 2, at.dy)
      ..lineTo(at.dx - w / 2, at.dy - h + w / 2)
      ..arcToPoint(
        Offset(at.dx + w / 2, at.dy - h + w / 2),
        radius: Radius.circular(w / 2),
      )
      ..lineTo(at.dx + w / 2, at.dy)
      ..close();
    c.drawPath(p.shift(const Offset(1.5, 1.5)), _fill(const Color(0x33000000)));
    c.drawPath(
      p,
      lit
          ? _grad(Rect.fromLTWH(at.dx - w / 2, at.dy - h, w, h), const [
              Color(0xFFFFE9A8),
              Color(0xFFE0922E),
            ], vertical: true)
          : _fill(const Color(0xFF14100C)),
    );
    // Mullion and glazing bars.
    c.drawLine(
      Offset(at.dx, at.dy - h + w / 2),
      Offset(at.dx, at.dy),
      _line(const Color(0xFF2A1B10), 1.2),
    );
    c.drawLine(
      Offset(at.dx - w / 2, at.dy - h * 0.45),
      Offset(at.dx + w / 2, at.dy - h * 0.45),
      _line(const Color(0xFF2A1B10), 1.2),
    );
    c.drawPath(p, _line(_stoneShade, 1.6));
    c.drawPath(
      p.shift(const Offset(-0.8, -0.8)),
      _line(const Color(0x66FFFFFF), 0.8),
    );
    c.drawRect(
      Rect.fromLTWH(at.dx - w / 2 - 2, at.dy, w + 4, 3),
      _grad(Rect.fromLTWH(at.dx - w / 2, at.dy, w + 4, 3), const [
        _stoneLight,
        _stoneDark,
      ]),
    );
  }

  static void _slit(Canvas c, Offset at, double h) {
    c.drawRect(
      Rect.fromLTWH(at.dx - 1.6, at.dy - h, 3.2, h),
      _fill(const Color(0xFF15110D)),
    );
    c.drawRect(
      Rect.fromLTWH(at.dx - 3, at.dy - h - 1, 1.2, h + 2),
      _fill(const Color(0x40FFFFFF)),
    );
  }

  /// A conical tiled roof from a base of [w] at [y], rising [h].
  static void _roof(
    Canvas c,
    double cx,
    double y,
    double w,
    double h,
    math.Random rnd, {
    double haze = 0,
  }) {
    Color hz(Color x) =>
        haze == 0 ? x : Color.lerp(x, const Color(0xFF8FA3B8), haze)!;
    final p = Path()
      ..moveTo(cx - w / 2 - 5, y)
      ..quadraticBezierTo(cx - w * 0.2, y - h * 0.55, cx, y - h)
      ..quadraticBezierTo(cx + w * 0.2, y - h * 0.55, cx + w / 2 + 5, y)
      ..close();
    final r = Rect.fromLTWH(cx - w / 2, y - h, w, h);
    c.drawPath(
      p,
      Paint()
        ..shader = Gradient.linear(
          r.centerLeft,
          r.centerRight,
          [hz(_roofLight), hz(const Color(0xFFB03228)), hz(_roofDark)],
          const [0, 0.45, 1],
        ),
    );
    c.save();
    c.clipPath(p);
    // Rows of tiles, each a little scalloped.
    for (var i = 1; i < 9; i++) {
      final ty = y - h * i / 9;
      final half = (w / 2 + 5) * (1 - i / 9);
      final row = Path()..moveTo(cx - half, ty);
      final n = math.max(2, (half / 5).floor());
      for (var k = 0; k < n; k++) {
        final x0 = cx - half + k * (half * 2 / n);
        row.quadraticBezierTo(x0 + half / n, ty + 3.4, x0 + half * 2 / n, ty);
      }
      c.drawPath(row, _line(const Color(0x40000000), 0.9));
    }
    // A highlight streak down the lit side.
    c.drawLine(
      Offset(cx - w * 0.16, y - 2),
      Offset(cx - 1, y - h + 4),
      _line(const Color(0x40FFFFFF), 2.2),
    );
    c.restore();
    c.drawPath(p, _line(const Color(0x66000000), 1));
    // Finial.
    c.drawCircle(Offset(cx, y - h), 2.8, _fill(const Color(0xFFE8B730)));
    c.drawLine(
      Offset(cx, y - h),
      Offset(cx, y - h - 14),
      _line(const Color(0xFF3A2A1C), 1.6),
    );
  }

  // --------------------------------------------------------------- towers
  /// A round tower: the body shaded like a cylinder with curved courses,
  /// a corbelled top with merlons, windows, slits and a tiled cone.
  static void _tower(
    Canvas c,
    math.Random rnd,
    double cx,
    double base,
    double top,
    double r,
    double roofH, {
    double haze = 0,
    int windows = 2,
  }) {
    Color hz(Color x) =>
        haze == 0 ? x : Color.lerp(x, const Color(0xFF8FA3B8), haze)!;
    final body = Rect.fromLTRB(cx - r, top, cx + r, base);
    // Shadow thrown on the wall behind.
    c.drawRect(body.shift(const Offset(5, 2)), _fill(const Color(0x22000000)));
    c.drawRect(
      body,
      Paint()
        ..shader = Gradient.linear(
          body.centerLeft,
          body.centerRight,
          [
            hz(_stoneMid),
            hz(_stoneLight),
            hz(_stoneMid),
            hz(_stoneDark),
            hz(_stoneShade),
          ],
          const [0, 0.22, 0.5, 0.8, 1],
        ),
    );
    c.save();
    c.clipRect(body);
    for (var y = top; y < base; y += 8) {
      final k = Path()
        ..moveTo(cx - r, y)
        ..quadraticBezierTo(cx, y + 4.5, cx + r, y);
      c.drawPath(k, _line(const Color(0x30000000), 0.9));
      var x = cx - r + 3 + rnd.nextDouble() * 6;
      final row = ((y - top) / 8).floor();
      x += row.isOdd ? 5 : 0;
      while (x < cx + r) {
        // Joints bunch up toward the edges of the cylinder.
        c.drawLine(
          Offset(x, y + 2),
          Offset(x, y + 8),
          _line(const Color(0x22000000), 0.8),
        );
        final t = ((x - cx) / r).abs();
        x += 12 - 7 * t * t;
      }
    }
    // Weathering.
    for (var i = 0; i < 4; i++) {
      final x = cx - r + 5 + rnd.nextDouble() * (r * 2 - 10);
      c.drawLine(
        Offset(x, top + 12),
        Offset(x, top + 12 + 10 + rnd.nextDouble() * 22),
        _line(const Color(0x18000000), 1.5),
      );
    }
    c.restore();
    // Windows and slits.
    final span = base - top;
    if (windows >= 1) {
      _window(c, Offset(cx - r * 0.05, top + span * 0.5), 11, 19);
    }
    if (windows >= 2) {
      _slit(c, Offset(cx - r * 0.45, top + span * 0.78), 16);
      _slit(c, Offset(cx + r * 0.48, top + span * 0.3), 16);
    }
    // The corbelled gallery and its merlons.
    final gal = Rect.fromLTRB(cx - r - 6, top - 7, cx + r + 6, top + 4);
    c.drawRect(gal.shift(const Offset(0, 5)), _fill(const Color(0x40000000)));
    c.drawRect(
      gal,
      Paint()
        ..shader = Gradient.linear(
          gal.centerLeft,
          gal.centerRight,
          [hz(_stoneLight), hz(_stoneMid), hz(_stoneShade)],
          const [0, 0.5, 1],
        ),
    );
    for (var i = 0; i < 6; i++) {
      final x = cx - r - 4 + i * ((r * 2 + 8) / 5.6);
      c.drawRect(
        Rect.fromLTWH(x, top + 4, 4, 5),
        _fill(const Color(0x55000000)),
      );
    }
    // The cone.
    _roof(c, cx, top - 6, r * 2 + 4, roofH, rnd, haze: haze);
  }

  static void _cornerTower(Canvas c, math.Random rnd, double cx) {
    _tower(c, rnd, cx, 4, -150, 30, 78, windows: 2);
  }

  static void _rearTowers(Canvas c, math.Random rnd) {
    _tower(c, rnd, -96, -50, -176, 22, 60, haze: 0.18, windows: 1);
    _tower(c, rnd, 96, -50, -176, 22, 60, haze: 0.18, windows: 1);
  }

  /// The tall keep at the back, with turrets at its corners.
  static void _keep(Canvas c, math.Random rnd) {
    final k = Rect.fromLTRB(-50, -250, 50, -60);
    final path = Path()..addRect(k);
    c.drawRect(k.shift(const Offset(6, 0)), _fill(const Color(0x22000000)));
    _stone(c, path, k, rnd, haze: 0.12, course: 8.5);
    _streaks(c, k, rnd, 9);
    // Side shading to give the block a corner.
    c.drawRect(
      Rect.fromLTRB(26, -250, 50, -60),
      _fill(const Color(0x26000000)),
    );
    c.drawLine(
      const Offset(26, -250),
      const Offset(26, -60),
      _line(const Color(0x33000000), 1.4),
    );
    // Windows: tall pairs and a round rose above.
    _window(c, const Offset(-22, -150), 13, 26);
    _window(c, const Offset(2, -150), 13, 26);
    _window(c, const Offset(-22, -202), 12, 24);
    _window(c, const Offset(2, -202), 12, 24);
    c.drawCircle(const Offset(-10, -232), 8, _fill(const Color(0xFFE0922E)));
    c.drawCircle(const Offset(-10, -232), 8, _line(_stoneShade, 1.6));
    for (var a = 0; a < 6; a++) {
      c.drawLine(
        const Offset(-10, -232),
        Offset(
          -10 + math.cos(a * math.pi / 3) * 8,
          -232 + math.sin(a * math.pi / 3) * 8,
        ),
        _line(const Color(0xFF2A1B10), 1),
      );
    }
    // Machicolations under the top.
    for (var x = -48.0; x < 48; x += 11) {
      c.drawRect(Rect.fromLTWH(x, -243, 8, 7), _fill(const Color(0xFF55514A)));
      c.drawRect(
        Rect.fromLTWH(x + 1, -243, 6, 3),
        _fill(const Color(0xFF8A857A)),
      );
    }
    _battlements(c, -50, 50, -250, rnd, haze: 0.12);
    // Square turrets at the corners, with pyramid roofs.
    for (final tx in const [-50.0, 50.0]) {
      final t = Rect.fromLTRB(tx - 9, -296, tx + 9, -250);
      _stone(c, Path()..addRect(t), t, rnd, haze: 0.1, course: 7);
      _slit(c, Offset(tx, -272), 14);
      final roof = Path()
        ..moveTo(tx - 12, -296)
        ..lineTo(tx, -326)
        ..lineTo(tx + 12, -296)
        ..close();
      c.drawPath(
        roof,
        _grad(Rect.fromLTWH(tx - 12, -326, 24, 30), const [
          _roofLight,
          _roofDark,
        ]),
      );
      c.drawPath(roof, _line(const Color(0x66000000), 1));
      c.drawCircle(Offset(tx, -327), 2.4, _fill(const Color(0xFFE8B730)));
    }
    // Flag pole on the keep.
    c.drawLine(
      const Offset(0, -250),
      const Offset(0, -338),
      _line(const Color(0xFF3A2A1C), 2.4),
    );
    c.drawCircle(const Offset(0, -339), 3, _fill(const Color(0xFFE8B730)));
  }

  // ------------------------------------------------------- curtain wall
  static void _wall(Canvas c, math.Random rnd) {
    const r = Rect.fromLTRB(-150, -100, 150, -4);
    // Wall walk seen behind the merlons.
    c.drawRect(
      Rect.fromLTRB(-150, -112, 150, -100),
      _fill(const Color(0xFF55514A)),
    );
    _stone(c, Path()..addRect(r), r, rnd, course: 8);
    _streaks(c, r, rnd, 20);
    // Heavy shadow under the wall-walk lip and above the plinth.
    c.drawRect(
      const Rect.fromLTRB(-150, -100, 150, -90),
      _grad(const Rect.fromLTWH(0, -100, 1, 10), const [
        Color(0x55000000),
        Color(0x00000000),
      ], vertical: true),
    );
    c.drawRect(
      const Rect.fromLTRB(-150, -14, 150, -4),
      _grad(const Rect.fromLTWH(0, -14, 1, 10), const [
        Color(0x00000000),
        Color(0x66000000),
      ], vertical: true),
    );
    _battlements(c, -150, 150, -100, rnd);
    // Buttresses.
    for (final bx in const [-86.0, 86.0]) {
      final p = Path()
        ..moveTo(bx - 7, -8)
        ..lineTo(bx - 5, -98)
        ..lineTo(bx + 5, -98)
        ..lineTo(bx + 7, -8)
        ..close();
      _stone(c, p, p.getBounds(), rnd, course: 7, dark: _stoneShade);
      c.drawPath(p, _line(const Color(0x44000000), 1));
    }
    // Arrow slits.
    for (final sx in const [-112.0, -64.0, 64.0, 112.0]) {
      _slit(c, Offset(sx, -70), 18);
    }
    // Gun ports: a dark opening with a stone lip.
    for (final g in gunPorts) {
      final p = Rect.fromCenter(center: g, width: 17, height: 15);
      c.drawRect(
        p.inflate(2.5),
        _grad(p.inflate(2.5), const [_stoneLight, _stoneShade]),
      );
      c.drawRect(p, _fill(const Color(0xFF110D09)));
      c.drawRect(
        Rect.fromLTRB(p.left, p.top, p.right, p.top + 4),
        _fill(const Color(0x66000000)),
      );
    }
    // A string of pennants for the wall.
    for (final px in const [-124.0, 124.0]) {
      c.drawRect(
        Rect.fromLTWH(px - 7, -96, 14, 26),
        _fill(const Color(0xFF8E1B1B)),
      );
      c.drawPath(
        Path()
          ..moveTo(px - 7, -70)
          ..lineTo(px, -62)
          ..lineTo(px + 7, -70)
          ..close(),
        _fill(const Color(0xFF8E1B1B)),
      );
      c.drawCircle(Offset(px, -84), 3.4, _fill(const Color(0xFFE8B730)));
    }
  }

  // ------------------------------------------------------------ gatehouse
  static void _gatehouse(Canvas c, math.Random rnd) {
    const r = Rect.fromLTRB(-56, -150, 56, -4);
    c.drawRect(r.shift(const Offset(6, 0)), _fill(const Color(0x26000000)));
    _stone(
      c,
      Path()..addRect(r),
      r,
      rnd,
      course: 8,
      light: const Color(0xFFDAD6CC),
    );
    _streaks(c, r, rnd, 10);
    // Machicolations.
    for (var x = -54.0; x < 54; x += 11) {
      c.drawRect(Rect.fromLTWH(x, -143, 8, 8), _fill(const Color(0xFF4D4A44)));
      c.drawRect(
        Rect.fromLTWH(x + 1, -143, 6, 3),
        _fill(const Color(0xFF8E8A80)),
      );
    }
    _battlements(c, -56, 56, -150, rnd, w: 14, gap: 7);
    // The arch: voussoirs, the dark passage, and the portcullis.
    final arch = Path()
      ..moveTo(-24, -4)
      ..lineTo(-24, -58)
      ..arcToPoint(const Offset(24, -58), radius: const Radius.circular(24))
      ..lineTo(24, -4)
      ..close();
    final outer = Path()
      ..moveTo(-30, -4)
      ..lineTo(-30, -58)
      ..arcToPoint(const Offset(30, -58), radius: const Radius.circular(30))
      ..lineTo(30, -4)
      ..close();
    c.drawPath(
      outer,
      _grad(outer.getBounds(), const [_stoneLight, _stoneShade]),
    );
    for (var i = 0; i <= 10; i++) {
      final a = math.pi + i * math.pi / 10;
      c.drawLine(
        Offset(math.cos(a) * 24, -58 + math.sin(a) * 24),
        Offset(math.cos(a) * 30, -58 + math.sin(a) * 30),
        _line(const Color(0x66000000), 1.2),
      );
    }
    c.drawPath(arch, _fill(const Color(0xFF0E0A07)));
    c.save();
    c.clipPath(arch);
    // Depth: a warm glow from the courtyard beyond.
    c.drawRect(
      const Rect.fromLTRB(-24, -82, 24, -4),
      _grad(const Rect.fromLTRB(-24, -82, 24, -4), const [
        Color(0xFF2A1B10),
        Color(0xFF7A4B1E),
      ], vertical: true),
    );
    // Portcullis grid, raised halfway.
    for (var x = -22.0; x <= 22; x += 6) {
      c.drawLine(Offset(x, -82), Offset(x, -34), _line(_iron, 2.2));
    }
    for (var y = -80.0; y <= -34; y += 7) {
      c.drawLine(Offset(-24, y), Offset(24, y), _line(_iron, 2));
    }
    for (var x = -22.0; x <= 22; x += 6) {
      c.drawPath(
        Path()
          ..moveTo(x - 2, -34)
          ..lineTo(x, -28)
          ..lineTo(x + 2, -34)
          ..close(),
        _fill(_iron),
      );
    }
    c.restore();
    c.drawPath(arch, _line(const Color(0xFF000000), 1.4));
    // Studded doors folded behind the arch.
    for (final s in const [-1.0, 1.0]) {
      final d = Rect.fromLTRB(s < 0 ? -24 : 18, -52, s < 0 ? -18 : 24, -4);
      c.drawRect(d, _grad(d, const [_wood, Color(0xFF3A2814)]));
    }
    // Torch brackets and banners hanging beside the gate.
    for (final t in torches) {
      c.drawLine(Offset(t.dx, t.dy), Offset(t.dx, t.dy + 18), _line(_iron, 3));
      c.drawRect(Rect.fromLTWH(t.dx - 4, t.dy - 1, 8, 4), _fill(_iron));
    }
    for (final bx in const [-44.0, 44.0]) {
      final b = Path()
        ..moveTo(bx - 8, -120)
        ..lineTo(bx + 8, -120)
        ..lineTo(bx + 8, -80)
        ..lineTo(bx, -70)
        ..lineTo(bx - 8, -80)
        ..close();
      c.drawPath(
        b,
        _grad(b.getBounds(), const [Color(0xFFC62828), Color(0xFF7B1515)]),
      );
      c.drawPath(b, _line(const Color(0xFF3A0D0D), 1));
      c.drawCircle(Offset(bx, -102), 4.6, _fill(const Color(0xFFE8B730)));
      c.drawLine(
        Offset(bx - 3, -102),
        Offset(bx + 3, -102),
        _line(const Color(0xFF3A0D0D), 1.2),
      );
      c.drawLine(Offset(bx - 9, -121), Offset(bx + 9, -121), _line(_iron, 2));
    }
    _window(c, const Offset(0, -112), 14, 24);
    // The gate's coat of arms above the arch.
    final shield = Path()
      ..moveTo(-8, -98)
      ..lineTo(8, -98)
      ..lineTo(8, -90)
      ..quadraticBezierTo(8, -83, 0, -80)
      ..quadraticBezierTo(-8, -83, -8, -90)
      ..close();
    c.drawPath(shield, _fill(const Color(0xFF8E1B1B)));
    c.drawPath(shield, _line(const Color(0xFFE8B730), 1.4));
    c.drawLine(
      const Offset(0, -96),
      const Offset(0, -84),
      _line(const Color(0xFFE8B730), 1.4),
    );
  }

  // ----------------------------------------------------------- foreground
  static void _foreground(Canvas c, math.Random rnd) {
    // Stacked cannon balls and barrels by the right-hand wall.
    for (var row = 0; row < 3; row++) {
      for (var i = 0; i < 3 - row; i++) {
        final p = Offset(64 + i * 8 + row * 4.0, 2.0 - row * 7);
        c.drawCircle(p, 4.4, _fill(const Color(0xFF1E2024)));
        c.drawCircle(
          p.translate(-1.4, -1.4),
          1.5,
          _fill(const Color(0x66FFFFFF)),
        );
      }
    }
    for (final bx in const [-72.0, -60.0]) {
      final b = Rect.fromLTWH(bx, -12, 11, 14);
      c.drawRRect(
        RRect.fromRectAndRadius(b, const Radius.circular(3)),
        _grad(b, const [Color(0xFF8A5A2B), Color(0xFF4A2C12)]),
      );
      for (final y in const [-8.0, -1.0]) {
        c.drawLine(Offset(bx, y), Offset(bx + 11, y), _line(_iron, 1.4));
      }
    }
    // Bushes and a couple of pines on the cap.
    for (var i = 0; i < 14; i++) {
      final x = -186 + rnd.nextDouble() * 372;
      if (x.abs() < 40) continue;
      final r = 5 + rnd.nextDouble() * 6;
      final p = Offset(x, -3 + rnd.nextDouble() * 6);
      c.drawCircle(p.translate(1.5, 2), r, _fill(const Color(0x33000000)));
      c.drawCircle(p, r, _fill(const Color(0xFF3F7A2A)));
      c.drawCircle(
        p.translate(-r * 0.3, -r * 0.3),
        r * 0.65,
        _fill(const Color(0xFF5FA03C)),
      );
    }
    for (final px in const [-178.0, 176.0]) {
      c.drawRect(
        Rect.fromLTWH(px - 2, -16, 4, 18),
        _fill(const Color(0xFF4A2C12)),
      );
      for (var i = 0; i < 4; i++) {
        final w = 24 - i * 4.5;
        final y = -12.0 - i * 13;
        final p = Path()
          ..moveTo(px - w, y)
          ..lineTo(px, y - 22)
          ..lineTo(px + w, y)
          ..close();
        c.drawPath(
          p,
          _grad(p.getBounds(), const [Color(0xFF3F7A2A), Color(0xFF1F4A18)]),
        );
      }
    }
  }

  // ------------------------------------------------------------------ live
  static final Paint _lp = Paint();
  static final Paint _ls = Paint()..style = PaintingStyle.stroke;

  /// Everything that moves or changes: flags, torches, cannons turned toward
  /// [aim], muzzle flashes, and the cracks, scorch marks, fires and smoke of
  /// a castle that has been battered ([hurt] 0..1).
  static void paintLive(
    Canvas c, {
    required double t,
    required Offset aim,
    required double muzzle,
    required double hurt,
    required bool alive,
  }) {
    // Flags.
    for (final (top, len, kind) in flags) {
      _flag(c, top, len, t, kind);
    }
    // Torches.
    for (var i = 0; i < torches.length; i++) {
      final f = torches[i].translate(0, -3);
      final fl = 0.5 + 0.5 * math.sin(t * 13 + i * 2.1);
      _lp.shader = Gradient.radial(f, 26, const [
        Color(0x55FFB347),
        Color(0x00FFB347),
      ]);
      c.drawCircle(f, 26, _lp);
      _lp.shader = null;
      _lp.color = const Color(0xFFE65100);
      c.drawPath(_flame(f, 7 + fl * 2, 15 + fl * 5), _lp);
      _lp.color = const Color(0xFFFFB300);
      c.drawPath(_flame(f, 4.4 + fl, 10 + fl * 3), _lp);
      _lp.color = const Color(0xFFFFF59D);
      c.drawPath(_flame(f, 2, 5 + fl), _lp);
    }
    // Cannons in the gun ports.
    for (final g in gunPorts) {
      final len = alive ? 17.0 : 8.0;
      final d = aim;
      final tip = g + d * len;
      _ls
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 9
        ..color = const Color(0xFF16181C);
      c.drawLine(g, tip, _ls);
      _ls
        ..strokeWidth = 4.4
        ..color = const Color(0xFF50555E);
      c.drawLine(g.translate(0, -1.6), tip.translate(0, -1.6), _ls);
      _lp.color = const Color(0xFF0B0C0E);
      c.drawCircle(tip, 3.4, _lp);
      _lp.color = const Color(0x66FFFFFF);
      c.drawCircle(g + d * (len * 0.5) + const Offset(0, -3), 1.4, _lp);
      if (muzzle > 0) {
        final k = (muzzle / 0.2).clamp(0.0, 1.0);
        _lp.shader = Gradient.radial(
          tip,
          24,
          [
            Color.fromRGBO(255, 235, 150, k),
            Color.fromRGBO(255, 130, 30, 0.6 * k),
            const Color(0x00FF6A00),
          ],
          const [0, 0.4, 1],
        );
        c.drawCircle(tip, 24, _lp);
        _lp.shader = null;
        _lp.color = Color.fromRGBO(60, 60, 64, 0.45 * k);
        c.drawCircle(tip + d * 14, 9 + 8 * (1 - k), _lp);
      }
    }
    _damage(c, t, hurt, alive);
  }

  static Path _flame(Offset base, double w, double h) => Path()
    ..moveTo(base.dx - w, base.dy)
    ..quadraticBezierTo(
      base.dx - w * 0.9,
      base.dy - h * 0.5,
      base.dx,
      base.dy - h,
    )
    ..quadraticBezierTo(
      base.dx + w * 0.9,
      base.dy - h * 0.5,
      base.dx + w,
      base.dy,
    )
    ..close();

  static void _flag(Canvas c, Offset top, double len, double t, int kind) {
    final h = len * 0.55;
    _ls
      ..strokeWidth = 1.2
      ..color = const Color(0x55000000);
    final p = Path()..moveTo(top.dx, top.dy + 2);
    final low = <Offset>[];
    const n = 7;
    for (var i = 0; i <= n; i++) {
      final x = i / n;
      final y = math.sin(t * 5 - x * 5 + top.dx * 0.07) * 4.2 * x;
      p.lineTo(top.dx + x * len, top.dy + 2 + y);
      low.add(Offset(top.dx + x * len, top.dy + 2 + h + y));
    }
    for (var i = low.length - 1; i >= 0; i--) {
      p.lineTo(low[i].dx - (i == low.length - 1 ? 7 : 0), low[i].dy);
    }
    p.close();
    final r = p.getBounds();
    _lp.shader = Gradient.linear(
      r.centerLeft,
      r.centerRight,
      kind == 0
          ? const [Color(0xFF111111), Color(0xFF2A2A2E)]
          : const [Color(0xFFD32F2F), Color(0xFF8E1B1B)],
    );
    c.drawPath(p, _lp);
    _lp.shader = null;
    c.drawPath(p, _ls);
    // The mark: a skull for the royal black flag, a gold band otherwise.
    final mid = Offset(top.dx + len * 0.4, top.dy + 2 + h * 0.5);
    if (kind == 0) {
      _lp.color = const Color(0xFFF5F5F5);
      c.drawCircle(mid, 4.4, _lp);
      c.drawRect(
        Rect.fromCenter(center: mid.translate(0, 4.4), width: 5, height: 3),
        _lp,
      );
      _lp.color = const Color(0xFF111111);
      c.drawCircle(mid.translate(-1.6, -0.4), 1, _lp);
      c.drawCircle(mid.translate(1.6, -0.4), 1, _lp);
    } else {
      _lp.color = const Color(0xFFE8B730);
      c.drawRect(
        Rect.fromCenter(center: mid, width: len * 0.5, height: 3),
        _lp,
      );
    }
  }

  /// Cracks, scorch, broken merlons, flames and smoke, growing worse as
  /// the castle is battered; a fallen castle burns.
  static void _damage(Canvas c, double t, double hurt, bool alive) {
    final h = alive ? hurt : 1.0;
    if (h > 0.2) {
      final cracks = [
        [
          const Offset(-120, -92),
          const Offset(-110, -70),
          const Offset(-116, -48),
        ],
        [
          const Offset(40, -98),
          const Offset(48, -80),
          const Offset(42, -60),
          const Offset(50, -40),
        ],
        [
          const Offset(-30, -240),
          const Offset(-24, -200),
          const Offset(-32, -170),
        ],
        [
          const Offset(140, -140),
          const Offset(146, -110),
          const Offset(138, -80),
        ],
      ];
      final n = (cracks.length * ((h - 0.2) / 0.5).clamp(0.0, 1.0)).ceil();
      for (var i = 0; i < n; i++) {
        final p = Path()..moveTo(cracks[i].first.dx, cracks[i].first.dy);
        for (final q in cracks[i].skip(1)) {
          p.lineTo(q.dx, q.dy);
        }
        _ls
          ..strokeWidth = 1.8
          ..color = const Color(0xCC1A1612);
        c.drawPath(p, _ls);
      }
    }
    if (h > 0.35) {
      // Scorch marks.
      for (final s in const [
        Offset(-96, -80),
        Offset(70, -86),
        Offset(0, -190),
        Offset(-150, -110),
      ]) {
        _lp.shader = Gradient.radial(s, 22, const [
          Color(0x88000000),
          Color(0x00000000),
        ]);
        c.drawCircle(s, 22, _lp);
      }
      _lp.shader = null;
    }
    if (h > 0.5) {
      // Broken merlons: rubble where the battlements were.
      for (final (x, y) in const [
        (-108.0, -102.0),
        (20.0, -102.0),
        (88.0, -102.0),
      ]) {
        _lp.color = const Color(0xFF4D4A44);
        c.drawPath(
          Path()
            ..moveTo(x - 7, y + 2)
            ..lineTo(x - 3, y - 6)
            ..lineTo(x + 3, y - 3)
            ..lineTo(x + 8, y + 2)
            ..close(),
          _lp,
        );
        _lp.color = const Color(0xFF8A857A);
        c.drawRect(Rect.fromLTWH(x - 2, y - 1, 4, 3), _lp);
      }
    }
    if (h > 0.55) {
      final n = (burnSpots.length * ((h - 0.55) / 0.45).clamp(0.0, 1.0)).ceil();
      for (var i = 0; i < n; i++) {
        final s = burnSpots[i];
        final fl = 0.5 + 0.5 * math.sin(t * 11 + i * 1.7);
        _lp.shader = Gradient.radial(s, 30, const [
          Color(0x66FF8A1F),
          Color(0x00FF8A1F),
        ]);
        c.drawCircle(s, 30, _lp);
        _lp.shader = null;
        _lp.color = const Color(0xFFE65100);
        c.drawPath(_flame(s, 8 + fl * 2, 20 + fl * 8), _lp);
        _lp.color = const Color(0xFFFFB300);
        c.drawPath(_flame(s, 5 + fl, 13 + fl * 5), _lp);
        _lp.color = const Color(0xFFFFF59D);
        c.drawPath(_flame(s, 2.4, 6 + fl * 2), _lp);
        // Smoke rising and thinning.
        for (var k = 0; k < 4; k++) {
          final ph = (t * 0.45 + k / 4 + i * 0.19) % 1;
          _lp.color = Color.fromRGBO(50, 50, 54, 0.5 * (1 - ph));
          c.drawCircle(
            s.translate(math.sin(ph * 5 + i) * 7 + ph * 12, -22 - ph * 80),
            9 + ph * 20,
            _lp,
          );
        }
      }
    }
  }
}
