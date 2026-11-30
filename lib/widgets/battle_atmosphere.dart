import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Motion layered over the loading-screen artwork so the still picture
/// becomes a living sea battle: glowing embers rising, cannon smoke
/// drifting, muzzle flashes from the enemy broadside, a flickering lantern,
/// driving rain and the odd lightning flash. Placement follows a typical
/// composition (enemy ship centre-right, lantern upper left, moon upper
/// right) but reads well over any dark battle scene.
class BattleAtmospherePainter extends CustomPainter {
  BattleAtmospherePainter(this.time) : super(repaint: time);

  final ValueNotifier<double> time;
  final Paint _p = Paint();

  static double _h(int i) => ((i * 2654435761) & 0xffff) / 0xffff;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final w = size.width, h = size.height;

    // Lightning: a cold flash every ~7 s.
    final strike = t % 7.3;
    final bolt = strike < 0.1
        ? 1 - strike / 0.1
        : (strike > 0.18 && strike < 0.26)
        ? 0.5 * (1 - (strike - 0.18) / 0.08)
        : 0.0;
    if (bolt > 0) {
      _p.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFFCFE6FF).withValues(alpha: 0.35 * bolt),
          Colors.transparent,
        ],
      ).createShader(Offset.zero & Size(w, h * 0.6));
      canvas.drawRect(Rect.fromLTWH(0, 0, w, h * 0.6), _p);
      _p.shader = null;
    }

    // Lantern flicker, upper left.
    final flick = 0.75 + 0.15 * math.sin(t * 13) + 0.1 * math.sin(t * 29 + 1.3);
    _glow(
      canvas,
      Offset(w * 0.13, h * 0.26),
      w * 0.22,
      const Color(0xFFFFA240),
      0.32 * flick,
    );

    // Enemy broadside: muzzle flashes along the hull, one after another.
    for (var k = 0; k < 4; k++) {
      final phase = (t * 0.55 + k * 0.23) % 1.0;
      if (phase > 0.12) continue;
      final f = 1 - phase / 0.12;
      final c = Offset(w * (0.42 + k * 0.12), h * 0.578);
      _glow(canvas, c, w * 0.14 * (0.6 + f), const Color(0xFFFF8A2A), 0.75 * f);
      _p.color = Colors.white.withValues(alpha: 0.85 * f);
      canvas.drawCircle(c, w * 0.012 * (1 + f), _p);
    }
    // The foreground gun answers every few seconds; its flash lights the
    // whole deck.
    final gun = (t % 4.6) / 4.6;
    if (gun < 0.06) {
      final f = 1 - gun / 0.06;
      _glow(
        canvas,
        Offset(w * 0.75, h * 0.66),
        w * 0.5,
        const Color(0xFFFF7A1A),
        0.55 * f,
      );
      _p.color = const Color(0xFFFFB066).withValues(alpha: 0.12 * f);
      canvas.drawRect(Offset.zero & size, _p);
    }

    // Cannon smoke drifting left across the water.
    for (var i = 0; i < 9; i++) {
      final life = (t * 0.06 + _h(i)) % 1.0;
      final x = w * (0.95 - life * 0.75) + math.sin(t * 0.4 + i) * 10;
      final y = h * (0.44 + _h(i + 9) * 0.22) - life * h * 0.05;
      final r = w * (0.08 + life * 0.14);
      _p
        ..color = const Color(0xFFB9B2A8)
            .withValues(alpha: 0.16 * math.sin(life * math.pi))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);
      canvas.drawCircle(Offset(x, y), r, _p);
    }
    _p.maskFilter = null;

    // Embers rising from the burning deck and guns.
    for (var i = 0; i < 70; i++) {
      final speed = 0.05 + _h(i + 3) * 0.09;
      final life = (t * speed + _h(i)) % 1.0;
      final x0 = w * (0.3 + _h(i + 17) * 0.75);
      final x = x0 + math.sin(t * 1.3 + i) * 14 - life * w * 0.12;
      final y = h * (0.95 - life * 0.75);
      final a = (1 - life) * (0.5 + 0.5 * math.sin(t * 8 + i));
      _p.color = Color.lerp(
        const Color(0xFFFFE08A),
        const Color(0xFFFF5A1F),
        life,
      )!.withValues(alpha: a.clamp(0.0, 1.0));
      canvas.drawCircle(Offset(x, y), 0.8 + _h(i + 29) * 1.8, _p);
    }

    // Driving rain.
    _p
      ..color = const Color(0xFFCFE3F0).withValues(alpha: 0.18)
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 90; i++) {
      final speed = 700 + _h(i + 41) * 300;
      final x0 = _h(i + 7) * (w + 140);
      final y = (_h(i + 13) * h + t * speed) % (h + 40) - 20;
      final x = (x0 - y * 0.25) % (w + 140) - 20;
      canvas.drawLine(Offset(x, y), Offset(x - 5, y + 20), _p);
    }

    // Shade top and bottom so the logo and loading bar stay readable.
    _p.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0xB3020910),
        Color(0x00020910),
        Color(0x00020910),
        Color(0xD9020910),
      ],
      stops: [0, 0.32, 0.72, 1],
    ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, _p);
    _p.shader = RadialGradient(
      radius: 1.0,
      colors: const [Color(0x00000000), Color(0x99000000)],
      stops: const [0.6, 1],
    ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, _p);
    _p.shader = null;
  }

  void _glow(Canvas c, Offset at, double r, Color color, double a) {
    if (a <= 0) return;
    _p.shader = RadialGradient(
      colors: [
        color.withValues(alpha: a.clamp(0.0, 1.0)),
        Colors.transparent,
      ],
    ).createShader(Rect.fromCircle(center: at, radius: r));
    c.drawCircle(at, r, _p);
    _p.shader = null;
  }

  @override
  bool shouldRepaint(BattleAtmospherePainter old) => false;
}
