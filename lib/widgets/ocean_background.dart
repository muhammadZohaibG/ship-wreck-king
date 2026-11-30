import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../art/palette.dart';
import '../art/top_ship_painter.dart';
import '../models/ship_definition.dart';

/// Animated top-down ocean for menus, optionally with a ship sailing a
/// looping course and leaving a foam wake.
class OceanBackground extends StatefulWidget {
  const OceanBackground({
    super.key,
    this.ship,
    this.deep = const Color(0xFF0E5A86),
    this.shallow = const Color(0xFF1C8FB8),
    this.child,
    this.dim = 0,
  });

  final ShipStyle? ship;
  final Color deep;
  final Color shallow;
  final Widget? child;

  /// 0..1 darkening overlay to keep foreground UI readable.
  final double dim;

  @override
  State<OceanBackground> createState() => _OceanBackgroundState();
}

class _OceanBackgroundState extends State<OceanBackground>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _time = ValueNotifier(0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) => _time.value = d.inMicroseconds / 1e6)
      ..start();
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
          child: CustomPaint(
            painter: OceanPainter(
              time: _time,
              deep: widget.deep,
              shallow: widget.shallow,
              ship: widget.ship,
              dim: widget.dim,
            ),
          ),
        ),
        ?widget.child,
      ],
    );
  }
}

class OceanPainter extends CustomPainter {
  OceanPainter({
    required this.time,
    required this.deep,
    required this.shallow,
    this.ship,
    this.dim = 0,
  }) : super(repaint: time);

  final ValueNotifier<double> time;
  final Color deep;
  final Color shallow;
  final ShipStyle? ship;
  final double dim;

  /// Shared wave-glint routine also used by the in-game water.
  static void paintGlints(
    Canvas canvas,
    Rect area,
    double t, {
    double cell = 120,
    double alpha = 0.22,
  }) {
    final glint = Paint()
      ..color = Palette.foam.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final x0 = (area.left / cell).floor(), x1 = (area.right / cell).ceil();
    final y0 = (area.top / cell).floor(), y1 = (area.bottom / cell).ceil();
    for (var gx = x0; gx <= x1; gx++) {
      for (var gy = y0; gy <= y1; gy++) {
        var h = (gx * 73856093) ^ (gy * 19349663);
        for (var k = 0; k < 2; k++) {
          h = (h * 1103515245 + 12345) & 0x7fffffff;
          final fx = (h % 1000) / 1000.0;
          final fy = ((h ~/ 1000) % 1000) / 1000.0;
          final phase = (h % 628) / 100.0;
          final pulse = math.sin(t * 1.3 + phase);
          if (pulse < 0) continue;
          final cx = (gx + fx) * cell + math.sin(t * 0.6 + phase) * 6;
          final cy = (gy + fy) * cell;
          final w = 10 + 10 * pulse;
          glint.color = Palette.foam.withValues(alpha: alpha * pulse);
          canvas.drawArc(
            Rect.fromCenter(center: Offset(cx, cy), width: w, height: w * 0.5),
            math.pi * 1.1,
            math.pi * 0.8,
            false,
            glint,
          );
        }
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [deep, shallow, deep],
        ).createShader(rect),
    );
    // Slow caustic light patches.
    final patch = Paint()..color = Colors.white.withValues(alpha: 0.05);
    for (var i = 0; i < 7; i++) {
      final px = (i * 0.17 + math.sin(t * 0.1 + i) * 0.08) % 1.0 * size.width;
      final py = (i * 0.29 + t * 0.01) % 1.0 * size.height;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(px, py), width: 180, height: 90),
        patch,
      );
    }
    canvas.save();
    canvas.translate(0, (t * 12) % 120);
    paintGlints(
      canvas,
      Rect.fromLTWH(0, -120, size.width, size.height + 120),
      t,
    );
    canvas.restore();

    final s = ship;
    if (s != null) {
      // Ship sails a slow figure-eight across the screen.
      final cx = size.width / 2, cy = size.height * 0.87;
      final ax = size.width * 0.32, ay = size.height * 0.05;
      Offset pos(double tt) =>
          Offset(cx + ax * math.sin(tt * 0.22), cy + ay * math.sin(tt * 0.44));
      final p = pos(t);
      final ahead = pos(t + 0.05);
      final heading = math.atan2(ahead.dy - p.dy, ahead.dx - p.dx);
      final foam = Paint()..color = Palette.foam;
      for (var i = 1; i <= 26; i++) {
        final q = pos(t - i * 0.12);
        final a = (1 - i / 26) * 0.5;
        foam.color = Palette.foam.withValues(alpha: a);
        final spread = 4 + i * 1.3;
        final back = pos(t - i * 0.12 + 0.05);
        final hd = math.atan2(back.dy - q.dy, back.dx - q.dx) + math.pi / 2;
        canvas.drawCircle(
          q + Offset(math.cos(hd), math.sin(hd)) * spread,
          3 + i * 0.2,
          foam,
        );
        canvas.drawCircle(
          q - Offset(math.cos(hd), math.sin(hd)) * spread,
          3 + i * 0.2,
          foam,
        );
      }
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(heading);
      canvas.scale(1.25);
      TopShipPainter.paint(canvas, s, billow: 0.8, time: t);
      canvas.restore();
    }
    if (dim > 0) {
      canvas.drawRect(
        rect,
        Paint()..color = Colors.black.withValues(alpha: dim),
      );
    }
  }

  @override
  bool shouldRepaint(OceanPainter old) =>
      old.ship != ship || old.deep != deep || old.dim != dim;
}
