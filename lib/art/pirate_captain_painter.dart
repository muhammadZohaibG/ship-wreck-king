import 'dart:math' as math;
import 'dart:ui';

enum CaptainKind {
  /// Big red-brown beard, weathered hat, red bandana, cutlass.
  redBeard,

  /// Lean rival: eye patch, braided moustache, plumed hat, hook hand.
  oneEye,
}

/// Draws an original cartoon pirate captain standing with feet at the
/// origin, facing +x, [height] tall. [roar] (0..1) opens the mouth and shakes
/// the raised arm.
class PirateCaptainPainter {
  PirateCaptainPainter._();

  static const _skin = Color(0xFFE0A877);
  static const _skinShade = Color(0xFFB97E52);
  static const _outline = Color(0xFF24160B);

  static void paint(
    Canvas c,
    CaptainKind kind, {
    required double height,
    required double time,
    double roar = 0,
  }) {
    final k = height / 100;
    c.save();
    c.scale(k);
    final breathe = math.sin(time * 2.2) * 0.8;
    final shake = roar * math.sin(time * 28) * 4;
    final stroke = Paint()
      ..color = _outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeJoin = StrokeJoin.round;

    final coat = kind == CaptainKind.redBeard
        ? const Color(0xFF1F3A68)
        : const Color(0xFF1E5C55);
    final coatDark = Color.lerp(coat, const Color(0xFF000000), 0.35)!;
    final trim = kind == CaptainKind.redBeard
        ? const Color(0xFFF2C14E)
        : const Color(0xFFD9D9D9);

    // Boots and legs.
    for (final dx in [-7.0, 6.0]) {
      final leg = RRect.fromRectAndRadius(
        Rect.fromLTWH(dx - 4.5, -30, 9, 22),
        const Radius.circular(3),
      );
      c.drawRRect(leg, Paint()..color = const Color(0xFF3B2A1A));
      final boot = RRect.fromRectAndRadius(
        Rect.fromLTWH(dx - 5.5, -12, 13, 12),
        const Radius.circular(3),
      );
      c.drawRRect(boot, Paint()..color = const Color(0xFF1B120B));
      c.drawRRect(boot, stroke);
    }
    // Back arm (on hip).
    final hip = Path()
      ..moveTo(-12, -64 + breathe)
      ..quadraticBezierTo(-22, -52, -13, -42);
    c.drawPath(
      hip,
      Paint()
        ..color = coatDark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round,
    );
    // Coat body.
    final body = Path()
      ..moveTo(-14, -68 + breathe)
      ..quadraticBezierTo(0, -72 + breathe, 14, -68 + breathe)
      ..lineTo(17, -26)
      ..quadraticBezierTo(0, -21, -17, -26)
      ..close();
    c.drawPath(body, Paint()..color = coat);
    c.drawPath(
      Path()
        ..moveTo(-3, -68 + breathe)
        ..lineTo(-6, -26)
        ..lineTo(6, -26)
        ..lineTo(3, -68 + breathe)
        ..close(),
      Paint()
        ..color = kind == CaptainKind.redBeard
            ? const Color(0xFFF1E6D0)
            : const Color(0xFF2B2B2B),
    );
    c.drawPath(body, stroke);
    for (var i = 0; i < 3; i++) {
      c.drawCircle(
        Offset(8, -60 + i * 9 + breathe),
        1.6,
        Paint()..color = trim,
      );
    }
    // Belt with buckle and sash.
    c.drawRect(
      Rect.fromLTWH(-16.5, -42, 33, 5),
      Paint()..color = const Color(0xFF2A1A0C),
    );
    c.drawRect(
      Rect.fromCenter(center: const Offset(0, -39.5), width: 7, height: 6),
      Paint()..color = trim,
    );
    if (kind == CaptainKind.redBeard) {
      c.drawPath(
        Path()
          ..moveTo(-16, -36)
          ..quadraticBezierTo(-20, -28, -16, -22)
          ..lineTo(-12, -24)
          ..quadraticBezierTo(-14, -30, -12, -36)
          ..close(),
        Paint()..color = const Color(0xFFC62828),
      );
    }

    // Raised front arm with cutlass or hook.
    c.save();
    c.translate(11, -64 + breathe);
    c.rotate(-0.35 + shake * 0.02 - roar * 0.25);
    final arm = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(10, -6, 14, -20)
      ..quadraticBezierTo(16, -28, 18, -34);
    c.drawPath(
      arm,
      Paint()
        ..color = coat
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8.5
        ..strokeCap = StrokeCap.round,
    );
    c.drawCircle(const Offset(17.5, -32), 3.2, Paint()..color = trim);
    if (kind == CaptainKind.redBeard) {
      c.drawCircle(const Offset(18.5, -36), 4.2, Paint()..color = _skin);
      // Cutlass.
      final blade = Path()
        ..moveTo(18, -38)
        ..quadraticBezierTo(30, -56, 26, -78)
        ..quadraticBezierTo(22, -58, 16, -40)
        ..close();
      c.drawPath(blade, Paint()..color = const Color(0xFFDDE3E8));
      c.drawPath(blade, stroke..strokeWidth = 1);
      c.drawLine(
        const Offset(13, -38),
        const Offset(23, -40),
        Paint()
          ..color = trim
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round,
      );
    } else {
      final hook = Path()
        ..moveTo(18.5, -36)
        ..lineTo(19, -44)
        ..arcToPoint(const Offset(28, -48), radius: const Radius.circular(6))
        ..arcToPoint(
          const Offset(23, -42),
          radius: const Radius.circular(3),
          clockwise: false,
        );
      c.drawPath(
        hook,
        Paint()
          ..color = const Color(0xFFC9D1D9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round,
      );
      c.drawRect(
        Rect.fromCenter(center: const Offset(18.5, -36), width: 6, height: 4),
        Paint()..color = const Color(0xFF5A3A1E),
      );
    }
    c.restore();

    // Head.
    final head = Offset(2, -82 + breathe);
    c.drawCircle(head.translate(0, 2), 3, Paint()..color = _skinShade); // neck
    c.drawCircle(head, 12.5, Paint()..color = _skin);
    c.drawCircle(head, 12.5, stroke..strokeWidth = 1.4);
    // Ear.
    c.drawCircle(head.translate(-9, 1), 3, Paint()..color = _skinShade);
    final mouthOpen = 1.5 + roar * 6.5;

    if (kind == CaptainKind.redBeard) {
      _redBeardFace(c, head, mouthOpen, roar, time, stroke);
    } else {
      _oneEyeFace(c, head, mouthOpen, roar, time, stroke);
    }
    c.restore();
  }

  static void _brows(Canvas c, Offset head, double roar, Color color) {
    final brow = Paint()
      ..color = color
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    final lift = roar * 1.2;
    c.drawLine(
      head.translate(1, -6 - lift),
      head.translate(9, -3.5 + lift),
      brow,
    );
  }

  static void _mouth(Canvas c, Offset at, double open) {
    final m = Rect.fromCenter(center: at, width: 8.5, height: open);
    c.drawOval(m, Paint()..color = const Color(0xFF5B0E0E));
    if (open > 3) {
      c.drawRect(
        Rect.fromLTWH(m.left + 1.2, m.top + 0.2, m.width - 2.4, 1.4),
        Paint()..color = const Color(0xFFFFFFFF),
      );
      c.drawOval(
        Rect.fromCenter(
          center: at.translate(0, open * 0.25),
          width: 4.5,
          height: open * 0.35,
        ),
        Paint()..color = const Color(0xFFD9534F),
      );
    }
  }

  static void _redBeardFace(
    Canvas c,
    Offset head,
    double mouthOpen,
    double roar,
    double time,
    Paint stroke,
  ) {
    const beardColor = Color(0xFF9A3B16);
    const beardDark = Color(0xFF6B2409);
    // Huge bushy beard.
    final beard = Path()
      ..moveTo(head.dx - 10, head.dy - 1)
      ..quadraticBezierTo(head.dx - 16, head.dy + 16, head.dx - 6, head.dy + 26)
      ..quadraticBezierTo(head.dx + 2, head.dy + 32, head.dx + 10, head.dy + 25)
      ..quadraticBezierTo(head.dx + 19, head.dy + 15, head.dx + 13, head.dy - 1)
      ..quadraticBezierTo(head.dx + 2, head.dy + 5, head.dx - 10, head.dy - 1)
      ..close();
    c.drawPath(beard, Paint()..color = beardColor);
    final curl = Paint()
      ..color = beardDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    for (var i = 0; i < 6; i++) {
      final o = head.translate(-6 + (i % 3) * 7.0, 10 + (i ~/ 3) * 8.0);
      c.drawArc(Rect.fromCircle(center: o, radius: 3), 0.3, 2.4, false, curl);
    }
    c.drawPath(beard, stroke..strokeWidth = 1.2);
    _mouth(c, head.translate(6, 6 + mouthOpen * 0.25), mouthOpen);
    // Moustache.
    c.drawPath(
      Path()
        ..moveTo(head.dx - 2, head.dy + 3)
        ..quadraticBezierTo(head.dx + 6, head.dy - 1, head.dx + 14, head.dy + 4)
        ..quadraticBezierTo(head.dx + 7, head.dy + 5, head.dx - 2, head.dy + 3)
        ..close(),
      Paint()..color = beardDark,
    );
    // Big nose and eye.
    c.drawCircle(
      head.translate(11, 0),
      3.4,
      Paint()..color = const Color(0xFFD38A5E),
    );
    c.drawCircle(
      head.translate(5, -2.5),
      2.3,
      Paint()..color = const Color(0xFFFFFFFF),
    );
    c.drawCircle(
      head.translate(5.8, -2.3),
      1.3,
      Paint()..color = const Color(0xFF1A1A1A),
    );
    _brows(c, head, roar, beardDark);
    // Red bandana under the hat, tails flapping behind.
    final band = Path()
      ..moveTo(head.dx - 13, head.dy - 5)
      ..quadraticBezierTo(head.dx, head.dy - 10, head.dx + 13, head.dy - 6)
      ..lineTo(head.dx + 12, head.dy - 10)
      ..quadraticBezierTo(head.dx, head.dy - 15, head.dx - 13, head.dy - 9)
      ..close();
    c.drawPath(band, Paint()..color = const Color(0xFFD32F2F));
    final flap = math.sin(time * 7) * 2.5;
    c.drawPath(
      Path()
        ..moveTo(head.dx - 12, head.dy - 7)
        ..lineTo(head.dx - 22, head.dy - 2 + flap)
        ..lineTo(head.dx - 20, head.dy + 3 + flap)
        ..close(),
      Paint()..color = const Color(0xFFB71C1C),
    );
    for (final d in [-6.0, 0.0, 6.0]) {
      c.drawCircle(
        head.translate(d, -9.5),
        0.9,
        Paint()..color = const Color(0xFFFFFFFF),
      );
    }
    // Weathered brown tricorn with frayed brim and patches.
    final hat = Path()
      ..moveTo(head.dx - 20, head.dy - 9)
      ..quadraticBezierTo(head.dx - 12, head.dy - 30, head.dx + 2, head.dy - 29)
      ..quadraticBezierTo(
        head.dx + 16,
        head.dy - 30,
        head.dx + 21,
        head.dy - 10,
      )
      ..lineTo(head.dx + 17, head.dy - 12)
      ..lineTo(head.dx + 14, head.dy - 9)
      ..quadraticBezierTo(head.dx, head.dy - 15, head.dx - 11, head.dy - 10)
      ..lineTo(head.dx - 15, head.dy - 12)
      ..close();
    c.drawPath(hat, Paint()..color = const Color(0xFF5D4027));
    c.drawPath(
      Path()
        ..moveTo(head.dx - 15, head.dy - 13)
        ..quadraticBezierTo(
          head.dx + 2,
          head.dy - 19,
          head.dx + 17,
          head.dy - 13,
        ),
      Paint()
        ..color = const Color(0xFFC9A15A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    c.drawRect(
      Rect.fromLTWH(head.dx + 5, head.dy - 26, 6, 5),
      Paint()..color = const Color(0xFF7A5A3A),
    );
    c.drawPath(hat, stroke..strokeWidth = 1.3);
    // Small skull badge.
    c.drawCircle(
      head.translate(-2, -21),
      2.6,
      Paint()..color = const Color(0xFFF2EAD8),
    );
  }

  static void _oneEyeFace(
    Canvas c,
    Offset head,
    double mouthOpen,
    double roar,
    double time,
    Paint stroke,
  ) {
    // Pointed chin beard.
    c.drawPath(
      Path()
        ..moveTo(head.dx + 1, head.dy + 9)
        ..lineTo(head.dx + 6, head.dy + 22)
        ..lineTo(head.dx + 10, head.dy + 9)
        ..close(),
      Paint()..color = const Color(0xFF141414),
    );
    _mouth(c, head.translate(6, 5 + mouthOpen * 0.25), mouthOpen);
    // Braided moustache hanging down.
    final sway = math.sin(time * 3) * 1.5;
    for (final side in [-1.0, 1.0]) {
      final start = head.translate(6 + side * 3.5, 2.5);
      final braid = Path()
        ..moveTo(start.dx, start.dy)
        ..quadraticBezierTo(
          start.dx + side * 7,
          start.dy + 8,
          start.dx + side * 4 + sway,
          start.dy + 20,
        );
      c.drawPath(
        braid,
        Paint()
          ..color = const Color(0xFF141414)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round,
      );
      c.drawCircle(
        Offset(start.dx + side * 4 + sway, start.dy + 20),
        1.6,
        Paint()..color = const Color(0xFFE8B730),
      );
    }
    // Hooked nose.
    c.drawPath(
      Path()
        ..moveTo(head.dx + 9, head.dy - 3)
        ..quadraticBezierTo(
          head.dx + 17,
          head.dy + 1,
          head.dx + 10,
          head.dy + 2.5,
        )
        ..close(),
      Paint()..color = const Color(0xFFCF9468),
    );
    // Eye patch with strap.
    c.drawLine(
      head.translate(-12, -7),
      head.translate(12, -1),
      Paint()
        ..color = const Color(0xFF111111)
        ..strokeWidth = 1.3,
    );
    c.drawOval(
      Rect.fromCenter(
        center: head.translate(5.5, -2.5),
        width: 6.5,
        height: 5.5,
      ),
      Paint()..color = const Color(0xFF111111),
    );
    // Scar.
    c.drawLine(
      head.translate(1, 0),
      head.translate(-3, 7),
      Paint()
        ..color = const Color(0xFFA0522D)
        ..strokeWidth = 1,
    );
    _brows(c, head, roar, const Color(0xFF141414));
    // Gold earring.
    c.drawCircle(
      head.translate(-9, 5),
      2,
      Paint()
        ..color = const Color(0xFFE8B730)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
    // Wide black cavalier hat with a purple plume.
    final brim = Rect.fromCenter(
      center: head.translate(0, -10),
      width: 40,
      height: 8,
    );
    c.drawOval(brim, Paint()..color = const Color(0xFF1B1B22));
    final crown = Path()
      ..moveTo(head.dx - 11, head.dy - 10)
      ..quadraticBezierTo(head.dx - 10, head.dy - 30, head.dx + 2, head.dy - 28)
      ..quadraticBezierTo(
        head.dx + 12,
        head.dy - 28,
        head.dx + 12,
        head.dy - 10,
      )
      ..close();
    c.drawPath(crown, Paint()..color = const Color(0xFF24242D));
    c.drawRect(
      Rect.fromLTWH(head.dx - 11, head.dy - 15, 23, 3.4),
      Paint()..color = const Color(0xFF7B1FA2),
    );
    final plumeWave = math.sin(time * 4) * 2;
    final plume = Path()
      ..moveTo(head.dx - 4, head.dy - 26)
      ..quadraticBezierTo(
        head.dx - 22,
        head.dy - 40 + plumeWave,
        head.dx - 34,
        head.dy - 22 + plumeWave,
      )
      ..quadraticBezierTo(
        head.dx - 20,
        head.dy - 30 + plumeWave,
        head.dx - 6,
        head.dy - 20,
      )
      ..close();
    c.drawPath(plume, Paint()..color = const Color(0xFF9C27B0));
    c.drawPath(
      plume,
      Paint()
        ..color = const Color(0xFFE1BEE7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
    c.drawPath(crown, stroke..strokeWidth = 1.2);
    c.drawOval(brim, stroke);
  }
}
