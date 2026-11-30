import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../art/top_ship_painter.dart';
import '../models/ship_definition.dart';

/// Static top-down ship picture pointing up, scaled to fit.
class ShipPreview extends StatelessWidget {
  const ShipPreview({
    super.key,
    required this.style,
    this.size = 120,
    this.locked = false,
  });

  final ShipStyle style;
  final double size;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final child = CustomPaint(
      size: Size.square(size),
      painter: _ShipPreviewPainter(style),
    );
    if (!locked) return child;
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix([
        0.25, 0.25, 0.25, 0, 0, //
        0.25, 0.25, 0.25, 0, 0,
        0.25, 0.25, 0.3, 0, 0,
        0, 0, 0, 0.8, 0,
      ]),
      child: child,
    );
  }
}

class _ShipPreviewPainter extends CustomPainter {
  _ShipPreviewPainter(this.style);

  final ShipStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.height / (style.length * 1.35);
    canvas.save();
    canvas.translate(
      size.width / 2,
      size.height / 2 + style.length * 0.06 * scale,
    );
    canvas.scale(scale);
    canvas.rotate(-math.pi / 2);
    TopShipPainter.paint(canvas, style, billow: 0.7);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ShipPreviewPainter old) => old.style != style;
}
