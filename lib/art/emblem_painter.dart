import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import 'palette.dart';

/// Ship Wreck King crest: a crowned skull over crossed cutlasses inside a
/// rope ring.
class EmblemPainter extends CustomPainter {
  const EmblemPainter({this.glow = 0});

  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = Offset(size.width / 2, size.height / 2);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(r / 50);

    if (glow > 0) {
      canvas.drawCircle(
        Offset.zero,
        54,
        Paint()
          ..color = Palette.gold.withValues(alpha: 0.35 * glow)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
    }
    // Badge.
    canvas.drawCircle(Offset.zero, 48, Paint()..color = Palette.woodDark);
    canvas.drawCircle(
      Offset.zero,
      44,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF1F6F94), Palette.deepOcean],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: 44)),
    );
    // Rope ring.
    final rope = Paint()
      ..color = Palette.rope
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;
    canvas.drawCircle(Offset.zero, 46, rope);
    final twist = Paint()
      ..color = const Color(0xFF8A6A3A)
      ..strokeWidth = 1.4;
    for (var i = 0; i < 36; i++) {
      final a = i / 36 * math.pi * 2;
      final p1 = Offset(math.cos(a), math.sin(a)) * 43.5;
      final p2 = Offset(math.cos(a + 0.12), math.sin(a + 0.12)) * 48.5;
      canvas.drawLine(p1, p2, twist);
    }
    // Waves at the bottom of the badge.
    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 43)),
    );
    final wave = Path()..moveTo(-50, 30);
    for (var x = -50.0; x <= 50; x += 10) {
      wave.quadraticBezierTo(x + 5, 24, x + 10, 30);
    }
    wave
      ..lineTo(50, 50)
      ..lineTo(-50, 50)
      ..close();
    canvas.drawPath(
      wave,
      Paint()..color = Palette.turquoise.withValues(alpha: 0.85),
    );
    canvas.restore();

    // Crossed cutlasses.
    for (final s in [-1.0, 1.0]) {
      canvas.save();
      canvas.rotate(s * 0.75);
      final blade = Path()
        ..moveTo(-2.5, 26)
        ..lineTo(-2.5, -26)
        ..quadraticBezierTo(4, -34, 3, -40)
        ..quadraticBezierTo(6, -20, 2.5, 26)
        ..close();
      canvas.drawPath(blade, Paint()..color = const Color(0xFFE3E8EC));
      canvas.drawPath(
        blade,
        Paint()
          ..color = const Color(0xFF55606A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      canvas.drawRect(
        const Rect.fromLTWH(-7, 24, 14, 3.5),
        Paint()..color = Palette.gold,
      );
      canvas.drawRect(
        const Rect.fromLTWH(-2, 27, 4, 10),
        Paint()..color = Palette.woodDark,
      );
      canvas.restore();
    }
    // Skull.
    const bone = Color(0xFFF6EEDC);
    final outline = Paint()
      ..color = Palette.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    final skull = Path()
      ..addOval(
        Rect.fromCenter(center: const Offset(0, -2), width: 38, height: 34),
      );
    final jaw = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(0, 16), width: 22, height: 12),
      const Radius.circular(4),
    );
    canvas.drawPath(skull, Paint()..color = bone);
    canvas.drawRRect(jaw, Paint()..color = bone);
    canvas.drawPath(skull, outline);
    canvas.drawRRect(jaw, outline);
    final dark = Paint()..color = Palette.ink;
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-8, 0), width: 10, height: 11),
      dark,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(8, 0), width: 10, height: 11),
      dark,
    );
    canvas.drawCircle(const Offset(-7, -1), 1.6, Paint()..color = Palette.gold);
    canvas.drawCircle(const Offset(9, -1), 1.6, Paint()..color = Palette.gold);
    canvas.drawPath(
      Path()
        ..moveTo(0, 6)
        ..lineTo(-3, 11)
        ..lineTo(3, 11)
        ..close(),
      dark,
    );
    final teeth = Paint()
      ..color = Palette.ink
      ..strokeWidth = 1.2;
    for (var x = -7.0; x <= 7; x += 3.5) {
      canvas.drawLine(Offset(x, 12), Offset(x, 20), teeth);
    }
    // Crown.
    final crown = Path()
      ..moveTo(-17, -16)
      ..lineTo(-19, -32)
      ..lineTo(-10, -24)
      ..lineTo(0, -37)
      ..lineTo(10, -24)
      ..lineTo(19, -32)
      ..lineTo(17, -16)
      ..close();
    canvas.drawPath(
      crown,
      Paint()
        ..shader = Palette.goldGradient.createShader(
          const Rect.fromLTWH(-19, -37, 38, 21),
        ),
    );
    canvas.drawPath(crown, outline);
    for (final p in [
      const Offset(0, -21),
      const Offset(-10, -19),
      const Offset(10, -19),
    ]) {
      canvas.drawCircle(p, 2.2, Paint()..color = const Color(0xFFD32F2F));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(EmblemPainter old) => old.glow != glow;
}
