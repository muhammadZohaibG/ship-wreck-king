import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/ship_definition.dart';
import 'palette.dart';
import 'side_ship_painter.dart';

/// Sunny pirate harbour behind the dockyard: sky and clouds, a castle on a
/// cliff with a waterfall, distant ships, turquoise water, the player's
/// ship moored in the middle and a wooden pier with a crane, swinging
/// cargo, lanterns, barrels, crates, a palm and gulls.
class HarborScenePainter extends CustomPainter {
  HarborScenePainter({required this.time, required this.ship})
    : super(repaint: time);

  final ValueListenable<double> time;
  final ShipStyle ship;
  final Paint _p = Paint();

  static double _h(int i) => ((i * 2654435761) & 0xffff) / 0xffff;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final w = size.width, h = size.height;
    final horizon = h * 0.40;

    _sky(canvas, w, horizon, t);
    _mountains(canvas, w, horizon);
    _castle(canvas, w, horizon, t);
    _sea(canvas, w, h, horizon, t);
    _distantShips(canvas, w, horizon, t);
    _ship(canvas, w, h, t);
    _pier(canvas, w, h, t);
    _palm(canvas, w, h, t);
    _gulls(canvas, w, h, t);
  }

  void _sky(Canvas c, double w, double hz, double t) {
    final r = Rect.fromLTWH(0, 0, w, hz + 2);
    _p.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF2E7FD6), Color(0xFF6FB7EE), Color(0xFFCDE9F7)],
      stops: [0, 0.6, 1],
    ).createShader(r);
    c.drawRect(r, _p);
    // Sun glow, upper right.
    _p.shader =
        RadialGradient(
          colors: [
            const Color(0xFFFFF4C8).withValues(alpha: 0.9),
            const Color(0xFFFFE08A).withValues(alpha: 0.25),
            Colors.transparent,
          ],
          stops: const [0, 0.3, 1],
        ).createShader(
          Rect.fromCircle(center: Offset(w * 0.8, hz * 0.3), radius: w * 0.5),
        );
    c.drawCircle(Offset(w * 0.8, hz * 0.3), w * 0.5, _p);
    _p.shader = null;
    // Fluffy clouds drifting.
    for (var i = 0; i < 6; i++) {
      final cx = ((_h(i) + t * 0.004 * (1 + i % 3)) % 1.3 - 0.15) * w;
      final cy = hz * (0.12 + _h(i + 7) * 0.5);
      final cw = w * (0.22 + _h(i + 3) * 0.2);
      for (var k = 0; k < 5; k++) {
        final ox = (k - 2) * cw * 0.2;
        final r = cw * (0.16 + (k == 2 ? 0.08 : 0) + (k % 2) * 0.03);
        _p.color = const Color(0xFFDDE8F2);
        c.drawCircle(Offset(cx + ox, cy + r * 0.25), r, _p);
        _p.color = Colors.white;
        c.drawCircle(Offset(cx + ox - r * 0.1, cy), r * 0.92, _p);
      }
    }
  }

  void _mountains(Canvas c, double w, double hz) {
    for (final (x0, peak, col) in [
      (-0.1, 0.55, const Color(0xFF7FA9C2)),
      (0.12, 0.42, const Color(0xFF5E8EA8)),
    ]) {
      final path = Path()..moveTo(w * x0, hz);
      path.lineTo(w * (x0 + 0.12), hz * peak);
      path.lineTo(w * (x0 + 0.2), hz * (peak + 0.12));
      path.lineTo(w * (x0 + 0.3), hz * (peak - 0.05));
      path.lineTo(w * (x0 + 0.45), hz);
      path.close();
      _p.color = col;
      c.drawPath(path, _p);
    }
  }

  void _castle(Canvas c, double w, double hz, double t) {
    // Cliff.
    final cliff = Path()
      ..moveTo(w * 0.55, hz + 4)
      ..cubicTo(w * 0.62, hz * 0.62, w * 0.7, hz * 0.5, w * 0.78, hz * 0.48)
      ..lineTo(w * 1.05, hz * 0.44)
      ..lineTo(w * 1.05, hz + 4)
      ..close();
    _p.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF8E9A7E), Color(0xFF5D6B55)],
    ).createShader(Rect.fromLTWH(w * 0.55, hz * 0.44, w * 0.5, hz * 0.6));
    c.drawPath(cliff, _p);
    _p.shader = null;
    // Greenery.
    _p.color = const Color(0xFF3F8A3E);
    for (var i = 0; i < 9; i++) {
      c.drawCircle(
        Offset(w * (0.6 + i * 0.05), hz * (0.62 + _h(i + 40) * 0.25)),
        w * (0.025 + _h(i + 50) * 0.02),
        _p,
      );
    }
    // Waterfall.
    for (var k = 0; k < 3; k++) {
      final x = w * (0.86 + k * 0.012);
      final off = (t * 60 + k * 17) % 20;
      _p.color = Colors.white.withValues(alpha: 0.8 - k * 0.15);
      for (var y = hz * 0.62 + off; y < hz; y += 20) {
        c.drawRect(Rect.fromLTWH(x, y, 3, 12), _p);
      }
    }
    // Castle walls and towers.
    const stone = Color(0xFFD9CDB2), shade = Color(0xFFB3A585);
    _p.color = stone;
    c.drawRect(Rect.fromLTWH(w * 0.72, hz * 0.32, w * 0.24, hz * 0.18), _p);
    for (final (x, top, tw) in [
      (0.7, 0.18, 0.05),
      (0.79, 0.08, 0.06),
      (0.88, 0.14, 0.05),
      (0.95, 0.22, 0.04),
    ]) {
      final r = Rect.fromLTWH(w * x, hz * top, w * tw, hz * (0.5 - top));
      _p.color = stone;
      c.drawRect(r, _p);
      _p.color = shade;
      c.drawRect(
        Rect.fromLTWH(r.right - r.width * 0.3, r.top, r.width * 0.3, r.height),
        _p,
      );
      // Conical roof and flag.
      _p.color = const Color(0xFF6E7F99);
      c.drawPath(
        Path()
          ..moveTo(r.left - 2, r.top)
          ..lineTo(r.center.dx, r.top - r.width * 1.3)
          ..lineTo(r.right + 2, r.top)
          ..close(),
        _p,
      );
      _p.color = const Color(0xFF151515);
      c.drawRect(
        Rect.fromLTWH(r.center.dx, r.top - r.width * 1.8, 1.5, r.width * 0.6),
        _p,
      );
      c.drawRect(
        Rect.fromLTWH(
          r.center.dx + 1.5,
          r.top - r.width * 1.8,
          r.width * 0.45,
          r.width * 0.3,
        ),
        _p,
      );
      // Windows.
      _p.color = const Color(0xFF3E3A33);
      c.drawRect(
        Rect.fromLTWH(
          r.left + r.width * 0.35,
          r.top + r.height * 0.25,
          r.width * 0.25,
          r.width * 0.4,
        ),
        _p,
      );
    }
  }

  void _sea(Canvas c, double w, double h, double hz, double t) {
    final r = Rect.fromLTWH(0, hz, w, h - hz);
    _p.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF3FB8D6), Color(0xFF1E8FB8), Color(0xFF0E5A86)],
      stops: [0, 0.35, 1],
    ).createShader(r);
    c.drawRect(r, _p);
    _p.shader = null;
    // Sun sparkles and ripples.
    for (var i = 0; i < 80; i++) {
      final x = _h(i) * w;
      final y = hz + 4 + _h(i + 11) * (h - hz) * 0.6;
      final tw = math.sin(t * 2.5 + i * 1.7);
      if (tw < 0.3) continue;
      _p.color = Colors.white.withValues(alpha: 0.75 * (tw - 0.3));
      final len = 4 + (y - hz) * 0.05;
      c.drawRect(
        Rect.fromCenter(center: Offset(x, y), width: len, height: 1.5),
        _p,
      );
    }
    final ripple = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: 0.18);
    for (var row = 0; row < 8; row++) {
      final y = hz + (row + 1) * (h - hz) * 0.06;
      final path = Path()..moveTo(0, y);
      for (var x = 0.0; x <= w + 8; x += 8) {
        path.lineTo(x, y + math.sin(x / 26 + t * 1.2 + row) * (1 + row * 0.4));
      }
      c.drawPath(path, ripple);
    }
  }

  void _distantShips(Canvas c, double w, double hz, double t) {
    for (final (x, s, flip) in [(0.15, 0.17, false), (0.9, 0.2, true)]) {
      c.save();
      c.translate(w * x, hz + w * 0.035 + math.sin(t + x * 9) * 1.5);
      if (flip) c.scale(-1, 1);
      SideShipPainter.paint(
        c,
        width: w * s,
        time: t,
        hull: const Color(0xFF3A2A1E),
        hullDark: const Color(0xFF1E140C),
        sail: const Color(0xFF1C1B1D),
        trim: const Color(0xFF3A3530),
        flag: const Color(0xFF111111),
      );
      c.restore();
    }
  }

  void _ship(Canvas c, double w, double h, double t) {
    final shipW = math.min(w * 0.6, h * 0.3);
    final cx = w * 0.52, cy = h * 0.5 + math.sin(t * 1.1) * 3;
    c.save();
    c.translate(cx, cy);
    c.rotate(math.sin(t * 0.8) * 0.012);
    c.scale(-1, 1); // bow to the right
    SideShipPainter.paint(
      c,
      width: shipW,
      time: t,
      hull: ship.hull,
      hullDark: ship.hullDark,
      sail: ship.sail,
      trim: ship.goldTrim ? Palette.gold : ship.sailTrim,
      flag: ship.flag,
    );
    c.restore();
    // Water lapping at the hull.
    final u = shipW / 100;
    final top = cy + 16 * u;
    final wave = Path()..moveTo(cx - 60 * u, top);
    for (var x = -60.0; x <= 60; x += 4) {
      wave.lineTo(cx + x * u, top + math.sin(x * 0.3 + t * 2.4) * 1.6 * u);
    }
    wave
      ..lineTo(cx + 60 * u, top + 14 * u)
      ..lineTo(cx - 60 * u, top + 14 * u)
      ..close();
    _p.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        const Color(0xFF2A9CC4).withValues(alpha: 0.95),
        const Color(0xFF1E8FB8).withValues(alpha: 0),
      ],
    ).createShader(Rect.fromLTWH(cx - 60 * u, top, 120 * u, 14 * u));
    c.drawPath(wave, _p);
    _p.shader = null;
    // Foam at the bow.
    _p.color = Colors.white.withValues(alpha: 0.6);
    for (var k = 0; k < 6; k++) {
      final a = t * 3 + k;
      c.drawCircle(
        Offset(cx + (50 + k * 2) * u, top + math.sin(a) * 2 * u),
        (1.5 + (k % 3)) * u,
        _p,
      );
    }
  }

  void _pier(Canvas c, double w, double h, double t) {
    final deckTop = h * 0.66;
    // Planked deck in perspective.
    final deck = Path()
      ..moveTo(-w * 0.1, deckTop + h * 0.04)
      ..lineTo(w * 0.62, deckTop)
      ..lineTo(w * 1.1, h)
      ..lineTo(-w * 0.1, h)
      ..close();
    _p.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFA9773F), Color(0xFF6B4423)],
    ).createShader(Rect.fromLTWH(0, deckTop, w, h - deckTop));
    c.drawPath(deck, _p);
    _p.shader = null;
    final seam = Paint()
      ..color = const Color(0xFF4A2C12).withValues(alpha: 0.6)
      ..strokeWidth = 1.4;
    for (var i = 1; i < 12; i++) {
      final f = i / 12;
      c.drawLine(
        Offset(-w * 0.1 + f * w * 0.72, deckTop + h * 0.04 - f * h * 0.04),
        Offset(-w * 0.1 + f * w * 1.2, h),
        seam,
      );
    }
    // Rope railing with posts along the water edge.
    final post = Paint()..color = const Color(0xFF5A3A1E);
    final rope = Paint()
      ..color = const Color(0xFFC9A46C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    Offset? last;
    for (var i = 0; i < 6; i++) {
      final x = w * (0.02 + i * 0.12);
      final y = deckTop + h * 0.04 - (x / (w * 0.72)) * h * 0.04;
      c.drawRect(Rect.fromLTWH(x - 4, y - h * 0.045, 8, h * 0.05), post);
      final top = Offset(x, y - h * 0.04);
      if (last != null) {
        c.drawPath(
          Path()
            ..moveTo(last.dx, last.dy)
            ..quadraticBezierTo(
              (last.dx + top.dx) / 2,
              top.dy + 10,
              top.dx,
              top.dy,
            ),
          rope,
        );
      }
      last = top;
    }
    // Crane with swinging cargo, left.
    final base = Offset(w * 0.1, deckTop + h * 0.02);
    final beam = Paint()..color = const Color(0xFF6B4423);
    c.drawRect(
      Rect.fromLTWH(base.dx - 6, h * 0.36, 12, base.dy - h * 0.36),
      beam,
    );
    c.save();
    c.translate(base.dx, h * 0.37);
    c.rotate(-0.55);
    c.drawRect(Rect.fromLTWH(0, -5, w * 0.16, 10), beam);
    final tip = Offset(w * 0.16, 0);
    c.restore();
    final tipG = Offset(
      base.dx + math.cos(-0.55) * tip.dx,
      h * 0.37 + math.sin(-0.55) * tip.dx,
    );
    final sway = math.sin(t * 1.3) * 0.12;
    final cargo =
        tipG + Offset(math.sin(sway) * h * 0.09, math.cos(sway) * h * 0.09);
    c.drawLine(
      tipG,
      cargo,
      Paint()
        ..color = const Color(0xFF2B1D12)
        ..strokeWidth = 1.6,
    );
    c.save();
    c.translate(cargo.dx, cargo.dy);
    c.rotate(sway);
    _p.color = const Color(0xFF8B5A2B);
    c.drawRect(
      Rect.fromCenter(center: const Offset(0, 12), width: 30, height: 24),
      _p,
    );
    _p.color = const Color(0xFF5A3A1E);
    c.drawRect(
      Rect.fromCenter(center: const Offset(0, 12), width: 30, height: 3),
      _p,
    );
    c.drawRect(
      Rect.fromCenter(center: const Offset(0, 12), width: 3, height: 24),
      _p,
    );
    c.restore();
    // Red skull banner on the crane post.
    final flutter = math.sin(t * 2) * 3;
    final banner = Path()
      ..moveTo(base.dx + 6, h * 0.42)
      ..lineTo(base.dx + 40, h * 0.42)
      ..lineTo(base.dx + 40 + flutter, h * 0.5)
      ..lineTo(base.dx + 23, h * 0.48)
      ..lineTo(base.dx + 6 + flutter, h * 0.5)
      ..close();
    _p.color = const Color(0xFFB0221C);
    c.drawPath(banner, _p);
    _p.color = const Color(0xFFEDE4D0);
    c.drawCircle(Offset(base.dx + 23, h * 0.452), 5, _p);
    // Lantern posts with flickering glow.
    for (final x in [0.28, 0.6]) {
      final px = w * x, py = deckTop - h * 0.03;
      c.drawRect(Rect.fromLTWH(px - 3, py, 6, h * 0.06), post);
      final flick = 0.75 + 0.25 * math.sin(t * 9 + x * 10);
      _p.shader = RadialGradient(
        colors: [
          const Color(0xFFFFC46B).withValues(alpha: 0.55 * flick),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: Offset(px, py - 6), radius: 40));
      c.drawCircle(Offset(px, py - 6), 40, _p);
      _p.shader = null;
      _p.color = const Color(0xFFFFD28A);
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(px, py - 6), width: 12, height: 16),
          const Radius.circular(3),
        ),
        _p,
      );
    }
    // Barrels and crates.
    for (final (x, y, s) in [
      (0.05, 0.75, 1.1),
      (0.16, 0.77, 0.9),
      (0.42, 0.72, 0.8),
    ]) {
      _barrel(c, Offset(w * x, h * y), w * 0.06 * s);
    }
    for (final (x, y, s) in [(0.28, 0.76, 1.0), (0.33, 0.73, 0.75)]) {
      final r = Rect.fromCenter(
        center: Offset(w * x, h * y),
        width: w * 0.12 * s,
        height: w * 0.1 * s,
      );
      _p.color = const Color(0xFF8B5A2B);
      c.drawRect(r, _p);
      final edge = Paint()
        ..color = const Color(0xFF4A2C12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      c.drawRect(r, edge);
      c.drawLine(r.topLeft, r.bottomRight, edge);
      c.drawLine(r.topRight, r.bottomLeft, edge);
    }
    // Cannon on the pier, right.
    c.save();
    c.translate(w * 0.82, h * 0.74);
    c.rotate(-0.25);
    final barrel = RRect.fromRectAndRadius(
      Rect.fromLTWH(-w * 0.12, -w * 0.045, w * 0.26, w * 0.09),
      Radius.circular(w * 0.03),
    );
    _p.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF6A6460), Color(0xFF26221F), Color(0xFF0C0A09)],
    ).createShader(barrel.outerRect);
    c.drawRRect(barrel, _p);
    _p.shader = null;
    _p.color = const Color(0xFF050404);
    c.drawCircle(Offset(w * 0.14, 0), w * 0.03, _p);
    c.restore();
    _p.color = const Color(0xFF5A3A1E);
    c.drawRect(Rect.fromLTWH(w * 0.72, h * 0.75, w * 0.2, h * 0.03), _p);
    _p.color = const Color(0xFF2B1D12);
    c.drawCircle(Offset(w * 0.75, h * 0.785), w * 0.03, _p);
    c.drawCircle(Offset(w * 0.89, h * 0.785), w * 0.03, _p);
  }

  void _barrel(Canvas c, Offset at, double r) {
    final rect = Rect.fromCenter(center: at, width: r * 1.6, height: r * 2);
    _p.shader = const LinearGradient(
      colors: [Color(0xFF6B4423), Color(0xFFA9773F), Color(0xFF6B4423)],
    ).createShader(rect);
    c.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(r * 0.4)), _p);
    _p.shader = null;
    _p.color = const Color(0xFF3A2A1E);
    for (final f in [0.22, 0.78]) {
      c.drawRect(
        Rect.fromLTWH(rect.left, rect.top + rect.height * f - 2, rect.width, 4),
        _p,
      );
    }
  }

  void _palm(Canvas c, double w, double h, double t) {
    final base = Offset(-w * 0.02, h * 0.42);
    final top = Offset(w * 0.12, h * 0.12);
    c.drawPath(
      Path()
        ..moveTo(base.dx, base.dy)
        ..quadraticBezierTo(w * 0.1, h * 0.3, top.dx, top.dy),
      Paint()
        ..color = const Color(0xFF7A5A34)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10,
    );
    final sway = math.sin(t * 0.9) * 0.05;
    for (var k = 0; k < 7; k++) {
      final a = -math.pi + k * 0.5 + sway;
      final end =
          top + Offset(math.cos(a), math.sin(a) * 0.6 + 0.35) * w * 0.22;
      final ctrl =
          top + Offset(math.cos(a), math.sin(a) * 0.6 - 0.2) * w * 0.12;
      c.drawPath(
        Path()
          ..moveTo(top.dx, top.dy)
          ..quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy)
          ..quadraticBezierTo(ctrl.dx + 6, ctrl.dy + 10, top.dx, top.dy + 4),
        Paint()
          ..color = k.isEven
              ? const Color(0xFF2E7D32)
              : const Color(0xFF43A047),
      );
    }
  }

  void _gulls(Canvas c, double w, double h, double t) {
    final wing = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final x = ((_h(i + 90) + t * 0.02 * (1 + i % 2)) % 1.2 - 0.1) * w;
      final y = h * (0.12 + _h(i + 95) * 0.15) + math.sin(t * 1.5 + i) * 6;
      final flap = math.sin(t * 7 + i) * 4;
      c.drawPath(
        Path()
          ..moveTo(x - 9, y - flap)
          ..quadraticBezierTo(x - 4, y - 4, x, y)
          ..quadraticBezierTo(x + 4, y - 4, x + 9, y - flap),
        wing,
      );
    }
  }

  @override
  bool shouldRepaint(HarborScenePainter old) => old.ship != ship;
}
