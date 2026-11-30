import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'game_style.dart';

/// Deep-ocean backdrop for menu screens: a navy-to-ocean gradient, soft
/// light shafts from the surface, slow wave bands and drifting motes.
/// Repaints at most 20 times a second.
class GameBackground extends StatefulWidget {
  const GameBackground({super.key, this.child, this.tint});

  final Widget? child;

  /// Optional accent mixed into the lower gradient (per-screen mood).
  final Color? tint;

  @override
  State<GameBackground> createState() => _GameBackgroundState();
}

class _GameBackgroundState extends State<GameBackground>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _time = ValueNotifier(0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) {
      final t = d.inMicroseconds / 1e6;
      if (t - _time.value >= 1 / 20) _time.value = t;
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
        RepaintBoundary(
          child: CustomPaint(painter: _DeepSeaPainter(_time, widget.tint)),
        ),
        ?widget.child,
      ],
    );
  }
}

class _DeepSeaPainter extends CustomPainter {
  _DeepSeaPainter(this.time, this.tint) : super(repaint: time);

  final ValueNotifier<double> time;
  final Color? tint;
  final Paint _p = Paint();

  static double _hash(int i) => ((i * 2654435761) & 0xffff) / 0xffff;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    final low = tint == null
        ? GameColors.midnight
        : Color.lerp(GameColors.midnight, tint, 0.35)!;
    _p.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [GameColors.navy, const Color(0xFF0A2A40), low],
      stops: const [0, 0.55, 1],
    ).createShader(rect);
    canvas.drawRect(rect, _p);
    _p.shader = null;

    // Light shafts from the surface, swaying slowly.
    for (var i = 0; i < 4; i++) {
      final x = w * (0.15 + i * 0.26) + math.sin(t * 0.25 + i) * w * 0.04;
      final path = Path()
        ..moveTo(x - w * 0.05, 0)
        ..lineTo(x + w * 0.05, 0)
        ..lineTo(x + w * 0.16, h * 0.75)
        ..lineTo(x - w * 0.02, h * 0.75)
        ..close();
      _p.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [GameColors.cyan.withValues(alpha: 0.07), Colors.transparent],
      ).createShader(Rect.fromLTWH(0, 0, w, h * 0.75));
      canvas.drawPath(path, _p);
    }
    _p.shader = null;

    // Slow wave bands near the bottom.
    final crest = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (var band = 0; band < 4; band++) {
      final y0 = h * (0.72 + band * 0.08);
      final path = Path()..moveTo(0, y0);
      for (var x = 0.0; x <= w + 10; x += 10) {
        path.lineTo(
          x,
          y0 + math.sin(x / (90 + band * 30) + t * (0.3 + band * 0.1)) * 5,
        );
      }
      crest.color = GameColors.cyan.withValues(alpha: 0.05 + band * 0.015);
      canvas.drawPath(path, crest);
    }

    // Drifting motes.
    for (var i = 0; i < 22; i++) {
      final speed = 5 + _hash(i + 9) * 8;
      final x = _hash(i + 3) * w + math.sin(t * 0.4 + i) * 8;
      final y = h - ((_hash(i + 21) * h + t * speed) % h);
      _p.color = GameColors.cyan.withValues(alpha: 0.08 + 0.18 * _hash(i + 5));
      canvas.drawCircle(Offset(x, y), 0.8 + _hash(i + 13) * 1.5, _p);
    }
  }

  @override
  bool shouldRepaint(_DeepSeaPainter old) => old.tint != tint;
}
