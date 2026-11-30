import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/app_theme.dart';
import '../art/emblem_painter.dart';
import '../art/palette.dart';

/// Original Ship Wreck King logo: crowned-skull crest above 3D gold
/// lettering on a weathered plank banner bound with rope.
class GameLogo extends StatelessWidget {
  const GameLogo({super.key, this.width = 320, this.glow = 0});

  final double width;
  final double glow;

  @override
  Widget build(BuildContext context) {
    final w = width;
    return SizedBox(
      width: w,
      height: w * 0.78,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            top: w * 0.36,
            left: w * 0.02,
            right: w * 0.02,
            height: w * 0.4,
            child: CustomPaint(painter: _PlankBannerPainter()),
          ),
          Positioned(
            top: 0,
            width: w * 0.36,
            height: w * 0.36,
            child: CustomPaint(painter: EmblemPainter(glow: glow)),
          ),
          Positioned(
            top: w * 0.31,
            child: _GoldWord('SHIP WRECK', size: w * 0.135),
          ),
          Positioned(
            top: w * 0.46,
            child: _GoldWord('KING', size: w * 0.215, wide: true),
          ),
        ],
      ),
    );
  }
}

class _GoldWord extends StatelessWidget {
  const _GoldWord(this.text, {required this.size, this.wide = false});

  final String text;
  final double size;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontFamily: Fonts.display,
      fontSize: size,
      letterSpacing: wide ? size * 0.08 : size * 0.02,
      height: 1.0,
    );
    final depth = (size * 0.09).clamp(2.0, 8.0);
    return Stack(
      children: [
        // Extruded 3D depth.
        for (var i = depth.round(); i > 0; i--)
          Transform.translate(
            offset: Offset(0, i.toDouble()),
            child: Text(
              text,
              style: style.copyWith(
                color: Color.lerp(
                  const Color(0xFF7A4A0E),
                  Palette.ink,
                  i / depth,
                ),
              ),
            ),
          ),
        Text(
          text,
          style: style.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = size * 0.13
              ..strokeJoin = StrokeJoin.round
              ..color = Palette.ink,
          ),
        ),
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (r) => Palette.goldGradient.createShader(r),
          child: Text(text, style: style.copyWith(color: Colors.white)),
        ),
        // Shine.
        ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: 0.42,
            child: Text(
              text,
              style: style.copyWith(
                color: Colors.white.withValues(alpha: 0.28),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PlankBannerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rnd = math.Random(4);
    final planks = [
      Rect.fromLTWH(w * 0.08, h * 0.08, w * 0.84, h * 0.3),
      Rect.fromLTWH(w * 0.02, h * 0.4, w * 0.96, h * 0.36),
    ];
    for (final r in planks) {
      final tilt = (rnd.nextDouble() - 0.5) * 0.04;
      canvas.save();
      canvas.translate(r.center.dx, r.center.dy);
      canvas.rotate(tilt);
      final rr = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: r.width, height: r.height),
        Radius.circular(h * 0.05),
      );
      canvas.drawRRect(
        rr.shift(const Offset(0, 5)),
        Paint()..color = const Color(0x88000000),
      );
      canvas.drawRRect(
        rr,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Palette.woodLight, Palette.wood, Palette.woodDark],
          ).createShader(rr.outerRect),
      );
      final grain = Paint()
        ..color = Palette.woodDark.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      for (var i = 1; i < 4; i++) {
        final y = rr.top + rr.height * i / 4;
        canvas.drawPath(
          Path()
            ..moveTo(rr.left + 6, y)
            ..cubicTo(
              rr.left + rr.width * 0.3,
              y - 3,
              rr.left + rr.width * 0.6,
              y + 3,
              rr.right - 6,
              y,
            ),
          grain,
        );
      }
      canvas.drawRRect(
        rr,
        Paint()
          ..color = Palette.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
      // Nails.
      for (final x in [rr.left + 10, rr.right - 10]) {
        canvas.drawCircle(
          Offset(x, 0),
          3,
          Paint()..color = const Color(0xFF6E6E6E),
        );
        canvas.drawCircle(
          Offset(x - 0.8, -0.8),
          1.2,
          Paint()..color = const Color(0xFFCFCFCF),
        );
      }
      canvas.restore();
    }
    // Rope bindings.
    final rope = Paint()
      ..color = Palette.rope
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round;
    final ropeDark = Paint()
      ..color = const Color(0xFF8A6A3A)
      ..strokeWidth = 1.2;
    for (final x in [w * 0.16, w * 0.84]) {
      for (var i = 0; i < 4; i++) {
        final y = h * 0.12 + i * 5.0;
        canvas.drawLine(Offset(x - 7, y), Offset(x + 7, y + 4), rope);
        canvas.drawLine(
          Offset(x - 7, y + 1.5),
          Offset(x + 7, y + 5.5),
          ropeDark,
        );
      }
      for (var i = 0; i < 4; i++) {
        final y = h * 0.46 + i * 5.0;
        canvas.drawLine(Offset(x - 7, y), Offset(x + 7, y + 4), rope);
        canvas.drawLine(
          Offset(x - 7, y + 1.5),
          Offset(x + 7, y + 5.5),
          ropeDark,
        );
      }
    }
    // Wave swoosh beneath.
    final wave = Path()..moveTo(w * 0.05, h * 0.86);
    for (var i = 0; i < 6; i++) {
      final x0 = w * 0.05 + i * w * 0.15;
      wave.quadraticBezierTo(x0 + w * 0.075, h * 0.74, x0 + w * 0.15, h * 0.86);
    }
    canvas.drawPath(
      wave,
      Paint()
        ..color = Palette.turquoise
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      wave.shift(const Offset(0, 6)),
      Paint()
        ..color = Palette.foam.withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
