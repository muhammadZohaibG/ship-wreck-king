import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'svg_path.dart';

/// Which callout the scene highlights.
enum DockPin { cannons, hull, sails }

/// Camera and highlight state of the dockyard scene. The screen sets the
/// targets; [step] eases the camera toward them every frame.
class DockSceneState {
  /// Where the camera zooms to, in design units (390 x 600 artboard).
  double fx = 224, fy = 394, zoom = 1.16;
  double tfx = 224, tfy = 394, tzoom = 1.16;
  Color accent = const Color(0xFFFFC247);
  DockPin pin = DockPin.cannons;
  bool flash = true;

  /// Seconds since the last upgrade burst, or negative for none.
  double burstAge = -1;

  void focus(double x, double y, double z) {
    tfx = x;
    tfy = y;
    tzoom = z;
  }

  void step(double dt) {
    final k = 1 - math.exp(-dt * 7);
    fx += (tfx - fx) * k;
    fy += (tfy - fy) * k;
    zoom += (tzoom - zoom) * k;
    if (burstAge >= 0) {
      burstAge += dt;
      if (burstAge > 1.1) burstAge = -1;
    }
  }
}

/// Sunset pirate harbour: a galleon moored at a wooden dock, with callout
/// pins on the part being upgraded. Drawn on a 390 x 600 artboard that is
/// scaled to fit above the bottom sheet and extended sideways on wide
/// screens.
class DockyardScenePainter extends CustomPainter {
  DockyardScenePainter({
    required this.time,
    required this.scene,
    required this.sceneBottom,
    this.masts = 3,
    this.gunports = 7,
  }) : super(repaint: time);

  final ValueListenable<double> time;
  final DockSceneState scene;

  /// Screen y where the bottom sheet starts; the ship sits just above it.
  final double sceneBottom;
  final int masts;
  final int gunports;

  static final Map<String, Path> _cache = {};
  static Path _p(String d) => _cache.putIfAbsent(d, () => svgPath(d));

  final Paint _f = Paint()..isAntiAlias = true;
  final Paint _s = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void _fill(Canvas c, String d, Color color) {
    _f
      ..shader = null
      ..color = color;
    c.drawPath(_p(d), _f);
  }

  void _stroke(Canvas c, String d, Color color, double width) {
    _s
      ..color = color
      ..strokeWidth = width;
    c.drawPath(_p(d), _s);
  }

  void _ellipse(
    Canvas c,
    double cx,
    double cy,
    double rx,
    double ry,
    Color col,
  ) {
    _f
      ..shader = null
      ..color = col;
    c.drawOval(
      Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2),
      _f,
    );
  }

  void _circle(Canvas c, double cx, double cy, double r, Color col) {
    _f
      ..shader = null
      ..color = col;
    c.drawCircle(Offset(cx, cy), r, _f);
  }

  void _rect(
    Canvas c,
    double x,
    double y,
    double w,
    double h,
    Color col, [
    double r = 0,
  ]) {
    _f
      ..shader = null
      ..color = col;
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
      _f,
    );
  }

  /// 0 → 1 → 0 over [period] seconds, eased like CSS ease-in-out.
  static double _wave(double t, double period, [double delay = 0]) =>
      (1 - math.cos((t - delay) / period * 2 * math.pi)) / 2;

  static const _seaColors = [
    Color(0xFF62E2D6),
    Color(0xFF1CB8C6),
    Color(0xFF0B7495),
    Color(0xFF073B59),
  ];
  static const _seaStops = [0.0, 0.22, 0.55, 1.0];

  Shader get _seaShader => const LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: _seaColors,
    stops: _seaStops,
  ).createShader(const Rect.fromLTWH(0, 300, 1, 300));

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final w = size.width, h = size.height;
    final s = math.min(w / 390, sceneBottom / 490).clamp(0.5, 3.0);
    final ox = (w - 390 * s) / 2;
    // Extra design units visible on each side and below.
    final ext = ox / s + 2;
    final bottom = math.max(600.0, h / s + 10);

    canvas.save();
    canvas.translate(ox, 0);
    canvas.scale(s);
    canvas.translate(scene.fx, scene.fy);
    canvas.scale(scene.zoom);
    canvas.translate(-scene.fx, -scene.fy);

    _background(canvas, t, ext, bottom);
    _ship(canvas, t);
    _foreground(canvas, t, ext);
    if (scene.flash) _flashes(canvas, t);
    _pins(canvas, t);
    _burst(canvas);
    canvas.restore();
  }

  // ---------------------------------------------------------------- sky, sea

  void _background(Canvas c, double t, double ext, double bottom) {
    final sky = Rect.fromLTRB(-ext, -10, 390 + ext, 302);
    _f
      ..color = Colors.white
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF0B3B5E),
          Color(0xFF2A8DB2),
          Color(0xFFA6DCD6),
          Color(0xFFFFE3AE),
        ],
        stops: [0, 0.45, 0.82, 1],
      ).createShader(sky);
    c.drawRect(sky, _f);
    // Low sun.
    const sun = Offset(300, 262);
    _f.shader = RadialGradient(
      colors: [
        const Color(0xFFFFF6D8),
        const Color(0xFFFFC247).withValues(alpha: 0.55),
        const Color(0xFFFFC247).withValues(alpha: 0),
      ],
      stops: const [0, 0.35, 1],
    ).createShader(Rect.fromCircle(center: sun, radius: 70));
    c.drawCircle(sun, 70, _f);
    _circle(c, 300, 262, 15, const Color(0xFFFFF3C9));
    // Clouds.
    const cloud = Color(0x47FFFFFF);
    _ellipse(c, 80, 190, 46, 9, cloud);
    _ellipse(c, 110, 182, 26, 8, cloud);
    _ellipse(c, 300, 150, 40, 8, cloud);
    _ellipse(c, 330, 143, 22, 7, cloud);
    // Gulls.
    final g = _wave(t, 14);
    c.save();
    c.translate(18 * g, -8 * g);
    const gull = Color(0xFFF5F8FC);
    _stroke(c, 'M60 150 q5 -5 10 0 q5 -5 10 0', gull, 1.6);
    _stroke(c, 'M92 132 q4 -4 8 0 q4 -4 8 0', gull, 1.6);
    _stroke(c, 'M330 176 q5 -5 10 0 q5 -5 10 0', gull, 1.6);
    c.restore();
    // Distant islands.
    _fill(
      c,
      'M0 300 L0 266 L22 254 L46 262 L78 236 L106 256 L134 264 L160 300 Z',
      const Color(0xBF3E8E9A),
    );
    _fill(
      c,
      'M232 300 L254 278 L280 268 L310 242 L338 258 L364 250 L390 262 L390 300 Z',
      const Color(0xCC358595),
    );
    // Sea.
    final sea = Rect.fromLTRB(-ext, 300, 390 + ext, bottom);
    _f
      ..color = Colors.white
      ..shader = _seaShader;
    c.drawRect(sea, _f);
    _rect(c, -ext, 292, 390 + 2 * ext, 14, const Color(0x40FFF1D2));
    // Shore spits with palms.
    _fill(
      c,
      'M-4 302 C18 284 58 280 96 292 L110 302 Z',
      const Color(0xFF1F6B57),
    );
    _fill(c, 'M-4 302 C30 296 70 296 110 302 Z', const Color(0xCCF1D9A6));
    _fill(
      c,
      'M300 302 C320 290 356 286 394 292 L394 302 Z',
      const Color(0xFF23705B),
    );
    const trunk = Color(0xFF5B3A22), leaf = Color(0xFF1E8A5A);
    _stroke(c, 'M40 292 Q42 278 48 268', trunk, 2);
    _stroke(
      c,
      'M48 268 q-10 -2 -16 4 M48 268 q10 -3 16 3 M48 268 q-4 -8 -12 -9 M48 268 q6 -8 14 -7',
      leaf,
      2.4,
    );
    _stroke(c, 'M74 292 Q73 280 78 271', trunk, 2);
    _stroke(
      c,
      'M78 271 q-9 -2 -14 4 M78 271 q9 -3 14 3 M78 271 q-3 -7 -10 -8 M78 271 q5 -7 12 -6',
      leaf,
      2.2,
    );
    _stroke(c, 'M360 292 Q362 280 356 270', trunk, 2);
    _stroke(
      c,
      'M356 270 q-9 -2 -14 4 M356 270 q9 -3 14 3 M356 270 q-3 -7 -10 -8 M356 270 q5 -7 12 -6',
      leaf,
      2.2,
    );
    // Ships on the horizon.
    const far = Color(0x8C0B2B40), far2 = Color(0x800B2B40);
    _fill(c, 'M334 298 L366 298 L361 305 L339 305 Z', far);
    _rect(c, 349, 276, 1.5, 22, far);
    _fill(c, 'M351.5 279 L362 281 L361 295 L351.5 295 Z', far);
    _fill(c, 'M348 281 L339 283 L340 295 L348 295 Z', far);
    _fill(c, 'M8 307 L34 307 L30 313 L12 313 Z', far2);
    _rect(c, 20, 289, 1.3, 18, far2);
    _fill(c, 'M21.5 291 L30 293 L29 304 L21.5 304 Z', far2);
    _fill(c, 'M19.5 293 L12 295 L13 304 L19.5 304 Z', far2);
    // Sun glitter on the water.
    final sh = 0.3 + 0.4 * _wave(t, 3);
    final glit = const Color(0xFFFFE6A0).withValues(alpha: sh);
    _ellipse(c, 300, 308, 26, 2, glit);
    _ellipse(c, 300, 316, 18, 1.6, glit);
    _ellipse(c, 302, 325, 12, 1.4, glit);
    // Drifting ripples, tiled across the whole width.
    final dx = -(t % 7) / 7 * 40;
    final k0 = ((-ext - 60) / 410).floor(), k1 = ((390 + ext) / 410).ceil();
    for (var k = k0; k <= k1; k++) {
      c.save();
      c.translate(dx + k * 410, 0);
      _stroke(c, _ripplesFar, const Color(0x59E9FFFC), 1);
      _stroke(c, _ripplesNear, const Color(0x66E9FFFC), 1.4);
      c.restore();
    }
  }

  static const _ripplesFar =
      'M10 318 q6 -3 12 0 t12 0 M90 326 q6 -3 12 0 t12 0 '
      'M170 314 q6 -3 12 0 t12 0 M250 322 q6 -3 12 0 t12 0 '
      'M330 316 q6 -3 12 0 t12 0 M410 320 q6 -3 12 0 t12 0 '
      'M40 350 q7 -3 14 0 t14 0 M140 344 q7 -3 14 0 t14 0 '
      'M230 356 q7 -3 14 0 t14 0 M320 348 q7 -3 14 0 t14 0 '
      'M420 352 q7 -3 14 0 t14 0';
  static const _ripplesNear =
      'M20 470 q8 -4 16 0 t16 0 M120 462 q8 -4 16 0 t16 0 '
      'M210 476 q8 -4 16 0 t16 0 M300 488 q8 -4 16 0 t16 0 '
      'M400 470 q8 -4 16 0 t16 0 M60 496 q8 -4 16 0 t16 0 '
      'M170 500 q8 -4 16 0 t16 0 M250 456 q8 -4 16 0 t16 0 '
      'M360 500 q8 -4 16 0 t16 0 M420 492 q8 -4 16 0 t16 0';

  // -------------------------------------------------------------------- ship

  bool get _fore => masts >= 3;
  bool get _mizzen => masts >= 2;

  void _ship(Canvas c, double t) {
    final b = _wave(t, 4.2);
    c.save();
    c.translate(0, 6);
    // Bob around the waterline: origin 50% / 85% of the ship.
    const o = Offset(220, 381);
    c.translate(o.dx, o.dy - 4 * b);
    c.rotate((-0.6 + 1.2 * b) * math.pi / 180);
    c.translate(-o.dx, -o.dy);

    // Rigging.
    const rope = Color(0x73E3C79B);
    _stroke(
      c,
      'M200 110 L66 316 M200 110 L336 358 M200 150 L178 362 '
      'M200 150 L222 364',
      rope,
      0.8,
    );
    if (_mizzen) {
      _stroke(
        c,
        'M272 140 L382 328 M272 172 L256 366 M272 172 L290 368',
        rope,
        0.8,
      );
    }
    if (_fore) {
      _stroke(
        c,
        'M120 176 L60 316 M120 200 L104 318 M120 200 L136 320',
        rope,
        0.8,
      );
    }
    // Masts and bowsprit.
    const wood = Color(0xFF4A2C18);
    if (_fore) _stroke(c, 'M120 318 L120 172', wood, 4);
    _stroke(c, 'M200 362 L200 96', wood, 5);
    if (_mizzen) _stroke(c, 'M272 366 L272 136', wood, 5);
    _stroke(c, 'M330 360 L384 326', wood, 4);

    // Sails.
    final sailT = _wave(t, 3.4);
    if (_fore) {
      _sail(c, 'M98 194 Q120 187 142 194 L140 232 Q120 239 100 232 Z', sailT);
      _sail(c, 'M92 244 Q120 236 148 244 L145 296 Q120 304 95 296 Z', sailT);
    }
    _sail(c, 'M166 160 Q200 150 234 160 L231 208 Q200 218 169 208 Z', sailT);
    _sail(c, 'M156 220 Q200 208 244 220 L240 292 Q200 306 160 292 Z', sailT);
    if (_mizzen) _sail(c, 'M276 150 L380 326 L310 328 Z', 0, 0.95);
    if (_mizzen) {
      _sail(c, 'M244 178 Q272 170 300 178 L297 222 Q272 230 247 222 Z', sailT);
      _sail(c, 'M238 232 Q272 222 306 232 L302 290 Q272 300 242 290 Z', sailT);
    }
    const hem = Color(0xBFC99A3B);
    if (_fore) _stroke(c, 'M95 296 Q120 304 145 296', hem, 1.2);
    _stroke(c, 'M160 292 Q200 306 240 292', hem, 1.2);
    if (_mizzen) _stroke(c, 'M242 290 Q272 300 302 290', hem, 1.2);
    const yard = Color(0xFF3A2416);
    if (_fore) _stroke(c, 'M94 191 L146 191 M88 241 L152 241', yard, 3);
    _stroke(c, 'M160 157 L240 157 M150 217 L250 217', yard, 3);
    if (_mizzen) _stroke(c, 'M238 175 L306 175 M232 229 L312 229', yard, 3);

    // Skull and crossbones on the main course.
    const bone = Color(0xFFEEF2F6), ink = Color(0xFF151C27);
    _circle(c, 200, 250, 10, bone);
    _rect(c, 194, 255, 12, 7, bone, 2);
    _circle(c, 196.2, 249.5, 2.8, ink);
    _circle(c, 203.8, 249.5, 2.8, ink);
    _s.strokeCap = StrokeCap.butt;
    _stroke(c, 'M198 260v2M200 260v2M202 260v2', ink, 1);
    _s.strokeCap = StrokeCap.round;
    _stroke(c, 'M186 268 L214 280 M214 268 L186 280', bone, 3.2);
    // Crow's nest and truck.
    _rect(c, 192, 140, 16, 7, wood, 1.5);
    _s.strokeWidth = 0.8;
    _s.color = const Color(0xFFFFC247);
    c.drawRRect(
      RRect.fromLTRBR(192, 140, 208, 147, const Radius.circular(1.5)),
      _s,
    );
    _circle(c, 200, 95, 2.2, const Color(0xFFFFC247));
    _flag(c, t);

    // Hull.
    final hull = _p(
      'M62 352 L120 356 L290 368 L338 358 C332 394 302 426 252 432 '
      'L122 430 C92 428 72 412 66 386 Z',
    );
    _f
      ..color = Colors.white
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF74482A), Color(0xFF4A2B1A), Color(0xFF2E1A10)],
        stops: [0, 0.55, 1],
      ).createShader(hull.getBounds());
    c.drawPath(hull, _f);
    _fill(
      c,
      'M56 312 L130 317 L130 357 L120 356 L62 352 Z',
      const Color(0xFF5A3720),
    );
    _stroke(
      c,
      'M68 370 L330 382 M72 404 L300 414 M58 330 L130 334 '
      'M60 344 L130 347',
      const Color(0x8C24140B),
      1,
    );
    // Stern windows.
    const lamp = Color(0xFFFFD27A);
    _rect(c, 68, 326, 8, 10, lamp, 1.5);
    _rect(c, 84, 327, 8, 10, lamp, 1.5);
    _rect(c, 100, 328, 8, 10, lamp, 1.5);
    // Gold trim.
    const gold = Color(0xFFFFC247);
    _stroke(c, 'M56 312 L130 317', gold, 2);
    _stroke(c, 'M62 352 L120 356 L290 368 L338 358', gold, 2.4);
    _s.strokeCap = StrokeCap.butt;
    _stroke(c, 'M64 362 L120 366 L292 378 L334 370', gold, 1.6);
    _stroke(
      c,
      'M70 394 L120 396 L290 404 L318 398',
      const Color(0xD9FFC247),
      1.1,
    );
    _s.strokeCap = StrokeCap.round;
    // Gun ports.
    final n = gunports.clamp(2, 7);
    final first = (7 - n) ~/ 2;
    for (var i = first; i < first + n; i++) {
      final x = 107.0 + 28 * i, y = 376.0 + 2 * i;
      _rect(c, x, y, 10, 9, const Color(0xFF140B06), 1.5);
      _s
        ..color = const Color(0xFFD9A441)
        ..strokeWidth = 0.9;
      c.drawRRect(
        RRect.fromLTRBR(x, y, x + 10, y + 9, const Radius.circular(1.5)),
        _s,
      );
      _circle(c, x + 5, y + 4.5, 2.6, const Color(0xFF2B2B2B));
      _s
        ..color = const Color(0xFF5A5A5A)
        ..strokeWidth = 0.6;
      c.drawCircle(Offset(x + 5, y + 4.5), 2.6, _s);
    }
    // Anchor.
    _stroke(
      c,
      'M318 372v14M313 384q5 5 10 0M315 375h6',
      const Color(0xFF2B2F36),
      1.8,
    );
    _s.strokeWidth = 1.8;
    c.drawCircle(const Offset(318, 370), 1.8, _s);
    _stroke(c, 'M338 358 q8 -6 6 -14', gold, 2.2);
    // Ship's wheel.
    _stroke(
      c,
      'M112 298v16M104 306h16M106.5 300.5l11 11M117.5 300.5l-11 11',
      gold,
      1.3,
    );
    _s.strokeWidth = 1.3;
    c.drawCircle(const Offset(112, 306), 6, _s);
    // Stern lantern.
    _circle(c, 54, 306, 9, const Color(0x47FFC247));
    _circle(c, 54, 306, 3.2, const Color(0xFFFFE6A0));
    c.restore();
  }

  void _sail(Canvas c, String d, double billow, [double opacity = 1]) {
    final path = _p(d);
    final r = path.getBounds();
    c.save();
    if (billow > 0) {
      c.translate(r.center.dx, r.top);
      c.scale(1 + 0.03 * billow, 1);
      c.translate(-r.center.dx, -r.top);
    }
    _f
      ..color = Colors.white.withValues(alpha: opacity)
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF34425A), Color(0xFF141A24)],
      ).createShader(r);
    c.drawPath(path, _f);
    _f.shader = null;
    _s
      ..color = const Color(0xFF3B4A5E)
      ..strokeWidth = 0.8;
    c.drawPath(path, _s);
    c.restore();
  }

  void _flag(Canvas c, double t) {
    final f = _wave(t, 1.6);
    c.save();
    c.translate(201, 109);
    c.skew(0, math.tan(-6 * f * math.pi / 180));
    c.scale(1 - 0.07 * f, 1);
    c.translate(-201, -109);
    _fill(
      c,
      'M201 98 Q213 94 225 99 T248 100 L248 120 Q237 117 225 121 '
      'T201 120 Z',
      const Color(0xFF0B0F16),
    );
    _circle(c, 222, 106, 3.4, const Color(0xFFF5F8FC));
    _stroke(
      c,
      'M216 114 L228 110 M216 110 L228 114',
      const Color(0xFFF5F8FC),
      1.4,
    );
    c.restore();
  }

  // ----------------------------------------------------- dock and foreground

  void _foreground(Canvas c, double t, double ext) {
    // Cannon smoke drifting from the stern.
    _smoke(c, t, 58, 292, 6, 0);
    _smoke(c, t, 64, 294, 5, 2.5);
    // Water in front of the hull.
    final sb = StringBuffer('M30 420 Q70 413 110 420');
    for (var x = 190.0; ; x += 80) {
      sb.write(' T$x 420');
      if (x >= 390 + ext) {
        sb.write(' L$x 452 L30 452 Z');
        break;
      }
    }
    _f
      ..color = Colors.white
      ..shader = _seaShader;
    c.drawPath(_p(sb.toString()), _f);
    _ellipse(c, 200, 440, 160, 11, const Color(0x4D04243A));
    final sp = 0.25 + 0.6 * _wave(t, 2.2);
    _stroke(
      c,
      'M300 424 q10 -5 22 -1 q9 3 18 -3 M80 428 q10 -4 20 -1 '
      'M180 431 q14 -4 28 0',
      const Color(0xFFF5F8FC).withValues(alpha: sp),
      2,
    );

    // Crane with a hanging crate.
    const post = Color(0xFF5B3A22), dark = Color(0xFF3A2416);
    _rect(c, 17, 232, 7, 190, post);
    _stroke(c, 'M20 238 L72 245', post, 5);
    _s.strokeCap = StrokeCap.butt;
    _stroke(c, 'M21 290 L54 242', post, 3);
    _stroke(c, 'M70 245 L70 290', const Color(0xFFE3C79B), 1.2);
    _s.strokeCap = StrokeCap.round;
    _rect(c, 61, 290, 18, 15, const Color(0xFF8A5A32), 1.5);
    _s
      ..color = dark
      ..strokeWidth = 1.2;
    c.drawRRect(
      RRect.fromLTRBR(61, 290, 79, 305, const Radius.circular(1.5)),
      _s,
    );
    _stroke(c, 'M61 297.5h18', dark, 1);

    // Pier deck, extended to the left edge on wide screens.
    final l = -ext;
    _fill(
      c,
      'M$l 418 L0 418 L86 428 L74 478 L$l 478 Z',
      const Color(0xFF7A4E2B),
    );
    _s.strokeCap = StrokeCap.butt;
    _stroke(
      c,
      'M$l 430 L0 430 L83 439 M$l 442 L0 442 L81 450 '
      'M$l 454 L0 454 L78 461 M$l 466 L0 466 L76 471',
      const Color(0x993B2414),
      1,
    );
    _stroke(c, 'M$l 418 L0 418 L86 428', const Color(0xFFB88352), 1.5);
    _s.strokeCap = StrokeCap.round;
    _rect(c, l, 478, 74 - l, 8, const Color(0xFF4A2E19));
    for (var x = 64.0; x > l - 10; x -= 29) {
      _rect(c, x, 486, 7, 20, dark);
    }
    // Barrels and cannonballs.
    _rect(c, 10, 398, 16, 22, const Color(0xFF8A5A32), 4);
    _s.strokeCap = StrokeCap.butt;
    _stroke(c, 'M10 404h16M10 414h16', dark, 1.6);
    _rect(c, 28, 402, 15, 20, const Color(0xFF7A4E2B), 4);
    _stroke(c, 'M28 408h15M28 417h15', dark, 1.6);
    _s.strokeCap = StrokeCap.round;
    const ball = Color(0xFF1E2328);
    _circle(c, 54, 424, 4, ball);
    _circle(c, 62, 425, 4, ball);
    _circle(c, 58, 418, 4, ball);

    // Rowing boat.
    final b = _wave(t, 3.1);
    c.save();
    c.translate(326, 450);
    c.translate(0, -4 * b);
    c.rotate((-0.6 + 1.2 * b) * math.pi / 180);
    c.translate(-326, -450);
    _fill(
      c,
      'M300 452 L356 452 Q350 465 330 466 L310 466 Q302 462 300 452 Z',
      const Color(0xFF8A5A32),
    );
    _stroke(c, 'M300 452 L356 452', const Color(0xFFFFC247), 1.2);
    _rect(c, 323, 440, 9, 10, const Color(0xFFFF4D57), 2);
    _circle(c, 327.5, 436, 4, const Color(0xFFF2C59A));
    _stroke(c, 'M318 444 L296 468', const Color(0xFFC9A27A), 1.6);
    c.restore();
    _stroke(
      c,
      'M358 462 q8 2 16 0 M362 468 q8 2 16 0',
      const Color(0x80F5F8FC),
      1.2,
    );
  }

  void _smoke(Canvas c, double t, double x, double y, double r, double delay) {
    if (t < delay) return;
    final p = ((t - delay) % 5) / 5;
    final e = 1 - (1 - p) * (1 - p);
    final a = p < 0.2 ? 0.55 * p / 0.2 : 0.55 * (1 - (p - 0.2) / 0.8);
    final sc = 0.6 + 1.1 * e;
    c.save();
    c.translate(x, y + r - 38 * e);
    c.scale(sc);
    _circle(c, 0, -r, r, const Color(0xFFE6EEF2).withValues(alpha: a));
    c.restore();
  }

  // ------------------------------------------------------- highlight effects

  void _flashes(Canvas c, double t) {
    const spots = [Offset(168, 390), Offset(224, 394), Offset(280, 398)];
    for (var i = 0; i < 3; i++) {
      final p = ((t - i * 0.6) % 1.8) / 1.8;
      double a, sc;
      if (p < 0.7) {
        continue;
      } else if (p < 0.78) {
        final k = (p - 0.7) / 0.08;
        a = k;
        sc = 0.4 + 0.75 * k;
      } else {
        final k = (p - 0.78) / 0.22;
        a = 1 - k;
        sc = 1.15 - 0.75 * k;
      }
      final r = 11 * sc;
      _f
        ..color = Colors.white.withValues(alpha: a.clamp(0.0, 1.0))
        ..shader = const RadialGradient(
          colors: [Color(0xFFFFF3C9), Color(0xFFFFC247), Color(0x00FF7828)],
          stops: [0, 0.5, 1],
        ).createShader(Rect.fromCircle(center: spots[i], radius: r));
      c.drawCircle(spots[i], r, _f);
      _f.shader = null;
    }
  }

  void _pins(Canvas c, double t) {
    final pulse = (t % 1.8) / 1.8;
    _pin(
      c,
      DockPin.cannons,
      const Offset(224, 394),
      const Offset(224, 400),
      const Offset(224, 434),
      'CANNONS',
      pulse,
      below: true,
    );
    _pin(
      c,
      DockPin.hull,
      const Offset(110, 410),
      const Offset(110, 416),
      const Offset(110, 446),
      'HULL',
      pulse,
      below: true,
    );
    _pin(
      c,
      DockPin.sails,
      const Offset(272, 268),
      const Offset(278, 268),
      const Offset(304, 268),
      'SAILS',
      pulse,
      below: false,
    );
  }

  void _pin(
    Canvas c,
    DockPin which,
    Offset dot,
    Offset a,
    Offset b,
    String label,
    double pulse, {
    required bool below,
  }) {
    final on = scene.pin == which;
    final acc = scene.accent;
    // Pulsing ring.
    _s
      ..color = Colors.white.withValues(alpha: 0.5 * (1 - pulse))
      ..strokeWidth = 12 * pulse;
    c.drawCircle(dot, 5 + 6 * pulse, _s);
    _s.strokeWidth = 1;
    _circle(c, dot.dx, dot.dy, 5, on ? acc : const Color(0x99F5F8FC));
    _s
      ..color = const Color(0xFFF5F8FC)
      ..strokeWidth = 2;
    c.drawCircle(dot, 4, _s);
    _s
      ..color = on ? acc.withValues(alpha: 0.8) : const Color(0x59F5F8FC)
      ..strokeWidth = 1;
    c.drawLine(a, b, _s);

    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: on ? acc : const Color(0xFFDCE6EF),
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final pw = tp.width + 20, ph = tp.height + 8;
    final rect = below
        ? Rect.fromLTWH(b.dx - pw / 2, b.dy, pw, ph)
        : Rect.fromLTWH(b.dx, b.dy - ph / 2, pw, ph);
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(ph / 2));
    if (on) {
      _f
        ..shader = null
        ..color = acc.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
      c.drawRRect(rr, _f);
      _f.maskFilter = null;
    }
    _f
      ..shader = null
      ..color = const Color(0xC7071827);
    c.drawRRect(rr, _f);
    _s
      ..color = on ? acc : const Color(0x38FFFFFF)
      ..strokeWidth = 1;
    c.drawRRect(rr, _s);
    tp.paint(c, Offset(rect.left + 10, rect.top + 4));
  }

  void _burst(Canvas c) {
    final age = scene.burstAge;
    if (age < 0) return;
    final center = Offset(scene.tfx, scene.tfy);
    void ring(double p, bool glow) {
      if (p <= 0 || p >= 1) return;
      final e = 1 - (1 - p) * (1 - p);
      final a = p < 0.3 ? p / 0.3 : 1 - (p - 0.3) / 0.7;
      final r = 45 * (0.3 + 1.6 * e);
      if (glow) {
        _f
          ..color = Colors.white.withValues(alpha: a)
          ..shader = RadialGradient(
            colors: [
              const Color(0xF2FFF6D8),
              scene.accent.withValues(alpha: 0.55),
              scene.accent.withValues(alpha: 0),
            ],
            stops: const [0, 0.55, 1],
          ).createShader(Rect.fromCircle(center: center, radius: r));
        c.drawCircle(center, r, _f);
        _f.shader = null;
      } else {
        _s
          ..color = scene.accent.withValues(alpha: a)
          ..strokeWidth = 2;
        c.drawCircle(center, r, _s);
      }
    }

    ring(age / 0.9, true);
    ring((age - 0.12) / 0.9, false);
  }

  @override
  bool shouldRepaint(DockyardScenePainter old) =>
      old.sceneBottom != sceneBottom ||
      old.masts != masts ||
      old.gunports != gunports;
}
