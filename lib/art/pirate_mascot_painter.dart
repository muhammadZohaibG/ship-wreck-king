import 'dart:math' as math;

import 'package:flutter/rendering.dart';

/// What the mascot is doing with his right hand.
enum MascotGesture {
  none,

  /// A raised open hand, waving hello.
  wave,

  /// Arm stretched out, finger pointing down to the right (at whatever he
  /// is asking you to do).
  point,
}

/// The Ocean Outlaws mascot: a grinning pirate captain (bust) in a
/// skull-badged tricorn hat with a red feather, eye patch, braided black
/// beard, gold tooth and earring, and a red coat with gold trim. Drawn in
/// a 100x100 box. [blink] (0..1) closes the open eye; [sway] tilts the
/// head slightly for idle animation.
class PirateMascotPainter extends CustomPainter {
  const PirateMascotPainter({
    this.blink = 0,
    this.sway = 0,
    this.glow = 0,
    this.gesture = MascotGesture.none,
    this.wave = 0,
    this.pointAngle,
  });

  final MascotGesture gesture;

  /// Direction of the pointing arm from the shoulder, in radians (0 = to
  /// the right, positive = downward). Defaults to down-right.
  final double? pointAngle;

  /// The pointing shoulder, in the 100x100 box.
  static const Offset shoulder = Offset(80, 82);

  /// -1..1 swing of the waving hand (or bob of the pointing finger).
  final double wave;

  final double blink;
  final double sway;
  final double glow;

  static const _skin = Color(0xFFD9A07A);
  static const _skinShade = Color(0xFFA9714F);
  static const _beard = Color(0xFF1F1612);
  static const _ink = Color(0xFF140D09);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 100;
    canvas.save();
    canvas.translate((size.width - 100 * s) / 2, (size.height - 100 * s) / 2);
    canvas.scale(s);
    final p = Paint()..isAntiAlias = true;
    final line = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = _ink;

    if (glow > 0) {
      p.shader = RadialGradient(
        colors: [
          const Color(0xFFFFB347).withValues(alpha: 0.4 * glow),
          const Color(0x00FFB347),
        ],
      ).createShader(Rect.fromCircle(center: const Offset(50, 52), radius: 50));
      canvas.drawCircle(const Offset(50, 52), 50, p);
      p.shader = null;
    }

    // ---------------------------------------------------- coat & shoulders
    final coat = Path()
      ..moveTo(8, 100)
      ..cubicTo(10, 82, 22, 74, 36, 72)
      ..lineTo(64, 72)
      ..cubicTo(78, 74, 90, 82, 92, 100)
      ..close();
    p.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFB0221C), Color(0xFF5E0E0B)],
    ).createShader(const Rect.fromLTWH(8, 72, 84, 28));
    canvas.drawPath(coat, p);
    p.shader = null;
    // White shirt and lapels with gold trim.
    p.color = const Color(0xFFEDE4D0);
    canvas.drawPath(
      Path()
        ..moveTo(40, 72)
        ..lineTo(50, 92)
        ..lineTo(60, 72)
        ..close(),
      p,
    );
    for (final dir in [-1.0, 1.0]) {
      final lapel = Path()
        ..moveTo(50 + dir * 10, 72)
        ..lineTo(50 + dir * 2, 94)
        ..lineTo(50 + dir * 18, 100)
        ..lineTo(50 + dir * 26, 76)
        ..close();
      p.color = const Color(0xFF7E1511);
      canvas.drawPath(lapel, p);
      line
        ..color = const Color(0xFFE8B730)
        ..strokeWidth = 1.6;
      canvas.drawPath(lapel, line);
    }
    // Gold epaulettes.
    for (final x in [18.0, 82.0]) {
      p.shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFE08A), Color(0xFFB8740E)],
      ).createShader(Rect.fromLTWH(x - 9, 76, 18, 7));
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, 80), width: 18, height: 7),
        p,
      );
      p.shader = null;
      p.color = const Color(0xFFD9A030);
      for (var k = -3; k <= 3; k++) {
        canvas.drawLine(
          Offset(x + k * 2.2, 83),
          Offset(x + k * 2.2, 88),
          line..strokeWidth = 1.1,
        );
      }
    }
    line.color = _ink;

    // ------------------------------------------------------------- head
    canvas.save();
    canvas.translate(50, 70);
    canvas.rotate(sway * 0.05);
    canvas.translate(-50, -70);

    // Neck.
    p.color = _skinShade;
    canvas.drawRect(const Rect.fromLTWH(43, 62, 14, 12), p);

    // Face.
    final face = Path()
      ..moveTo(31, 40)
      ..cubicTo(31, 26, 40, 22, 50, 22)
      ..cubicTo(60, 22, 69, 26, 69, 40)
      ..cubicTo(69, 52, 64, 62, 50, 64)
      ..cubicTo(36, 62, 31, 52, 31, 40)
      ..close();
    p.shader = const RadialGradient(
      center: Alignment(-0.25, -0.3),
      radius: 0.85,
      colors: [Color(0xFFEBB894), _skin, _skinShade],
      stops: [0, 0.55, 1],
    ).createShader(const Rect.fromLTWH(31, 22, 38, 42));
    canvas.drawPath(face, p);
    p.shader = null;
    // Ears with a gold hoop earring.
    p.color = _skin;
    canvas.drawOval(const Rect.fromLTWH(27, 38, 7, 11), p);
    canvas.drawOval(const Rect.fromLTWH(66, 38, 7, 11), p);
    line
      ..color = const Color(0xFFE8B730)
      ..strokeWidth = 1.6;
    canvas.drawCircle(const Offset(70, 52), 3.2, line);
    line.color = _ink;

    // Braided beard.
    final beard = Path()
      ..moveTo(32, 46)
      ..cubicTo(33, 58, 40, 70, 50, 74)
      ..cubicTo(60, 70, 67, 58, 68, 46)
      ..cubicTo(64, 53, 58, 55, 50, 55)
      ..cubicTo(42, 55, 36, 53, 32, 46)
      ..close();
    p.color = _beard;
    canvas.drawPath(beard, p);
    // Beard strands.
    line
      ..color = const Color(0xFF3A2C22)
      ..strokeWidth = 0.8;
    for (var x = 36.0; x <= 64; x += 4) {
      canvas.drawLine(Offset(x, 57), Offset(50 + (x - 50) * 0.6, 69), line);
    }
    // Two braids with gold beads.
    for (final x in [44.0, 56.0]) {
      p.color = _beard;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - 2.2, 70, 4.4, 12),
          const Radius.circular(2),
        ),
        p,
      );
      p.color = const Color(0xFFE8B730);
      canvas.drawCircle(Offset(x, 82), 2.2, p);
    }
    // Moustache.
    p.color = _beard;
    canvas.drawPath(
      Path()
        ..moveTo(50, 48)
        ..cubicTo(44, 46, 38, 48, 34, 53)
        ..cubicTo(40, 51, 45, 52, 50, 51)
        ..cubicTo(55, 52, 60, 51, 66, 53)
        ..cubicTo(62, 48, 56, 46, 50, 48)
        ..close(),
      p,
    );
    // Grin with a gold tooth.
    final mouth = Path()
      ..moveTo(42, 54)
      ..quadraticBezierTo(50, 60, 58, 54)
      ..quadraticBezierTo(50, 57, 42, 54)
      ..close();
    p.color = const Color(0xFF3A0E0A);
    canvas.drawPath(mouth, p);
    p.color = const Color(0xFFF2EAD8);
    canvas.drawRect(const Rect.fromLTWH(45, 54.6, 10, 1.6), p);
    p.color = const Color(0xFFFFC247);
    canvas.drawRect(const Rect.fromLTWH(51.5, 54.6, 2.4, 1.9), p);

    // Nose.
    line
      ..color = _skinShade
      ..strokeWidth = 1.4;
    canvas.drawPath(
      Path()
        ..moveTo(50, 37)
        ..quadraticBezierTo(48, 44, 47, 45)
        ..quadraticBezierTo(50, 47, 53, 45),
      line,
    );

    // Eye patch over the left eye, strap across the brow.
    line
      ..color = _ink
      ..strokeWidth = 1.4;
    canvas.drawLine(const Offset(31, 33), const Offset(68, 41), line);
    p.color = const Color(0xFF0E0A08);
    canvas.drawPath(
      Path()
        ..moveTo(36, 35)
        ..quadraticBezierTo(43, 33, 47, 37)
        ..quadraticBezierTo(46, 44, 41, 45)
        ..quadraticBezierTo(36, 43, 36, 35)
        ..close(),
      p,
    );
    // Open right eye with a fierce brow and blink.
    final eyeH = 4.2 * (1 - blink.clamp(0.0, 1.0)) + 0.4;
    p.color = const Color(0xFFF5EFE2);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(58, 39.5), width: 8, height: eyeH),
      p,
    );
    if (blink < 0.7) {
      p.color = const Color(0xFF2E5E7A);
      canvas.drawCircle(const Offset(58.6, 39.6), math.min(1.9, eyeH / 2), p);
      p.color = _ink;
      canvas.drawCircle(const Offset(58.6, 39.6), math.min(1, eyeH / 3), p);
    }
    line
      ..color = _beard
      ..strokeWidth = 2.4;
    canvas.drawLine(const Offset(53, 34.5), const Offset(64, 33), line);
    // A scar across the cheek.
    line
      ..color = const Color(0xFF8E4E3A)
      ..strokeWidth = 1;
    canvas.drawLine(const Offset(61, 43), const Offset(65, 49), line);

    // --------------------------------------------------------- tricorn hat
    final brim = Path()
      ..moveTo(18, 30)
      ..cubicTo(24, 22, 36, 26, 50, 24)
      ..cubicTo(64, 26, 76, 22, 82, 30)
      ..cubicTo(74, 34, 62, 31, 50, 34)
      ..cubicTo(38, 31, 26, 34, 18, 30)
      ..close();
    final crown = Path()
      ..moveTo(28, 27)
      ..cubicTo(28, 10, 40, 5, 50, 5)
      ..cubicTo(60, 5, 72, 10, 72, 27)
      ..cubicTo(64, 24, 56, 25, 50, 25)
      ..cubicTo(44, 25, 36, 24, 28, 27)
      ..close();
    p.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF3A3532), Color(0xFF141110)],
    ).createShader(const Rect.fromLTWH(18, 5, 64, 30));
    canvas.drawPath(crown, p);
    canvas.drawPath(brim, p);
    p.shader = null;
    line
      ..color = const Color(0xFFE8B730)
      ..strokeWidth = 1.6;
    canvas.drawPath(brim, line);
    // Red feather sweeping back.
    p.color = const Color(0xFFC62828);
    canvas.drawPath(
      Path()
        ..moveTo(66, 22)
        ..cubicTo(78, 14, 86, 4, 92, 2)
        ..cubicTo(88, 10, 80, 20, 68, 25)
        ..close(),
      p,
    );
    line
      ..color = const Color(0xFF7E1511)
      ..strokeWidth = 0.8;
    canvas.drawLine(const Offset(67, 23), const Offset(91, 3), line);
    // Skull and crossbones on the hat.
    const bone = Color(0xFFEDE4D0);
    line
      ..color = bone
      ..strokeWidth = 2;
    canvas.drawLine(const Offset(43, 12), const Offset(57, 22), line);
    canvas.drawLine(const Offset(57, 12), const Offset(43, 22), line);
    p.color = bone;
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(50, 15), width: 9, height: 8),
      p,
    );
    canvas.drawRect(const Rect.fromLTWH(47.5, 17.5, 5, 3), p);
    p.color = _ink;
    canvas.drawCircle(const Offset(48.3, 15), 1.2, p);
    canvas.drawCircle(const Offset(51.7, 15), 1.2, p);

    canvas.restore();
    _arm(canvas, p, line);
    canvas.restore();
  }

  /// The gesturing right arm (the viewer's right), drawn over the coat.
  void _arm(Canvas c, Paint p, Paint line) {
    if (gesture == MascotGesture.none) return;
    final wave = gesture == MascotGesture.wave;
    c.save();
    c.translate(shoulder.dx, shoulder.dy);
    // Waving: forearm raised beside the head, swinging. Pointing: arm
    // stretched down and out to the right.
    c.rotate(
      wave ? -1.95 + this.wave * 0.22 : (pointAngle ?? 0.7) + this.wave * 0.05,
    );
    final len = wave ? 30.0 : 34.0;
    // Sleeve.
    final sleeve = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, -6.5, len, 13),
      const Radius.circular(6),
    );
    p.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFB0221C), Color(0xFF6E100C)],
    ).createShader(sleeve.outerRect);
    c.drawRRect(sleeve, p);
    p.shader = null;
    // Gold cuff and lace.
    p.color = const Color(0xFFE8B730);
    c.drawRect(Rect.fromLTWH(len - 7, -7, 4, 14), p);
    p.color = const Color(0xFFEDE4D0);
    c.drawOval(Rect.fromLTWH(len - 3.5, -6, 5, 12), p);
    // Hand.
    c.translate(len + 4, 0);
    p.color = _skin;
    line
      ..color = _skinShade
      ..strokeWidth = 0.9;
    if (wave) {
      // Open palm facing the viewer, fingers up (toward +x here).
      c.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-2, -6, 9, 12),
          const Radius.circular(4),
        ),
        p,
      );
      for (var k = 0; k < 4; k++) {
        final y = -5.0 + k * 3.4;
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(5, y - 1.3, 7 - (k - 1.5).abs() * 1.2, 2.8),
            const Radius.circular(1.4),
          ),
          p,
        );
      }
      // Thumb.
      c.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-1, 5, 6, 3),
          const Radius.circular(1.5),
        ),
        p,
      );
    } else {
      // Fist with the index finger pointing on.
      c.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-2, -5, 9, 10),
          const Radius.circular(4),
        ),
        p,
      );
      c.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(5, -4.5, 10, 3.2),
          const Radius.circular(1.6),
        ),
        p,
      );
      c.drawLine(const Offset(1, -1), const Offset(6, -1), line);
      c.drawLine(const Offset(1, 2), const Offset(6, 2), line);
      // Gold ring.
      p.color = const Color(0xFFE8B730);
      c.drawRect(const Rect.fromLTWH(8, -5, 1.6, 4.2), p);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(PirateMascotPainter old) =>
      old.blink != blink ||
      old.sway != sway ||
      old.glow != glow ||
      old.gesture != gesture ||
      old.wave != wave ||
      old.pointAngle != pointAngle;
}
