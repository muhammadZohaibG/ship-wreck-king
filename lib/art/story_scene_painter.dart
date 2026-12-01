import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/story_data.dart';

/// How one story picture is built from the common parts.
class _Look {
  const _Look({
    required this.skyTop,
    required this.skyLow,
    required this.seaTop,
    required this.seaLow,
    this.sun,
    this.sunColor = const Color(0xFFFFE8A8),
    this.moon = false,
    this.stars = false,
    this.isles = const [],
    this.isleColor = const Color(0xFF14323E),
    this.volcano = false,
    this.ships = const [],
    this.hull = const Color(0xFF1B1410),
    this.sail = const Color(0xFFEFE2C4),
    this.fire = false,
    this.storm = false,
    this.fog = 0,
    this.crown = false,
    this.wreck = false,
    this.figure = false,
  });

  final Color skyTop, skyLow, seaTop, seaLow;

  /// Sun or moon position across the sky (x, height) as 0..1.
  final Offset? sun;
  final Color sunColor;
  final bool moon, stars;

  /// (x, width, height) of far islands, as fractions of the picture.
  final List<(double, double, double)> isles;
  final Color isleColor;
  final bool volcano;

  /// (x, scale) of ships on the water.
  final List<(double, double)> ships;
  final Color hull, sail;
  final bool fire, storm, crown, wreck, figure;
  final double fog;
}

const _looks = <StoryScene, _Look>{
  StoryScene.freeSeas: _Look(
    skyTop: Color(0xFF3A7BC8),
    skyLow: Color(0xFFFFC98A),
    seaTop: Color(0xFF2A8FB5),
    seaLow: Color(0xFF0B3D63),
    sun: Offset(0.7, 0.62),
    isles: [(0.15, 0.22, 0.07), (0.82, 0.3, 0.09)],
    ships: [(0.32, 0.9), (0.62, 0.6)],
    sail: Color(0xFFFFF4DC),
  ),
  StoryScene.armada: _Look(
    skyTop: Color(0xFF110F1C),
    skyLow: Color(0xFF6B2A2E),
    seaTop: Color(0xFF1B2638),
    seaLow: Color(0xFF05080F),
    sun: Offset(0.5, 0.6),
    sunColor: Color(0xFFFF6A3A),
    ships: [(0.18, 0.8), (0.4, 1.0), (0.65, 1.25), (0.88, 0.85)],
    hull: Color(0xFF050407),
    sail: Color(0xFF0B0A12),
    fog: 0.25,
  ),
  StoryScene.burningPort: _Look(
    skyTop: Color(0xFF090611),
    skyLow: Color(0xFF8A2E16),
    seaTop: Color(0xFF3A1A14),
    seaLow: Color(0xFF080508),
    stars: true,
    isles: [(0.5, 0.9, 0.12)],
    isleColor: Color(0xFF070509),
    fire: true,
    ships: [(0.82, 0.8)],
    hull: Color(0xFF050407),
    sail: Color(0xFF0B0A12),
  ),
  StoryScene.wreck: _Look(
    skyTop: Color(0xFF4A5A70),
    skyLow: Color(0xFFD9B58A),
    seaTop: Color(0xFF4B7F90),
    seaLow: Color(0xFF16323E),
    sun: Offset(0.25, 0.64),
    sunColor: Color(0xFFFFE0B0),
    wreck: true,
    fog: 0.18,
  ),
  StoryScene.oldSalt: _Look(
    skyTop: Color(0xFF0A1530),
    skyLow: Color(0xFF30436E),
    seaTop: Color(0xFF14284A),
    seaLow: Color(0xFF050C1A),
    moon: true,
    sun: Offset(0.78, 0.72),
    sunColor: Color(0xFFE8F0FF),
    stars: true,
    ships: [(0.7, 0.55)],
    figure: true,
  ),
  StoryScene.dawn: _Look(
    skyTop: Color(0xFF2B4C8C),
    skyLow: Color(0xFFFFB86B),
    seaTop: Color(0xFF3E8DB0),
    seaLow: Color(0xFF0C3B5E),
    sun: Offset(0.5, 0.58),
    sunColor: Color(0xFFFFE9A0),
    isles: [(0.12, 0.2, 0.06), (0.88, 0.25, 0.08)],
    ships: [(0.5, 1.05)],
    sail: Color(0xFFFFF1D0),
  ),
  StoryScene.title: _Look(
    skyTop: Color(0xFF0B1B3E),
    skyLow: Color(0xFFFF9E5A),
    seaTop: Color(0xFF1F5E85),
    seaLow: Color(0xFF061B30),
    sun: Offset(0.5, 0.5),
    sunColor: Color(0xFFFFD27A),
    stars: true,
    ships: [(0.5, 1.2)],
    crown: true,
  ),
  StoryScene.bay: _Look(
    skyTop: Color(0xFF4CA6E8),
    skyLow: Color(0xFFD8F4F6),
    seaTop: Color(0xFF4FD1D9),
    seaLow: Color(0xFF1C8FB8),
    sun: Offset(0.2, 0.7),
    isles: [(0.7, 0.26, 0.07), (0.9, 0.2, 0.05), (0.35, 0.16, 0.04)],
    ships: [(0.5, 1.0)],
    sail: Color(0xFFFFFFFF),
  ),
  StoryScene.coast: _Look(
    skyTop: Color(0xFF4A86C0),
    skyLow: Color(0xFFF3C08A),
    seaTop: Color(0xFF3DBFC4),
    seaLow: Color(0xFF14607E),
    sun: Offset(0.78, 0.6),
    isles: [(0.2, 0.5, 0.12), (0.7, 0.4, 0.1)],
    isleColor: Color(0xFF2D2A26),
    ships: [(0.45, 0.8), (0.72, 0.7)],
    hull: Color(0xFF2A0E0C),
    sail: Color(0xFFB4252A),
  ),
  StoryScene.storm: _Look(
    skyTop: Color(0xFF0B1118),
    skyLow: Color(0xFF3A4C5C),
    seaTop: Color(0xFF1F4558),
    seaLow: Color(0xFF040A10),
    storm: true,
    ships: [(0.5, 1.15)],
    sail: Color(0xFFCFCABB),
    fog: 0.2,
  ),
  StoryScene.forbidden: _Look(
    skyTop: Color(0xFF1A5C66),
    skyLow: Color(0xFFD7EBC0),
    seaTop: Color(0xFF2FC7A8),
    seaLow: Color(0xFF0E5560),
    sun: Offset(0.3, 0.66),
    isles: [(0.75, 0.5, 0.14), (0.2, 0.3, 0.09)],
    isleColor: Color(0xFF0F3D2C),
    ships: [(0.45, 0.85)],
    fog: 0.3,
  ),
  StoryScene.reefs: _Look(
    skyTop: Color(0xFF3AA8D8),
    skyLow: Color(0xFFFFF0C8),
    seaTop: Color(0xFF5BE3D2),
    seaLow: Color(0xFF0F8FA8),
    sun: Offset(0.6, 0.72),
    isles: [(0.15, 0.2, 0.04), (0.55, 0.25, 0.05), (0.9, 0.2, 0.04)],
    ships: [(0.4, 0.95)],
    sail: Color(0xFFFFFFFF),
  ),
  StoryScene.strait: _Look(
    skyTop: Color(0xFF284A68),
    skyLow: Color(0xFFB8C4BC),
    seaTop: Color(0xFF3FA3A8),
    seaLow: Color(0xFF123F58),
    isles: [(0.04, 0.34, 0.2), (0.96, 0.34, 0.2)],
    isleColor: Color(0xFF1A2A2A),
    ships: [(0.3, 0.7), (0.5, 0.9), (0.7, 0.7)],
    hull: Color(0xFF111418),
    sail: Color(0xFFD2D6D2),
    fog: 0.25,
  ),
  StoryScene.volcano: _Look(
    skyTop: Color(0xFF1A0C0C),
    skyLow: Color(0xFFB8421C),
    seaTop: Color(0xFF3B3434),
    seaLow: Color(0xFF0B0809),
    volcano: true,
    isles: [(0.1, 0.25, 0.07)],
    isleColor: Color(0xFF110C0C),
    ships: [(0.3, 0.9)],
    hull: Color(0xFF0D0807),
    sail: Color(0xFF6A5A54),
    fog: 0.2,
  ),
  StoryScene.kings: _Look(
    skyTop: Color(0xFF1A4E8C),
    skyLow: Color(0xFFFFD98A),
    seaTop: Color(0xFF2E86B0),
    seaLow: Color(0xFF0B3358),
    sun: Offset(0.5, 0.6),
    sunColor: Color(0xFFFFF0B0),
    isles: [(0.5, 0.35, 0.09)],
    ships: [(0.25, 0.8), (0.75, 1.3)],
    hull: Color(0xFF0C0A12),
    sail: Color(0xFF16121E),
  ),
  StoryScene.crown: _Look(
    skyTop: Color(0xFF1E3A8A),
    skyLow: Color(0xFFFFCB6B),
    seaTop: Color(0xFF3A9AC2),
    seaLow: Color(0xFF0D3C66),
    sun: Offset(0.5, 0.56),
    sunColor: Color(0xFFFFF4C0),
    ships: [(0.5, 1.3)],
    sail: Color(0xFFFFF4DC),
    crown: true,
  ),
};

/// A painted, gently moving picture for one page of the story.
class StoryScenePainter extends CustomPainter {
  StoryScenePainter(this.scene, this.t);

  final StoryScene scene;

  /// Seconds, for the waves and flames.
  final double t;

  static final Paint _p = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final look = _looks[scene]!;
    final w = size.width, h = size.height;
    final horizon = h * 0.6;
    final sky = Rect.fromLTWH(0, 0, w, horizon);

    // Sky.
    _p.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [look.skyTop, look.skyLow],
    ).createShader(sky);
    canvas.drawRect(sky, _p);
    _p.shader = null;

    if (look.stars) {
      final r = math.Random(5);
      for (var i = 0; i < 70; i++) {
        final tw = 0.5 + 0.5 * math.sin(t * 2 + i);
        _p.color = Colors.white.withValues(alpha: 0.25 + 0.5 * tw);
        canvas.drawCircle(
          Offset(r.nextDouble() * w, r.nextDouble() * horizon * 0.8),
          0.7 + r.nextDouble() * 1.2,
          _p,
        );
      }
    }
    if (look.storm) _clouds(canvas, w, horizon);
    if (look.sun != null) _sun(canvas, look, w, h, horizon);
    if (look.volcano) _volcano(canvas, w, horizon);
    for (final (x, wd, ht) in look.isles) {
      _isle(canvas, look.isleColor, x * w, horizon, wd * w, ht * h);
    }
    if (look.fire) _burningPort(canvas, w, horizon);

    // Sea.
    final sea = Rect.fromLTWH(0, horizon, w, h - horizon);
    _p.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [look.seaTop, look.seaLow],
    ).createShader(sea);
    canvas.drawRect(sea, _p);
    _p.shader = null;
    if (look.sun != null) _glitter(canvas, look, w, h, horizon);
    _waves(canvas, look, w, h, horizon);

    if (look.wreck) _wreck(canvas, w, h, horizon);
    for (final (x, s) in look.ships) {
      final bob = math.sin(t * 1.3 + x * 9) * 4 * s;
      _ship(
        canvas,
        Offset(x * w, horizon + h * 0.07 * s + bob),
        h * 0.0016 * s,
        look,
        sinking: false,
      );
    }
    if (look.crown) _crown(canvas, w, h);
    if (look.figure) _figure(canvas, w, h);
    if (look.storm) _rainAndLightning(canvas, w, h);

    if (look.fog > 0) {
      final fog = Rect.fromLTWH(0, horizon - h * 0.12, w, h * 0.3);
      _p.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          look.skyLow.withValues(alpha: 0),
          look.skyLow.withValues(alpha: look.fog),
          look.skyLow.withValues(alpha: 0),
        ],
      ).createShader(fog);
      canvas.drawRect(fog, _p);
      _p.shader = null;
    }
    // Darkened corners keep the eye in the middle and the text readable.
    _p.shader = RadialGradient(
      radius: 0.95,
      colors: [Colors.transparent, Colors.black.withValues(alpha: 0.55)],
      stops: const [0.55, 1],
    ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, _p);
    _p.shader = null;
  }

  void _sun(Canvas c, _Look l, double w, double h, double horizon) {
    final o = Offset(l.sun!.dx * w, l.sun!.dy * horizon);
    final r = h * (l.moon ? 0.05 : 0.07);
    _p.shader = RadialGradient(
      colors: [
        l.sunColor.withValues(alpha: 0.65),
        l.sunColor.withValues(alpha: 0),
      ],
    ).createShader(Rect.fromCircle(center: o, radius: r * 5));
    c.drawCircle(o, r * 5, _p);
    _p.shader = null;
    _p.color = l.sunColor;
    c.drawCircle(o, r, _p);
    if (l.moon) {
      _p.color = l.skyTop.withValues(alpha: 0.85);
      c.drawCircle(o.translate(r * 0.4, -r * 0.2), r * 0.85, _p);
    }
  }

  void _glitter(Canvas c, _Look l, double w, double h, double horizon) {
    final x = l.sun!.dx * w;
    for (var i = 0; i < 18; i++) {
      final f = i / 18;
      final y = horizon + f * (h - horizon) * 0.8;
      final half =
          (10 + f * w * 0.12) * (0.6 + 0.4 * math.sin(t * 2 + i * 1.7));
      _p.color = l.sunColor.withValues(alpha: 0.5 * (1 - f));
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, y), width: half * 2, height: 3),
          const Radius.circular(2),
        ),
        _p,
      );
    }
  }

  void _waves(Canvas c, _Look l, double w, double h, double horizon) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var row = 0; row < 9; row++) {
      final f = (row + 1) / 9;
      final y = horizon + f * f * (h - horizon);
      final amp = 2 + f * 9;
      line
        ..strokeWidth = 1 + f * 2
        ..color = Colors.white.withValues(alpha: 0.05 + 0.12 * f);
      final path = Path()..moveTo(0, y);
      for (var x = 0.0; x <= w; x += 12) {
        path.lineTo(
          x,
          y + math.sin(x * 0.02 / (0.4 + f) + t * (0.8 + f) + row) * amp,
        );
      }
      c.drawPath(path, line);
    }
  }

  void _clouds(Canvas c, double w, double horizon) {
    final r = math.Random(3);
    for (var i = 0; i < 14; i++) {
      final x =
          (r.nextDouble() * w * 1.4 + t * 8 * (0.4 + r.nextDouble())) %
              (w * 1.4) -
          w * 0.2;
      final y = r.nextDouble() * horizon * 0.8;
      final s = 60 + r.nextDouble() * 110;
      _p.color = Color.fromRGBO(18, 26, 36, 0.35 + r.nextDouble() * 0.3);
      c.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: s * 2.4, height: s * 0.8),
        _p,
      );
    }
  }

  void _isle(
    Canvas c,
    Color col,
    double x,
    double horizon,
    double wd,
    double ht,
  ) {
    _p.color = col;
    final path = Path()
      ..moveTo(x - wd / 2, horizon)
      ..quadraticBezierTo(x - wd * 0.25, horizon - ht * 1.1, x, horizon - ht)
      ..quadraticBezierTo(
        x + wd * 0.28,
        horizon - ht * 0.95,
        x + wd / 2,
        horizon,
      )
      ..close();
    c.drawPath(path, _p);
  }

  void _volcano(Canvas c, double w, double horizon) {
    final x = w * 0.68, top = horizon * 0.34;
    _p.color = const Color(0xFF0E0807);
    c.drawPath(
      Path()
        ..moveTo(x - w * 0.36, horizon)
        ..lineTo(x - w * 0.05, top)
        ..lineTo(x + w * 0.05, top)
        ..lineTo(x + w * 0.4, horizon)
        ..close(),
      _p,
    );
    // Lava glowing from the crater and running down.
    _p.shader = RadialGradient(
      colors: const [Color(0xFFFFB13B), Color(0x00FF5A1A)],
    ).createShader(Rect.fromCircle(center: Offset(x, top), radius: w * 0.22));
    c.drawCircle(Offset(x, top), w * 0.22, _p);
    _p.shader = null;
    _p.color = const Color(0xFFFF6A1F);
    c.drawPath(
      Path()
        ..moveTo(x - w * 0.03, top + 2)
        ..lineTo(x - w * 0.09, horizon * 0.8)
        ..lineTo(x - w * 0.05, horizon * 0.8)
        ..lineTo(x + w * 0.01, top + 8)
        ..close(),
      _p,
    );
    // Smoke rising.
    for (var i = 0; i < 8; i++) {
      final f = ((t * 0.12 + i / 8) % 1.0);
      _p.color = Color.fromRGBO(40, 30, 30, 0.5 * (1 - f));
      c.drawCircle(
        Offset(x + math.sin(i + t * 0.3) * 20 * f, top - f * horizon * 0.5),
        18 + f * 60,
        _p,
      );
    }
  }

  void _burningPort(Canvas c, double w, double horizon) {
    // Fort and houses, black against the flames.
    _p.color = const Color(0xFF060407);
    for (var i = 0; i < 7; i++) {
      final x = w * (0.18 + i * 0.1);
      final hh = 22.0 + (i * 17 % 30);
      c.drawRect(Rect.fromLTWH(x, horizon - hh, w * 0.07, hh), _p);
      c.drawPath(
        Path()
          ..moveTo(x - 4, horizon - hh)
          ..lineTo(x + w * 0.035, horizon - hh - 16)
          ..lineTo(x + w * 0.07 + 4, horizon - hh)
          ..close(),
        _p,
      );
    }
    for (var i = 0; i < 7; i++) {
      final x = w * (0.2 + i * 0.1) + 12;
      final fl = 0.7 + 0.3 * math.sin(t * 9 + i * 2.3);
      final base = Offset(x, horizon - 20);
      _p.shader = RadialGradient(
        colors: const [Color(0xCCFFC247), Color(0x66FF5A1A), Color(0x00FF3A00)],
        stops: const [0, 0.4, 1],
      ).createShader(Rect.fromCircle(center: base, radius: 70 * fl));
      c.drawCircle(base, 70 * fl, _p);
      _p.shader = null;
      _p.color = Color.fromRGBO(255, 190 + (i * 9 % 50), 70, 0.9);
      c.drawPath(
        Path()
          ..moveTo(x - 9, horizon - 12)
          ..quadraticBezierTo(x - 6, horizon - 40 * fl, x, horizon - 58 * fl)
          ..quadraticBezierTo(x + 7, horizon - 36 * fl, x + 9, horizon - 12)
          ..close(),
        _p,
      );
    }
  }

  /// A sailing ship in silhouette, [s] pixels per unit, standing on [at].
  void _ship(Canvas c, Offset at, double s, _Look l, {required bool sinking}) {
    c.save();
    c.translate(at.dx, at.dy);
    c.scale(s);
    _p.color = l.hull;
    // Hull.
    c.drawPath(
      Path()
        ..moveTo(-34, -6)
        ..lineTo(36, -6)
        ..quadraticBezierTo(30, 10, 14, 12)
        ..lineTo(-22, 12)
        ..quadraticBezierTo(-32, 8, -34, -6)
        ..close(),
      _p,
    );
    // Masts.
    c.drawRect(const Rect.fromLTWH(-1.5, -62, 3, 58), _p);
    c.drawRect(const Rect.fromLTWH(-20, -48, 2.5, 44), _p);
    c.drawRect(const Rect.fromLTWH(15, -44, 2.5, 40), _p);
    // Sails, billowing a little.
    final puff = math.sin(t * 1.5) * 1.5;
    _p.color = l.sail;
    c.drawPath(
      Path()
        ..moveTo(-12, -58)
        ..quadraticBezierTo(-16 - puff, -35, -12, -14)
        ..lineTo(12, -14)
        ..quadraticBezierTo(16 + puff, -35, 12, -58)
        ..close(),
      _p,
    );
    c.drawPath(
      Path()
        ..moveTo(-30, -44)
        ..quadraticBezierTo(-33, -28, -30, -12)
        ..lineTo(-10, -12)
        ..quadraticBezierTo(-8, -28, -10, -44)
        ..close(),
      _p,
    );
    c.drawPath(
      Path()
        ..moveTo(10, -40)
        ..quadraticBezierTo(8, -26, 10, -12)
        ..lineTo(32, -12)
        ..quadraticBezierTo(35, -26, 32, -40)
        ..close(),
      _p,
    );
    _p.color = l.hull;
    c.drawPath(
      Path()
        ..moveTo(1, -62)
        ..lineTo(14, -57)
        ..lineTo(1, -52)
        ..close(),
      _p,
    );
    c.restore();
  }

  void _wreck(Canvas c, double w, double h, double horizon) {
    c.save();
    c.translate(w * 0.55, horizon + h * 0.1);
    c.rotate(-0.22);
    final s = h * 0.0019;
    c.scale(s);
    _p.color = const Color(0xFF1B120C);
    // Broken hull, half sunk, with ribs standing out of it.
    c.drawPath(
      Path()
        ..moveTo(-60, -4)
        ..lineTo(50, -12)
        ..quadraticBezierTo(44, 14, 20, 18)
        ..lineTo(-40, 18)
        ..quadraticBezierTo(-58, 12, -60, -4)
        ..close(),
      _p,
    );
    for (var i = 0; i < 6; i++) {
      c.drawRect(Rect.fromLTWH(-48.0 + i * 16, -28 - (i % 3) * 7, 3, 28), _p);
    }
    // A snapped mast with a torn flag.
    c.save();
    c.rotate(0.35);
    c.drawRect(const Rect.fromLTWH(-2, -70, 4, 70), _p);
    c.restore();
    _p.color = const Color(0xFF5E1D1D);
    c.drawPath(
      Path()
        ..moveTo(-20, -62)
        ..lineTo(-4, -58 + math.sin(t * 2) * 2)
        ..lineTo(-12, -52)
        ..lineTo(-4, -46)
        ..lineTo(-22, -48)
        ..close(),
      _p,
    );
    c.restore();
  }

  void _crown(Canvas c, double w, double h) {
    final o = Offset(w * 0.5, h * 0.2 + math.sin(t * 1.2) * 5);
    final s = w * 0.0022;
    c.save();
    c.translate(o.dx, o.dy);
    c.scale(s);
    _p.shader = RadialGradient(
      colors: const [Color(0x88FFE08A), Color(0x00FFE08A)],
    ).createShader(Rect.fromCircle(center: Offset.zero, radius: 160));
    c.drawCircle(Offset.zero, 160, _p);
    _p.shader = null;
    final crown = Path()
      ..moveTo(-60, 30)
      ..lineTo(-70, -30)
      ..lineTo(-35, 0)
      ..lineTo(0, -48)
      ..lineTo(35, 0)
      ..lineTo(70, -30)
      ..lineTo(60, 30)
      ..close();
    _p.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFFFE9A0), Color(0xFFE29A1E)],
    ).createShader(const Rect.fromLTRB(-70, -48, 70, 30));
    c.drawPath(crown, _p);
    _p.shader = null;
    _p.color = const Color(0xFFD7263D);
    for (final x in const [-70.0, 0.0, 70.0]) {
      c.drawCircle(Offset(x, x == 0 ? -48 : -30), 7, _p);
    }
    c.restore();
  }

  /// A bearded old pirate with a tricorn hat, holding a lantern.
  void _figure(Canvas c, double w, double h) {
    c.save();
    c.translate(w * 0.2, h * 0.76);
    final s = h * 0.0017;
    c.scale(s);
    final dark = Paint()..color = const Color(0xFF05070D);
    // Lantern light on him from the right.
    _p.shader = RadialGradient(
      colors: const [Color(0x66FFC96B), Color(0x00FFC96B)],
    ).createShader(Rect.fromCircle(center: const Offset(70, 20), radius: 130));
    c.drawCircle(const Offset(70, 20), 130, _p);
    _p.shader = null;
    // Coat and body.
    c.drawPath(
      Path()
        ..moveTo(-55, 140)
        ..quadraticBezierTo(-60, 20, -30, 0)
        ..lineTo(30, 0)
        ..quadraticBezierTo(60, 20, 55, 140)
        ..close(),
      dark,
    );
    // Head, beard and hat.
    c.drawCircle(const Offset(0, -22), 26, dark);
    c.drawPath(
      Path()
        ..moveTo(-24, -14)
        ..quadraticBezierTo(0, 50, 24, -14)
        ..close(),
      dark,
    );
    c.drawPath(
      Path()
        ..moveTo(-52, -34)
        ..lineTo(0, -78)
        ..lineTo(52, -34)
        ..quadraticBezierTo(0, -22, -52, -34)
        ..close(),
      dark,
    );
    // Lantern.
    c.drawLine(
      const Offset(40, 30),
      const Offset(70, 14),
      Paint()
        ..color = const Color(0xFF05070D)
        ..strokeWidth = 5,
    );
    _p.color = const Color(0xFFFFD27A);
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(60, 14, 22, 28),
        const Radius.circular(5),
      ),
      _p,
    );
    c.restore();
  }

  void _rainAndLightning(Canvas c, double w, double h) {
    final r = math.Random(8);
    final rain = Paint()
      ..color = const Color(0x55BFD4E4)
      ..strokeWidth = 1.2;
    for (var i = 0; i < 90; i++) {
      final x = (r.nextDouble() * w + t * 60) % w;
      final y = (r.nextDouble() * h + t * 520) % h;
      c.drawLine(Offset(x, y), Offset(x - 5, y + 18), rain);
    }
    // A bolt every few seconds.
    final cycle = t % 4.2;
    if (cycle < 0.35) {
      final f = 1 - cycle / 0.35;
      _p.color = Colors.white.withValues(alpha: 0.25 * f);
      c.drawRect(Offset.zero & Size(w, h), _p);
      final bolt = Paint()
        ..color = Colors.white.withValues(alpha: f)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeJoin = StrokeJoin.round;
      var p = Offset(w * (0.25 + (t ~/ 4.2 % 3) * 0.22), 0);
      final path = Path()..moveTo(p.dx, p.dy);
      final rr = math.Random((t ~/ 4.2).toInt());
      while (p.dy < h * 0.58) {
        p = Offset(
          p.dx + (rr.nextDouble() - 0.5) * 50,
          p.dy + 26 + rr.nextDouble() * 24,
        );
        path.lineTo(p.dx, p.dy);
      }
      c.drawPath(path, bolt);
    }
  }

  @override
  bool shouldRepaint(StoryScenePainter old) => old.t != t || old.scene != scene;
}
