import 'dart:ui';

import 'package:flame/components.dart';

import '../../art/ship_25d_painter.dart';

/// Screen-space light pass over the battle: warm sunlight from the upper
/// left, a cool shadowed lower right and a soft vignette, so the sea reads
/// as lit by a real sun rather than flat colour.
class ColorGrade extends PositionComponent with HasGameReference {
  ColorGrade({this.stormy = false}) : super(priority: 1000);

  final bool stormy;
  final Paint _p = Paint();
  Size _size = Size.zero;
  Shader? _light, _vignette;

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _size = Size(size.x, size.y);
    final r = Offset.zero & _size;
    _light = Gradient.linear(
      r.topLeft,
      r.bottomRight,
      stormy
          ? const [Color(0x14B8D8E0), Color(0x00000000), Color(0x40020A12)]
          : const [Color(0x1FFFE2B0), Color(0x00000000), Color(0x33031424)],
      const [0, 0.5, 1],
    );
    _vignette = Gradient.radial(
      r.center,
      _size.longestSide * 0.62,
      const [Color(0x00000000), Color(0x00000000), Color(0x40020B14)],
      const [0, 0.55, 1],
    );
  }

  @override
  void render(Canvas canvas) {
    if (_size.isEmpty) return;
    final r = Offset.zero & _size;
    // Heavy cloud takes the colour out of the day.
    final cloud = SceneLight.overcast;
    if (cloud > 0.01) {
      _p.color = Color.fromRGBO(70, 88, 102, 0.24 * cloud);
      canvas.drawRect(r, _p);
    }
    // Golden hour: warm orange wash.
    final warm = SceneLight.warm;
    if (warm > 0.01) {
      _p.color = Color.fromRGBO(255, 140, 60, 0.16 * warm);
      canvas.drawRect(r, _p);
    }
    // Night: deep blue darkness with a moonlit centre.
    final night = SceneLight.night;
    if (night > 0.01) {
      _p.shader = Gradient.radial(r.center, _size.longestSide * 0.7, [
        Color.fromRGBO(10, 24, 56, 0.38 * night),
        Color.fromRGBO(4, 10, 28, 0.62 * night),
      ]);
      canvas.drawRect(r, _p);
      _p.shader = null;
    }
    _p.shader = _light;
    canvas.drawRect(r, _p);
    _p.shader = _vignette;
    canvas.drawRect(r, _p);
    _p.shader = null;
  }
}
