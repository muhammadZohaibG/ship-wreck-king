import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../models/ship_definition.dart';
import '../services/localization.dart';
import 'palette.dart';
import 'side_ship_painter.dart';

/// Side-view pirate harbour: workshops, piers, moored ships, an anvil with
/// sparks and the dockmaster, Baba Rehmat.
class DockyardPainter extends CustomPainter {
  DockyardPainter({
    required this.time,
    required this.ship,
    this.talking = false,
  }) : super(repaint: time);

  final ValueListenable<double> time;
  final ShipStyle ship;
  final bool talking;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final w = size.width, h = size.height;
    final waterY = h * 0.68;

    // Evening sky.
    final sky = Rect.fromLTWH(0, 0, w, waterY);
    canvas.drawRect(
      sky,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2E5C8A), Color(0xFF7FB3D5), Color(0xFFF5CBA7)],
        ).createShader(sky),
    );
    // Distant hills with palms.
    final hill = Path()..moveTo(0, waterY);
    for (var x = 0.0; x <= w; x += 20) {
      hill.lineTo(
        x,
        waterY - 26 - math.sin(x * 0.012) * 18 - math.sin(x * 0.031) * 8,
      );
    }
    hill
      ..lineTo(w, waterY)
      ..close();
    canvas.drawPath(hill, Paint()..color = const Color(0xFF3C7A4A));

    // Workshops: shipwright (left), cannon workshop (centre), blacksmith hut.
    _building(
      canvas,
      Rect.fromLTWH(w * 0.02, waterY - h * 0.42, w * 0.3, h * 0.4),
      const Color(0xFF8D5B34),
      const Color(0xFFB0443A),
      'SHIPWRIGHT',
    );
    _building(
      canvas,
      Rect.fromLTWH(w * 0.34, waterY - h * 0.34, w * 0.24, h * 0.32),
      const Color(0xFF6D4C3D),
      const Color(0xFF4A5A6A),
      'Weapons Workshop',
    );
    // Crane for repairs.
    final crane = Paint()
      ..color = const Color(0xFF5A3A1E)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(w * 0.62, waterY),
      Offset(w * 0.62, waterY - h * 0.5),
      crane,
    );
    canvas.drawLine(
      Offset(w * 0.62, waterY - h * 0.5),
      Offset(w * 0.86, waterY - h * 0.44),
      crane,
    );
    final swing = math.sin(t * 1.2) * 4;
    canvas.drawLine(
      Offset(w * 0.84, waterY - h * 0.44),
      Offset(w * 0.84 + swing, waterY - h * 0.22),
      Paint()
        ..color = Palette.rope
        ..strokeWidth = 1.5,
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(w * 0.84 + swing, waterY - h * 0.2),
        width: 16,
        height: 12,
      ),
      Paint()..color = const Color(0xFFC79A5B),
    );

    // Water with moving ripples.
    canvas.drawRect(
      Rect.fromLTWH(0, waterY, w, h - waterY),
      Paint()..color = const Color(0xFF1C7FB0),
    );
    final ripple = Paint()
      ..color = Palette.foam.withValues(alpha: 0.35)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 14; i++) {
      final x = (i * 61 + t * 18) % (w + 40) - 20;
      final y = waterY + 8 + (i * 17) % (h - waterY - 10);
      canvas.drawLine(Offset(x, y), Offset(x + 14, y), ripple);
    }

    // Moored ships: a rival-coloured one far, the player's in front.
    canvas.save();
    canvas.translate(w * 0.82, waterY + 6 + math.sin(t * 1.3) * 1.5);
    canvas.scale(-1, 1);
    SideShipPainter.paint(
      canvas,
      width: w * 0.22,
      time: t,
      hull: const Color(0xFF5B6168),
      hullDark: const Color(0xFF2E3237),
      sail: const Color(0xFFD8D2C4),
      trim: const Color(0xFFB0BEC5),
      flag: const Color(0xFF1F8F4E),
    );
    canvas.restore();
    canvas.save();
    canvas.translate(w * 0.42, waterY + 14 + math.sin(t * 1.5 + 1) * 2);
    canvas.rotate(math.sin(t * 1.1) * 0.02);
    SideShipPainter.paint(
      canvas,
      width: w * 0.42,
      time: t,
      hull: ship.hull,
      hullDark: ship.hullDark,
      sail: ship.sail,
      trim: ship.goldTrim ? Palette.gold : ship.sailTrim,
      flag: ship.flag,
    );
    canvas.restore();

    // Front pier.
    final pierTop = h * 0.84;
    for (var x = 0.0; x < w; x += w / 9) {
      canvas.drawRect(
        Rect.fromLTWH(x + 4, pierTop, 9, h - pierTop),
        Paint()..color = const Color(0xFF4A2C12),
      );
    }
    final deck = Rect.fromLTWH(0, pierTop - 6, w, 14);
    canvas.drawRect(deck, Paint()..color = Palette.woodLight);
    for (var x = 0.0; x < w; x += 22) {
      canvas.drawLine(
        Offset(x, deck.top),
        Offset(x, deck.bottom),
        Paint()
          ..color = Palette.woodDark
          ..strokeWidth = 1,
      );
    }
    // Barrels and cannonballs on the pier.
    for (var i = 0; i < 3; i++) {
      final bx = w * 0.06 + i * 20.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(bx, pierTop - 26, 17, 22),
          const Radius.circular(5),
        ),
        Paint()..color = const Color(0xFF9B6A3A),
      );
      canvas.drawLine(
        Offset(bx, pierTop - 18),
        Offset(bx + 17, pierTop - 18),
        Paint()
          ..color = const Color(0xFF3B2410)
          ..strokeWidth = 1.5,
      );
    }
    for (var i = 0; i < 4; i++) {
      canvas.drawCircle(
        Offset(
          w * 0.3 + i * 8.0 + (i == 3 ? -12 : 0),
          pierTop - 9 - (i == 3 ? 7 : 0),
        ),
        4.5,
        Paint()..color = const Color(0xFF222222),
      );
    }
    // Anvil with sparks.
    final anvil = Offset(w * 0.6, pierTop - 6);
    canvas.drawRect(
      Rect.fromLTWH(anvil.dx - 12, anvil.dy - 16, 24, 7),
      Paint()..color = const Color(0xFF37474F),
    );
    canvas.drawRect(
      Rect.fromLTWH(anvil.dx - 5, anvil.dy - 10, 10, 10),
      Paint()..color = const Color(0xFF263238),
    );
    final hammerPhase = (t * 1.6) % 1.0;
    if (hammerPhase < 0.25) {
      final spark = Paint()..color = const Color(0xFFFFC107);
      for (var i = 0; i < 6; i++) {
        final a = -math.pi / 2 + (i - 2.5) * 0.4;
        final d = 6 + hammerPhase * 60;
        canvas.drawCircle(
          anvil.translate(math.cos(a) * d, -16 + math.sin(a) * d),
          1.6,
          spark,
        );
      }
    }
    _dockmaster(
      canvas,
      Offset(w * 0.76, pierTop - 6),
      h * 0.36,
      t,
      hammerPhase,
    );
  }

  void _building(Canvas c, Rect r, Color wall, Color roof, String sign) {
    c.drawRect(
      r.shift(const Offset(4, 4)),
      Paint()..color = const Color(0x44000000),
    );
    c.drawRect(r, Paint()..color = wall);
    final plank = Paint()
      ..color = const Color(0x55000000)
      ..strokeWidth = 1;
    for (var x = r.left; x < r.right; x += 10) {
      c.drawLine(Offset(x, r.top), Offset(x, r.bottom), plank);
    }
    final roofPath = Path()
      ..moveTo(r.left - 8, r.top)
      ..lineTo(r.center.dx, r.top - r.height * 0.35)
      ..lineTo(r.right + 8, r.top)
      ..close();
    c.drawPath(roofPath, Paint()..color = roof);
    c.drawRect(
      Rect.fromLTWH(
        r.center.dx - r.width * 0.15,
        r.bottom - r.height * 0.5,
        r.width * 0.3,
        r.height * 0.5,
      ),
      Paint()..color = const Color(0xFF2A1A0C),
    );
    final signRect = Rect.fromCenter(
      center: Offset(r.center.dx, r.top + r.height * 0.2),
      width: r.width * 0.8,
      height: 22,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(signRect, const Radius.circular(4)),
      Paint()..color = Palette.parchment,
    );
    final tp = TextPainter(
      text: TextSpan(
        text: L.t(sign),
        style: TextStyle(
          fontFamily: L.isUrdu ? 'Naskh' : null,
          fontSize: 13,
          color: Palette.ink,
          fontWeight: FontWeight.w800,
          height: 1.1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: signRect.width);
    tp.paint(c, signRect.center - Offset(tp.width / 2, tp.height / 2));
    tp.dispose();
  }

  /// Baba Rehmat: elderly shipwright with a white beard, turban, leather
  /// apron and a hammer.
  void _dockmaster(
    Canvas c,
    Offset feet,
    double height,
    double t,
    double hammerPhase,
  ) {
    final k = height / 100;
    c.save();
    c.translate(feet.dx, feet.dy);
    c.scale(k);
    final sway = math.sin(t * 1.4) * 1.2;
    final outline = Paint()
      ..color = Palette.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    // Legs.
    c.drawRect(
      const Rect.fromLTWH(-9, -28, 7, 28),
      Paint()..color = const Color(0xFFE8E0D0),
    );
    c.drawRect(
      const Rect.fromLTWH(2, -28, 7, 28),
      Paint()..color = const Color(0xFFE8E0D0),
    );
    c.drawRect(
      const Rect.fromLTWH(-11, -4, 10, 5),
      Paint()..color = const Color(0xFF3B2A1A),
    );
    c.drawRect(
      const Rect.fromLTWH(1, -4, 10, 5),
      Paint()..color = const Color(0xFF3B2A1A),
    );
    // Kurta body with apron.
    final body = Path()
      ..moveTo(-15, -66 + sway)
      ..lineTo(15, -66 + sway)
      ..lineTo(18, -24)
      ..lineTo(-18, -24)
      ..close();
    c.drawPath(body, Paint()..color = const Color(0xFF2F6C8F));
    c.drawPath(
      Path()
        ..moveTo(-10, -56 + sway)
        ..lineTo(10, -56 + sway)
        ..lineTo(12, -26)
        ..lineTo(-12, -26)
        ..close(),
      Paint()..color = const Color(0xFF8D5B34),
    );
    c.drawPath(body, outline);
    // Arm holding a hammer, tapping in rhythm with the anvil.
    final swing = hammerPhase < 0.25 ? -0.6 + hammerPhase * 2.4 : -0.6;
    c.save();
    c.translate(-14, -62 + sway);
    c.rotate(swing);
    c.drawLine(
      Offset.zero,
      const Offset(-14, 14),
      Paint()
        ..color = const Color(0xFF2F6C8F)
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round,
    );
    c.drawLine(
      const Offset(-14, 14),
      const Offset(-26, 4),
      Paint()
        ..color = const Color(0xFF6D4C1E)
        ..strokeWidth = 3,
    );
    c.drawRect(
      Rect.fromCenter(center: const Offset(-27, 3), width: 9, height: 6),
      Paint()..color = const Color(0xFF455A64),
    );
    c.restore();
    // Other arm on the hip.
    c.drawLine(
      Offset(14, -62 + sway),
      const Offset(20, -44),
      Paint()
        ..color = const Color(0xFF2F6C8F)
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round,
    );
    // Head, white beard, turban.
    final head = Offset(0, -77 + sway);
    c.drawCircle(head, 11, Paint()..color = const Color(0xFFD9A577));
    c.drawCircle(head, 11, outline);
    final beard = Path()
      ..moveTo(head.dx - 10, head.dy)
      ..quadraticBezierTo(head.dx - 12, head.dy + 20, head.dx, head.dy + 24)
      ..quadraticBezierTo(head.dx + 12, head.dy + 20, head.dx + 10, head.dy)
      ..quadraticBezierTo(head.dx, head.dy + 6, head.dx - 10, head.dy)
      ..close();
    c.drawPath(beard, Paint()..color = const Color(0xFFF5F5F5));
    c.drawPath(beard, outline..strokeWidth = 1);
    final mouthOpen = talking ? 1.5 + 2.5 * math.sin(t * 14).abs() : 1.0;
    c.drawOval(
      Rect.fromCenter(
        center: head.translate(0, 6),
        width: 6,
        height: mouthOpen,
      ),
      Paint()..color = const Color(0xFF5B0E0E),
    );
    // Blinking eyes.
    final blink = (t % 4) < 0.12;
    for (final dx in [-4.0, 4.0]) {
      if (blink) {
        c.drawLine(
          head.translate(dx - 2, -2),
          head.translate(dx + 2, -2),
          Paint()
            ..color = Palette.ink
            ..strokeWidth = 1.2,
        );
      } else {
        c.drawCircle(head.translate(dx, -2), 1.5, Paint()..color = Palette.ink);
      }
    }
    c.drawLine(
      head.translate(-7, -6),
      head.translate(-2, -5.5),
      Paint()
        ..color = const Color(0xFFEEEEEE)
        ..strokeWidth = 1.6,
    );
    c.drawLine(
      head.translate(7, -6),
      head.translate(2, -5.5),
      Paint()
        ..color = const Color(0xFFEEEEEE)
        ..strokeWidth = 1.6,
    );
    final turban = Rect.fromCenter(
      center: head.translate(0, -9),
      width: 26,
      height: 14,
    );
    c.drawOval(turban, Paint()..color = const Color(0xFFFFF3E0));
    c.drawArc(
      turban,
      math.pi,
      math.pi,
      false,
      Paint()
        ..color = const Color(0xFFE0C9A6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    c.drawCircle(head.translate(0, -12), 2.4, Paint()..color = Palette.gold);
    c.restore();
  }

  @override
  bool shouldRepaint(DockyardPainter old) =>
      old.ship != ship || old.talking != talking;
}
