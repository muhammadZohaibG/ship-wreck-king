import 'dart:math' as math;
import 'dart:ui';

import '../models/ship_definition.dart';

/// Draws a ship seen from above, centred on the origin and facing +x.
///
/// The static hull is recorded once per style into a [Picture]; sails and
/// flag are drawn live so they can billow and flutter.
class TopShipPainter {
  TopShipPainter._();

  static final Map<ShipStyle, Picture> _hullCache = {};

  static Path hullPath(double length, double beam, {double scale = 1}) {
    final h = length / 2 * scale, b = beam / 2 * scale;
    return Path()
      ..moveTo(h, 0)
      ..cubicTo(h * 0.72, -b * 0.6, h * 0.15, -b, -h * 0.55, -b * 0.95)
      ..quadraticBezierTo(-h * 1.02, -b * 0.85, -h, 0)
      ..quadraticBezierTo(-h * 1.02, b * 0.85, -h * 0.55, b * 0.95)
      ..cubicTo(h * 0.15, b, h * 0.72, b * 0.6, h, 0)
      ..close();
  }

  static Picture _hull(ShipStyle s) => _hullCache.putIfAbsent(s, () {
    final rec = PictureRecorder();
    final c = Canvas(rec);
    _drawHull(c, s);
    return rec.endRecording();
  });

  static void _drawHull(Canvas c, ShipStyle s) {
    final L = s.length, B = s.beam, h = L / 2;
    final outer = hullPath(L, B);
    // Cannons poke out from the sides beneath the rail.
    final gun = Paint()..color = const Color(0xFF26221E);
    for (var i = 0; i < s.cannonsPerSide; i++) {
      final t = s.cannonsPerSide == 1 ? 0.5 : i / (s.cannonsPerSide - 1);
      final x = -h * 0.45 + t * h * 0.85;
      final halfW = _halfBeamAt(x, L, B);
      for (final side in [-1.0, 1.0]) {
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(x, side * (halfW + 2.2)),
              width: 5.5,
              height: 7,
            ),
            const Radius.circular(1.5),
          ),
          gun,
        );
      }
    }
    // Bowsprit.
    c.drawLine(
      Offset(h - 2, 0),
      Offset(h + L * 0.16, 0),
      Paint()
        ..color = s.hullDark
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
    c.drawPath(outer, Paint()..color = s.hullDark);
    c.drawPath(hullPath(L, B, scale: 0.93), Paint()..color = s.hull);
    final deck = hullPath(L, B, scale: 0.78);
    c.drawPath(deck, Paint()..color = s.deck);
    // Planks.
    c.save();
    c.clipPath(deck);
    final plank = Paint()
      ..color = s.hullDark.withValues(alpha: 0.28)
      ..strokeWidth = 0.8;
    for (var y = -B / 2; y < B / 2; y += 3.4) {
      c.drawLine(Offset(-h, y), Offset(h, y), plank);
    }
    for (var x = -h; x < h; x += 11) {
      final off = ((x / 11).round() % 2) * 1.7;
      for (var y = -B / 2 + off; y < B / 2; y += 6.8) {
        c.drawLine(Offset(x, y), Offset(x, y + 3.4), plank);
      }
    }
    // Hatch.
    c.drawRect(
      Rect.fromCenter(
        center: Offset(h * 0.12, 0),
        width: L * 0.1,
        height: B * 0.3,
      ),
      Paint()..color = s.hullDark.withValues(alpha: 0.55),
    );
    c.restore();
    // Stern cabin with roof.
    final cabin = RRect.fromRectAndRadius(
      Rect.fromLTWH(-h * 0.92, -B * 0.3, L * 0.22, B * 0.6),
      Radius.circular(B * 0.12),
    );
    c.drawRRect(
      cabin.shift(const Offset(1.2, 1.6)),
      Paint()..color = const Color(0x55000000),
    );
    c.drawRRect(cabin, Paint()..color = s.hull);
    c.drawRRect(
      cabin.deflate(2),
      Paint()..color = Color.lerp(s.hull, const Color(0xFFFFFFFF), 0.18)!,
    );
    c.drawLine(
      Offset(cabin.left + 2, 0),
      Offset(cabin.right - 2, 0),
      Paint()
        ..color = s.hullDark
        ..strokeWidth = 1,
    );
    // Rail highlight.
    c.drawPath(
      hullPath(L, B, scale: 0.86),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Color.lerp(s.hull, const Color(0xFFFFFFFF), 0.35)!,
    );
    if (s.goldTrim) {
      c.drawPath(
        hullPath(L, B, scale: 0.97),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = const Color(0xFFF6C744),
      );
    }
    if (s.ironPlating) {
      final rivet = Paint()..color = const Color(0xFFB8C0C8);
      for (var x = -h * 0.8; x < h * 0.7; x += 7) {
        final w = _halfBeamAt(x, L, B) * 0.95;
        c.drawCircle(Offset(x, -w + 1.5), 0.9, rivet);
        c.drawCircle(Offset(x, w - 1.5), 0.9, rivet);
      }
    }
  }

  static double _halfBeamAt(double x, double L, double B) {
    final h = L / 2;
    final t = ((x + h) / L).clamp(0.0, 1.0);
    // Widest around 35% from the stern, tapering to the bow.
    final shape = t < 0.35
        ? 0.85 + 0.15 * (t / 0.35)
        : math.cos((t - 0.35) / 0.65 * math.pi / 2);
    return B / 2 * shape.clamp(0.15, 1.0);
  }

  static List<double> mastPositions(ShipStyle s) {
    final h = s.length / 2;
    switch (s.masts) {
      case 1:
        return [h * 0.05];
      case 2:
        return [h * 0.38, -h * 0.28];
      default:
        return [h * 0.5, h * 0.02, -h * 0.48];
    }
  }

  /// Draws the full ship. [billow] (0..1) inflates the sails with speed;
  /// [time] animates the flag.
  static void paint(
    Canvas c,
    ShipStyle s, {
    double billow = 0.5,
    double time = 0,
    bool shadow = true,
  }) {
    final L = s.length, B = s.beam;
    if (shadow) {
      c.save();
      c.translate(4, 7);
      c.drawPath(
        hullPath(L, B, scale: 1.02),
        Paint()..color = const Color(0x40031A2A),
      );
      c.restore();
    }
    c.drawPicture(_hull(s));
    final masts = mastPositions(s);
    final sailFill = Paint()..color = s.sail;
    final sailShade = Paint()
      ..color = Color.lerp(s.sail, const Color(0xFF000000), 0.18)!;
    final trim = Paint()
      ..color = s.sailTrim
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final shadowPaint = Paint()..color = const Color(0x33000000);
    for (var i = 0; i < masts.length; i++) {
      final mx = masts[i];
      final span =
          B *
          (0.72 + (i == masts.length ~/ 2 ? 0.14 : 0.0)) *
          (s.masts == 1 ? 1.1 : 1);
      final bulge = B * (0.18 + 0.32 * billow.clamp(0.0, 1.0));
      final sail = Path()
        ..moveTo(mx - 2, -span)
        ..quadraticBezierTo(mx + bulge * 1.6, 0, mx - 2, span)
        ..quadraticBezierTo(mx + bulge * 0.35, 0, mx - 2, -span)
        ..close();
      // Shadow of the raised sail on the deck adds height.
      c.save();
      c.translate(5, 8);
      c.drawPath(sail, shadowPaint);
      c.restore();
      c.drawPath(sail, sailFill);
      final inner = Path()
        ..moveTo(mx - 1, -span * 0.9)
        ..quadraticBezierTo(mx + bulge * 0.9, 0, mx - 1, span * 0.9)
        ..quadraticBezierTo(mx + bulge * 0.4, 0, mx - 1, -span * 0.9)
        ..close();
      c.drawPath(inner, sailShade);
      c.drawPath(sail, trim);
      // Yard and mast top.
      c.drawLine(
        Offset(mx - 2, -span - 1),
        Offset(mx - 2, span + 1),
        Paint()
          ..color = const Color(0xFF5A3A1E)
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round,
      );
      c.drawCircle(
        Offset(mx, 0),
        3.2,
        Paint()..color = const Color(0xFF6B4423),
      );
      c.drawCircle(
        Offset(mx, 0),
        1.6,
        Paint()..color = const Color(0xFF9C6B3C),
      );
    }
    // Flag on the aft mast, fluttering backward.
    final fx = masts.last - 3;
    final wave = math.sin(time * 9) * 2.2;
    final flag = Path()
      ..moveTo(fx, -1.8)
      ..quadraticBezierTo(fx - 7, -2.5 + wave, fx - 14, -1 + wave * 1.3)
      ..lineTo(fx - 14, 5 + wave * 1.3)
      ..quadraticBezierTo(fx - 7, 4 + wave, fx, 3.2)
      ..close();
    c.drawPath(flag, Paint()..color = s.flag);
    c.drawCircle(
      Offset(fx - 7, 1.5 + wave),
      1.4,
      Paint()..color = const Color(0xFFF2F2F2),
    );
  }
}
