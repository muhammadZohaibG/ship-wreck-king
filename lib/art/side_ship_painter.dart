import 'dart:math' as math;
import 'dart:ui';

/// Side-view galleon used in the opening cinematic. Origin is the waterline
/// centre; the ship faces +x. All coordinates use a 100-unit-wide hull.
class SideShipPainter {
  SideShipPainter._();

  static void paint(
    Canvas c, {
    required double width,
    required double time,
    required Color hull,
    required Color hullDark,
    required Color sail,
    required Color trim,
    required Color flag,
    double cannonFlash = 0,
  }) {
    final u = width / 100;
    c.save();
    c.scale(u);
    final hullPath = Path()
      ..moveTo(-50, -24)
      ..lineTo(-47, 6)
      ..quadraticBezierTo(-30, 22, 0, 22)
      ..quadraticBezierTo(36, 22, 50, -4)
      ..lineTo(57, -17)
      ..lineTo(32, -13)
      ..quadraticBezierTo(0, -9, -30, -15)
      ..close();

    _masts(c, time, sail, trim, flag);

    // Hull body with vertical gradient.
    c.drawPath(
      hullPath,
      Paint()
        ..shader = Gradient.linear(
          const Offset(0, -20),
          const Offset(0, 22),
          [Color.lerp(hull, const Color(0xFFFFFFFF), 0.12)!, hull, hullDark],
          [0, 0.5, 1],
        ),
    );
    // Planks.
    c.save();
    c.clipPath(hullPath);
    final plank = Paint()
      ..color = hullDark.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6;
    for (var y = -10.0; y < 24; y += 4.2) {
      c.drawPath(
        Path()
          ..moveTo(-52, y - 4)
          ..quadraticBezierTo(0, y + 3, 58, y - 9),
        plank,
      );
    }
    c.restore();
    // Gold stripe and gunports.
    c.drawPath(
      Path()
        ..moveTo(-48, -6)
        ..quadraticBezierTo(0, 1, 52, -10),
      Paint()
        ..color = trim
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    final port = Paint()..color = const Color(0xFF1A120B);
    final barrel = Paint()..color = const Color(0xFF2E2A26);
    for (var i = 0; i < 4; i++) {
      final x = -32.0 + i * 18;
      final y = -1.5 + (x * x) * 0.0007 - x * 0.06;
      c.drawRect(
        Rect.fromCenter(center: Offset(x, y), width: 5, height: 4.4),
        port,
      );
      c.drawRect(Rect.fromLTWH(x + 1, y - 1, 4.5, 2), barrel);
      if (cannonFlash > 0 && i.isEven) {
        c.drawCircle(
          Offset(x + 7, y),
          3 + 5 * cannonFlash,
          Paint()
            ..color = const Color(0xFFFFD54F).withValues(alpha: cannonFlash),
        );
        c.drawCircle(
          Offset(x + 6, y),
          1.5 + 2.5 * cannonFlash,
          Paint()
            ..color = const Color(0xFFFFFFFF).withValues(alpha: cannonFlash),
        );
      }
    }
    // Stern castle.
    final castle = Path()
      ..moveTo(-51, -24)
      ..lineTo(-52, -36)
      ..lineTo(-30, -33)
      ..lineTo(-28, -16)
      ..close();
    c.drawPath(castle, Paint()..color = hull);
    c.drawPath(
      castle,
      Paint()
        ..color = hullDark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
    final win = Paint()..color = const Color(0xFFFFD27A);
    for (var i = 0; i < 3; i++) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-48 + i * 6, -31, 3.6, 4.5),
          const Radius.circular(1.5),
        ),
        win,
      );
    }
    c.drawRect(const Rect.fromLTWH(-53, -38, 26, 2.4), Paint()..color = trim);
    // Bulwark rail.
    c.drawPath(
      Path()
        ..moveTo(-30, -15)
        ..quadraticBezierTo(0, -9, 32, -13)
        ..lineTo(57, -17),
      Paint()
        ..color = hullDark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
    // Bowsprit and figurehead.
    c.drawLine(
      const Offset(52, -16),
      const Offset(72, -26),
      Paint()
        ..color = const Color(0xFF5A3A1E)
        ..strokeWidth = 2,
    );
    c.drawCircle(const Offset(55, -12), 2.6, Paint()..color = trim);
    c.restore();
  }

  static void _masts(
    Canvas c,
    double time,
    Color sail,
    Color trim,
    Color flag,
  ) {
    final mast = Paint()
      ..color = const Color(0xFF5A3A1E)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    final rope = Paint()
      ..color = const Color(0xAA2A1A0C)
      ..strokeWidth = 0.45;
    const masts = [(-12.0, -112.0), (22.0, -96.0)];
    // Rigging behind sails.
    for (final (x, top) in masts) {
      c.drawLine(Offset(x, top + 4), const Offset(-48, -36), rope);
      c.drawLine(Offset(x, top + 4), const Offset(70, -25), rope);
      for (var k = 0; k < 4; k++) {
        c.drawLine(Offset(x, top + 10 + k * 10), Offset(x - 12, -14), rope);
        c.drawLine(Offset(x, top + 10 + k * 10), Offset(x + 12, -12), rope);
      }
    }
    for (final (x, top) in masts) {
      c.drawLine(Offset(x, -12), Offset(x, top), mast);
    }
    final billow = 4 + math.sin(time * 1.6) * 1.2;
    final sailPaint = Paint()..color = sail;
    final shade = Paint()
      ..color = Color.lerp(sail, const Color(0xFF000000), 0.14)!;
    final edge = Paint()
      ..color = Color.lerp(sail, const Color(0xFF000000), 0.35)!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7;
    for (final (x, top) in masts) {
      final h = -top - 12;
      for (final (t0, t1, w) in [(0.12, 0.55, 30.0), (0.6, 0.9, 22.0)]) {
        final y0 = top + h * t0, y1 = top + h * t1;
        final p = Path()
          ..moveTo(x - w / 2, y0)
          ..quadraticBezierTo(x, y0 - 2, x + w / 2, y0)
          ..quadraticBezierTo(x + w / 2 + billow, (y0 + y1) / 2, x + w / 2, y1)
          ..quadraticBezierTo(x, y1 + billow * 0.8, x - w / 2, y1)
          ..quadraticBezierTo(x - w / 2 + billow, (y0 + y1) / 2, x - w / 2, y0)
          ..close();
        c.drawPath(p, sailPaint);
        c.drawPath(
          Path()
            ..moveTo(x + w * 0.18, y0 + 1)
            ..quadraticBezierTo(
              x + w / 2 + billow,
              (y0 + y1) / 2,
              x + w * 0.2,
              y1,
            )
            ..lineTo(x + w / 2, y1)
            ..quadraticBezierTo(
              x + w / 2 + billow,
              (y0 + y1) / 2,
              x + w / 2,
              y0,
            )
            ..close(),
          shade,
        );
        c.drawPath(p, edge);
        c.drawLine(
          Offset(x - w / 2 - 2, y0),
          Offset(x + w / 2 + 2, y0),
          Paint()
            ..color = const Color(0xFF5A3A1E)
            ..strokeWidth = 1.2,
        );
        if (t0 < 0.2) {
          _skull(c, Offset(x + 1, (y0 + y1) / 2), 6, const Color(0xFF2A1A0C));
        }
      }
    }
    // Crow's nest.
    c.drawRect(
      Rect.fromCenter(center: const Offset(-12, -86), width: 9, height: 3.2),
      Paint()..color = const Color(0xFF6B4423),
    );
    // Flag flying backward (-x) from the main mast top.
    final (fx, fy) = masts.first;
    final flagPath = Path()..moveTo(fx, fy);
    const segs = 8;
    for (var i = 1; i <= segs; i++) {
      final t = i / segs;
      flagPath.lineTo(fx - t * 18, fy + math.sin(time * 6 - t * 4) * 1.8 * t);
    }
    for (var i = segs; i >= 0; i--) {
      final t = i / segs;
      flagPath.lineTo(
        fx - t * 18,
        fy + 11 + math.sin(time * 6 - t * 4) * 1.8 * t,
      );
    }
    c.drawPath(flagPath..close(), Paint()..color = flag);
    _skull(
      c,
      Offset(fx - 9, fy + 5.5 + math.sin(time * 6 - 2) * 0.9),
      3.2,
      const Color(0xFFF5F5F5),
    );
  }

  static void _skull(Canvas c, Offset o, double s, Color color) {
    final p = Paint()..color = color;
    c.drawCircle(o.translate(0, -s * 0.15), s * 0.55, p);
    c.drawRect(
      Rect.fromCenter(
        center: o.translate(0, s * 0.35),
        width: s * 0.6,
        height: s * 0.35,
      ),
      p,
    );
    final bone = Paint()
      ..color = color
      ..strokeWidth = s * 0.2
      ..strokeCap = StrokeCap.round;
    c.drawLine(
      o.translate(-s, -s * 0.2 + s),
      o.translate(s, -s * 0.2 + s * 1.5),
      bone,
    );
    c.drawLine(
      o.translate(s, -s * 0.2 + s),
      o.translate(-s, -s * 0.2 + s * 1.5),
      bone,
    );
    final hole = Paint()
      ..color = color.computeLuminance() > 0.5
          ? const Color(0xFF111111)
          : const Color(0xFFE9DCC0);
    c.drawCircle(o.translate(-s * 0.22, -s * 0.2), s * 0.15, hole);
    c.drawCircle(o.translate(s * 0.22, -s * 0.2), s * 0.15, hole);
  }
}
