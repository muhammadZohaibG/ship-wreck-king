import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Small illustrations for dockyard upgrades: a cannon on its carriage
/// with shot, a shield on planks, a billowing sail, a ship's wheel and a
/// heart-shaped hull patch. Drawn in a 100x100 box with a warm glow.
class UpgradeArtPainter extends CustomPainter {
  const UpgradeArtPainter(this.track);

  /// Upgrade track id ('gunnery', 'gundeck', 'hull', 'armor', 'sails',
  /// 'rudder').
  final String track;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 100;
    canvas.save();
    canvas.translate((size.width - 100 * s) / 2, (size.height - 100 * s) / 2);
    canvas.scale(s);
    final p = Paint()..isAntiAlias = true;
    // Warm glow behind.
    p.shader = RadialGradient(
      colors: [
        const Color(0xFFFF9A3C).withValues(alpha: 0.45),
        const Color(0x00FF9A3C),
      ],
    ).createShader(const Rect.fromLTWH(0, 0, 100, 100));
    canvas.drawCircle(const Offset(50, 55), 50, p);
    p.shader = null;
    switch (track) {
      case 'gunnery' || 'gundeck':
        _cannon(canvas, p, twin: track == 'gundeck');
      case 'hull':
        _hull(canvas, p);
      case 'armor':
        _shield(canvas, p);
      case 'sails':
        _sail(canvas, p);
      default:
        _wheel(canvas, p);
    }
    canvas.restore();
  }

  void _cannon(Canvas c, Paint p, {bool twin = false}) {
    for (final dy in twin ? [-9.0, 7.0] : [0.0]) {
      c.save();
      c.translate(46, 50 + dy);
      c.rotate(-0.32);
      final barrel = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-30, -9, 62, 18),
        const Radius.circular(8),
      );
      p.shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF8A847E), Color(0xFF2E2B29), Color(0xFF0C0B0A)],
        stops: [0, 0.45, 1],
      ).createShader(barrel.outerRect);
      c.drawRRect(barrel, p);
      p.shader = null;
      p.color = const Color(0xFF1A1715);
      c.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(26, -11, 9, 22),
          const Radius.circular(3),
        ),
        p,
      );
      p.color = const Color(0xFF050404);
      c.drawOval(const Rect.fromLTWH(31, -6, 5, 12), p);
      p.color = const Color(0xFFC9A04A);
      for (final x in [-14.0, 6.0]) {
        c.drawRect(Rect.fromLTWH(x, -9.5, 3, 19), p);
      }
      c.restore();
    }
    // Carriage and wheels.
    p.color = const Color(0xFF6B4423);
    c.drawPath(
      Path()
        ..moveTo(20, 60)
        ..lineTo(62, 56)
        ..lineTo(66, 72)
        ..lineTo(18, 74)
        ..close(),
      p,
    );
    for (final x in [28.0, 58.0]) {
      p.color = const Color(0xFF3A2414);
      c.drawCircle(Offset(x, 76), 10, p);
      p.color = const Color(0xFF8B5A2B);
      c.drawCircle(Offset(x, 76), 6, p);
      p.color = const Color(0xFF3A2414);
      c.drawCircle(Offset(x, 76), 2, p);
    }
    // Shot pile.
    for (final (x, y) in [(76.0, 82.0), (86.0, 82.0), (81.0, 74.0)]) {
      p.shader = const RadialGradient(
        center: Alignment(-0.4, -0.4),
        colors: [Color(0xFF5A5652), Color(0xFF0A0908)],
      ).createShader(Rect.fromCircle(center: Offset(x, y), radius: 5));
      c.drawCircle(Offset(x, y), 5, p);
    }
    p.shader = null;
    // Muzzle spark.
    p.color = const Color(0xFFFFC46B).withValues(alpha: 0.85);
    c.drawCircle(const Offset(80, 34), 3, p);
  }

  void _hull(Canvas c, Paint p) {
    final hull = Path()
      ..moveTo(12, 46)
      ..lineTo(88, 46)
      ..quadraticBezierTo(84, 76, 50, 80)
      ..quadraticBezierTo(16, 76, 12, 46)
      ..close();
    p.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFA9773F), Color(0xFF5A3A1E)],
    ).createShader(const Rect.fromLTWH(12, 46, 76, 34));
    c.drawPath(hull, p);
    p.shader = null;
    final seam = Paint()
      ..color = const Color(0xFF3A2414)
      ..strokeWidth = 1.4;
    for (final y in [54.0, 62.0, 70.0]) {
      c.drawLine(Offset(16, y), Offset(84, y), seam);
    }
    // Heart patch nailed on.
    final heart = Path()
      ..moveTo(50, 40)
      ..cubicTo(36, 22, 18, 36, 34, 52)
      ..lineTo(50, 66)
      ..lineTo(66, 52)
      ..cubicTo(82, 36, 64, 22, 50, 40)
      ..close();
    p.color = const Color(0xFFE53935);
    c.drawPath(heart, p);
    p.color = Colors.white.withValues(alpha: 0.35);
    c.drawCircle(const Offset(40, 36), 4, p);
  }

  void _shield(Canvas c, Paint p) {
    final shield = Path()
      ..moveTo(50, 14)
      ..lineTo(80, 24)
      ..quadraticBezierTo(80, 66, 50, 86)
      ..quadraticBezierTo(20, 66, 20, 24)
      ..close();
    p.shader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFB8C4CE), Color(0xFF5E6B76)],
    ).createShader(const Rect.fromLTWH(20, 14, 60, 72));
    c.drawPath(shield, p);
    p.shader = null;
    p
      ..color = const Color(0xFFC9A04A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    c.drawPath(shield, p);
    p.style = PaintingStyle.fill;
    for (final (x, y) in [(32.0, 30.0), (68.0, 30.0), (50.0, 74.0)]) {
      p.color = const Color(0xFF3A3F45);
      c.drawCircle(Offset(x, y), 3, p);
    }
  }

  void _sail(Canvas c, Paint p) {
    p.color = const Color(0xFF5A3A1E);
    c.drawRect(const Rect.fromLTWH(46, 10, 5, 80), p);
    c.drawRect(const Rect.fromLTWH(18, 18, 62, 4), p);
    final sail = Path()
      ..moveTo(20, 22)
      ..lineTo(78, 22)
      ..quadraticBezierTo(92, 52, 74, 78)
      ..lineTo(24, 78)
      ..quadraticBezierTo(38, 52, 20, 22)
      ..close();
    p.shader = const LinearGradient(
      colors: [Color(0xFFF4ECD8), Color(0xFFCFC6B0)],
    ).createShader(const Rect.fromLTWH(20, 22, 70, 56));
    c.drawPath(sail, p);
    p.shader = null;
    // Wind lines.
    final wind = Paint()
      ..color = const Color(0xFF8FD3F0)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    c.drawLine(const Offset(4, 40), const Offset(18, 40), wind);
    c.drawLine(const Offset(8, 54), const Offset(24, 54), wind);
  }

  void _wheel(Canvas c, Paint p) {
    final rim = Paint()
      ..color = const Color(0xFF8B5A2B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7;
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final d = Offset(math.cos(a), math.sin(a));
      c.drawLine(
        const Offset(50, 50) + d * 8,
        const Offset(50, 50) + d * 44,
        Paint()
          ..color = const Color(0xFF6B4423)
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round,
      );
    }
    c.drawCircle(const Offset(50, 50), 32, rim);
    p.color = const Color(0xFFC9A04A);
    c.drawCircle(const Offset(50, 50), 9, p);
  }

  @override
  bool shouldRepaint(UpgradeArtPainter old) => old.track != track;
}
