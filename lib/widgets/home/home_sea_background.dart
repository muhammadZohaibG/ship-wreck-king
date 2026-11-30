import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../art/side_ship_painter.dart';
import '../ui/game_style.dart';

/// Moonlit pirate sea behind the home screen: night sky, distant islands
/// and ships on the horizon, layered waves with cyan reflections, mist,
/// drifting motes and a galleon sailing across the lower part.
///
/// Repaints at most 30 times a second, and only while visible.
class HomeSeaBackground extends StatefulWidget {
  const HomeSeaBackground({super.key, this.child});

  final Widget? child;

  @override
  State<HomeSeaBackground> createState() => _HomeSeaBackgroundState();
}

class _HomeSeaBackgroundState extends State<HomeSeaBackground>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _time = ValueNotifier(0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) {
      final t = d.inMicroseconds / 1e6;
      if (t - _time.value >= 1 / 30) _time.value = t;
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(child: CustomPaint(painter: HomeSeaPainter(_time))),
        ?widget.child,
      ],
    );
  }
}

class HomeSeaPainter extends CustomPainter {
  HomeSeaPainter(this.time) : super(repaint: time);

  final ValueNotifier<double> time;

  /// Horizon height as a fraction of the screen.
  static const double horizon = 0.40;

  final Paint _p = Paint();

  static double _hash(int i) {
    final h = (i * 2654435761) & 0xffffffff;
    return (h % 10000) / 10000;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final w = size.width, h = size.height;
    final hy = h * horizon;

    _sky(canvas, w, hy, t);
    _horizonSilhouettes(canvas, w, hy, t);
    _sea(canvas, w, h, hy, t);
    _galleon(canvas, w, h, t);
    _particles(canvas, w, h, t);

    // Vignette keeps the edges dark and the UI readable.
    final rect = Offset.zero & size;
    _p.shader = RadialGradient(
      center: const Alignment(0, -0.1),
      radius: 1.05,
      colors: [Colors.transparent, GameColors.navy.withValues(alpha: 0.65)],
      stops: const [0.55, 1],
    ).createShader(rect);
    canvas.drawRect(rect, _p);
    _p.shader = null;
  }

  void _sky(Canvas canvas, double w, double hy, double t) {
    final sky = Rect.fromLTWH(0, 0, w, hy + 2);
    _p.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [GameColors.navy, GameColors.midnight, Color(0xFF0F4A64)],
      stops: [0, 0.55, 1],
    ).createShader(sky);
    canvas.drawRect(sky, _p);
    _p.shader = null;

    // Stars, twinkling.
    for (var i = 0; i < 46; i++) {
      final x = _hash(i) * w, y = _hash(i + 97) * hy * 0.8;
      final tw = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(t * 1.4 + i * 1.7));
      _p.color = GameColors.white.withValues(alpha: 0.5 * tw);
      canvas.drawCircle(Offset(x, y), 0.6 + _hash(i + 31) * 1.1, _p);
    }

    // Moon with a soft halo.
    final moon = Offset(w * 0.88, hy * 0.5);
    final mr = w * 0.065;
    _p.shader = RadialGradient(
      colors: [
        GameColors.goldLight.withValues(alpha: 0.30),
        GameColors.cyan.withValues(alpha: 0.06),
        Colors.transparent,
      ],
      stops: const [0, 0.45, 1],
    ).createShader(Rect.fromCircle(center: moon, radius: mr * 5));
    canvas.drawCircle(moon, mr * 5, _p);
    _p.shader = null;
    _p.color = const Color(0xFFFFF4D6);
    canvas.drawCircle(moon, mr, _p);
    _p.color = const Color(0x22B08A4A);
    canvas.drawCircle(moon.translate(-mr * 0.3, -mr * 0.2), mr * 0.22, _p);
    canvas.drawCircle(moon.translate(mr * 0.35, mr * 0.3), mr * 0.15, _p);

    // Drifting clouds.
    for (var i = 0; i < 5; i++) {
      final cw = w * (0.45 + _hash(i + 7) * 0.4);
      final x = ((_hash(i + 3) * w + t * (4 + i * 1.5)) % (w + cw)) - cw / 2;
      final y = hy * (0.18 + _hash(i + 11) * 0.55);
      _p.color = const Color(0xFF0A2336).withValues(alpha: 0.55);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: cw, height: cw * 0.16),
        _p,
      );
      _p.color = GameColors.cyan.withValues(alpha: 0.05);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, y - cw * 0.03),
          width: cw * 0.8,
          height: cw * 0.06,
        ),
        _p,
      );
    }
  }

  void _horizonSilhouettes(Canvas canvas, double w, double hy, double t) {
    const dark = Color(0xFF041420);
    _p.color = dark;
    // Islands and rocks.
    for (final (cx, iw, ih) in [
      (0.12, 0.34, 0.07),
      (0.46, 0.14, 0.03),
      (0.92, 0.26, 0.05),
    ]) {
      final x = w * cx, half = w * iw / 2, top = hy - hy * ih;
      final path = Path()..moveTo(x - half, hy);
      path.quadraticBezierTo(x - half * 0.4, top, x, top + hy * 0.01);
      path.quadraticBezierTo(x + half * 0.5, top - hy * 0.015, x + half, hy);
      path.close();
      canvas.drawPath(path, _p);
    }
    // A palm on the large island.
    final palm = Offset(w * 0.1, hy - hy * 0.065);
    final trunk = Paint()
      ..color = dark
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke;
    canvas.drawLine(palm, palm.translate(w * 0.012, -hy * 0.1), trunk);
    final crown = palm.translate(w * 0.012, -hy * 0.1);
    for (final a in [-2.6, -2.0, -1.2, -0.5, 0.2]) {
      canvas.drawLine(
        crown,
        crown + Offset(math.cos(a), math.sin(a) * 0.6 + 0.25) * w * 0.035,
        trunk,
      );
    }
    // Distant ships, drifting slowly.
    for (var i = 0; i < 2; i++) {
      final x = (w * (0.3 + i * 0.38) + t * (3 + i * 2)) % (w * 1.2) - w * 0.1;
      final s = w * (0.045 - i * 0.012);
      final bob = math.sin(t * 1.2 + i) * 1.2;
      final base = hy + bob;
      final hull = Path()
        ..moveTo(x - s, base - s * 0.25)
        ..lineTo(x + s, base - s * 0.25)
        ..lineTo(x + s * 0.7, base)
        ..lineTo(x - s * 0.75, base)
        ..close();
      canvas.drawPath(hull, _p);
      for (final (mx, mh) in [(-0.35, 1.2), (0.3, 1.0)]) {
        final mxPos = x + s * mx;
        canvas.drawPath(
          Path()
            ..moveTo(mxPos, base - s * 0.3)
            ..lineTo(mxPos, base - s * (0.3 + mh))
            ..lineTo(mxPos + s * 0.42, base - s * 0.45)
            ..close(),
          _p,
        );
      }
    }
  }

  void _sea(Canvas canvas, double w, double h, double hy, double t) {
    final sea = Rect.fromLTWH(0, hy, w, h - hy);
    _p.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF0D4A62), Color(0xFF083149), GameColors.navy],
      stops: [0, 0.4, 1],
    ).createShader(sea);
    canvas.drawRect(sea, _p);
    _p.shader = null;

    // Horizon mist.
    final mist = Rect.fromLTWH(0, hy - h * 0.05, w, h * 0.1);
    _p.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Colors.transparent,
        GameColors.cyan.withValues(alpha: 0.12),
        Colors.transparent,
      ],
    ).createShader(mist);
    canvas.drawRect(mist, _p);
    _p.shader = null;

    // Moonlight path on the water.
    final mx = w * 0.78;
    for (var i = 0; i < 18; i++) {
      final y = hy + (i + 1) * (h - hy) * 0.035;
      final spread = 6 + i * 3.5;
      final shimmer = 0.5 + 0.5 * math.sin(t * 2.2 + i * 1.3);
      _p.color = GameColors.goldLight.withValues(
        alpha: (0.28 - i * 0.013).clamp(0.0, 1.0) * shimmer,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(mx + math.sin(t + i) * 4, y),
            width: spread * (0.6 + shimmer * 0.6),
            height: 2,
          ),
          const Radius.circular(1),
        ),
        _p,
      );
    }

    // Layered waves: each band a slow sine with a glowing cyan crest.
    final crest = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var band = 0; band < 6; band++) {
      final f = band / 5;
      final y0 = hy + (h - hy) * (0.08 + f * 0.86);
      final amp = 2 + f * 7;
      final len = 60 + f * 120;
      final speed = 0.25 + f * 0.5;
      final path = Path()..moveTo(0, y0);
      for (var x = 0.0; x <= w + 8; x += 8) {
        path.lineTo(
          x,
          y0 + math.sin(x / len * math.pi * 2 + t * speed + band) * amp,
        );
      }
      final body = Path.from(path)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      _p.color = Color.lerp(
        const Color(0xFF0B3F57),
        GameColors.navy,
        f,
      )!.withValues(alpha: 0.55);
      canvas.drawPath(body, _p);
      crest
        ..strokeWidth = 1 + f * 1.4
        ..color = GameColors.cyan.withValues(alpha: 0.10 + 0.14 * (1 - f));
      canvas.drawPath(path, crest);
    }
  }

  void _galleon(Canvas canvas, double w, double h, double t) {
    // Crosses the lower screen left to right every 46 s.
    const period = 46.0;
    // Sized so masts stay below the footer (the hull is ~1.35x as tall
    // as it is long, flag included).
    final shipW = math.min(w * 0.27, h * 0.09);
    final u = (t % period) / period;
    final x = -shipW + u * (w + shipW * 2);
    final y = h * 0.982 + math.sin(t * 1.3) * 2;
    final roll = math.sin(t * 1.1) * 0.035;

    // Curved foam wake trailing behind.
    final foam = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var k = 0; k < 2; k++) {
      final path = Path()..moveTo(x - shipW * 0.38, y + shipW * 0.03);
      for (var i = 1; i <= 24; i++) {
        final px = x - shipW * 0.38 - i * shipW * 0.06;
        final spread = i * 1.4 * (k == 0 ? 1 : -0.6);
        path.lineTo(
          px,
          y + shipW * 0.03 + spread + math.sin(i * 0.5 - t * 3) * 1.5,
        );
      }
      foam
        ..strokeWidth = k == 0 ? 3 : 2
        ..color = GameColors.white.withValues(alpha: k == 0 ? 0.35 : 0.22);
      canvas.drawPath(path, foam);
    }

    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(roll);
    SideShipPainter.paint(
      canvas,
      width: shipW,
      time: t,
      hull: const Color(0xFF5B3220),
      hullDark: const Color(0xFF2E170C),
      sail: const Color(0xFFE9DDBD),
      trim: GameColors.gold,
      flag: const Color(0xFF111111),
    );
    canvas.restore();

    // Water washing over the lower hull, fading into the sea.
    final top = y + shipW * 0.05, bottom = y + shipW * 0.2;
    final water = Path()..moveTo(x - shipW * 0.6, top);
    for (var dx = -0.6; dx <= 0.6; dx += 0.05) {
      water.lineTo(x + shipW * dx, top + math.sin(dx * 12 + t * 2) * 2);
    }
    water
      ..lineTo(x + shipW * 0.6, bottom)
      ..lineTo(x - shipW * 0.6, bottom)
      ..close();
    _p.shader =
        LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF0A3550).withValues(alpha: 0.95),
            const Color(0xFF0A3550).withValues(alpha: 0),
          ],
        ).createShader(
          Rect.fromLTRB(x - shipW * 0.6, top, x + shipW * 0.6, bottom),
        );
    canvas.drawPath(water, _p);
    _p.shader = null;
    // Foam where the bow cuts the water.
    _p.color = GameColors.white.withValues(alpha: 0.35);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(x + shipW * 0.36, top + 1),
        width: shipW * 0.14,
        height: 4,
      ),
      _p,
    );
  }

  void _particles(Canvas canvas, double w, double h, double t) {
    for (var i = 0; i < 26; i++) {
      final speed = 6 + _hash(i + 51) * 10;
      final x = _hash(i + 5) * w + math.sin(t * 0.5 + i) * 10;
      final y = h - ((_hash(i + 17) * h + t * speed) % h);
      final a = 0.10 + 0.25 * _hash(i + 23);
      _p.color = (i.isEven ? GameColors.cyan : GameColors.white).withValues(
        alpha: a,
      );
      canvas.drawCircle(Offset(x, y), 0.8 + _hash(i + 41) * 1.6, _p);
    }
  }

  @override
  bool shouldRepaint(HomeSeaPainter old) => false;
}
