import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../camera3d.dart';

/// Rising, fading text (damage numbers and coin rewards). The paragraph is
/// laid out once on creation.
class FloatingText extends PositionComponent {
  FloatingText(
    String text, {
    required Vector2 at,
    required Color color,
    double size = 16,
    this.billboard = false,
  }) : _painter = TextPainter(
         text: TextSpan(
           text: text,
           style: TextStyle(
             fontFamily: 'Lilita',
             fontSize: size,
             color: color,
             shadows: const [
               Shadow(
                 color: Color(0xFF000000),
                 blurRadius: 3,
                 offset: Offset(1, 1),
               ),
             ],
           ),
         ),
         textDirection: TextDirection.ltr,
       )..layout(),
       super(position: at, priority: billboard ? 600 : 8);

  /// Stands up off the sea plane, facing the camera, and rises upward.
  final bool billboard;
  double _rise = 0;

  final TextPainter _painter;
  double _t = 0;
  static const double duration = 1.0;
  final Paint _layer = Paint();

  @override
  void update(double dt) {
    _t += dt;
    if (billboard) {
      _rise += 38 * dt;
    } else {
      position.y -= 38 * dt;
    }
    if (_t >= duration) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    if (billboard) {
      Camera3D.standUp(canvas);
      canvas.translate(0, -18 - _rise);
    }
    final a = (1 - _t / duration).clamp(0.0, 1.0);
    final off = Offset(-_painter.width / 2, -_painter.height / 2);
    if (a < 0.98) {
      _layer.color = Color.fromRGBO(255, 255, 255, a);
      canvas.saveLayer(off & Size(_painter.width, _painter.height), _layer);
      _painter.paint(canvas, off);
      canvas.restore();
    } else {
      _painter.paint(canvas, off);
    }
  }

  @override
  void onRemove() {
    _painter.dispose();
    super.onRemove();
  }
}
