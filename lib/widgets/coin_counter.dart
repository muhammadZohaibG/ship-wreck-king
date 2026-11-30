import 'package:flutter/material.dart';

import '../art/palette.dart';
import 'game_text.dart';

/// Painted gold doubloon.
class CoinIcon extends StatelessWidget {
  const CoinIcon({super.key, this.size = 22});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: CoinPainter());
}

class CoinPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = size.center(Offset.zero);
    canvas.drawCircle(
      c.translate(0, r * 0.12),
      r,
      Paint()..color = const Color(0xFF8A5A00),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.4),
          colors: [Palette.goldLight, Palette.gold, Palette.goldDeep],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawCircle(
      c,
      r * 0.72,
      Paint()
        ..color = Palette.goldDeep
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.12,
    );
    // Small crown emboss.
    final s = r * 0.42;
    final crown = Path()
      ..moveTo(c.dx - s, c.dy + s * 0.5)
      ..lineTo(c.dx - s, c.dy - s * 0.4)
      ..lineTo(c.dx - s * 0.45, c.dy)
      ..lineTo(c.dx, c.dy - s * 0.7)
      ..lineTo(c.dx + s * 0.45, c.dy)
      ..lineTo(c.dx + s, c.dy - s * 0.4)
      ..lineTo(c.dx + s, c.dy + s * 0.5)
      ..close();
    canvas.drawPath(crown, Paint()..color = Palette.goldDeep);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Pill showing a coin balance.
class CoinCounter extends StatelessWidget {
  const CoinCounter({super.key, required this.coins, this.size = 18});

  final int coins;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: size * 0.6,
        vertical: size * 0.25,
      ),
      decoration: BoxDecoration(
        color: const Color(0xC0071827),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: const Color(0xB3FFC247)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CoinIcon(size: size * 1.25),
          SizedBox(width: size * 0.4),
          TweenAnimationBuilder<double>(
            tween: Tween(end: coins.toDouble()),
            duration: const Duration(milliseconds: 500),
            builder: (_, v, _) => DisplayText(
              formatNumber(v.round()),
              size: size,
              color: const Color(0xFFFFE6A0),
              strokeColor: const Color(0xFF071827),
            ),
          ),
        ],
      ),
    );
  }
}

String formatNumber(int n) {
  final s = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return n < 0 ? '-$b' : b.toString();
}
