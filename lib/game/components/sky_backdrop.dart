import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../art/ship_25d_painter.dart';
import '../camera3d.dart';

/// Sky above the horizon, and the haze where the far sea meets it. Changes
/// with the time of day: blue noon, golden sunset, starry night.
class SkyBackdrop extends Component {
  double _t = 0;
  final Paint _p = Paint();

  @override
  void update(double dt) => _t += dt;

  static Color _mix(Color night, Color day, Color dusk) {
    final c = Color.lerp(night, day, SceneLight.day)!;
    return Color.lerp(c, dusk, SceneLight.warm * 0.7)!;
  }

  /// Colour of the far sea and haze at the horizon.
  static Color get haze => _mix(
    const Color(0xFF0B1A33),
    const Color(0xFFA9D3E6),
    const Color(0xFFF2B27A),
  );

  @override
  void render(Canvas canvas) {
    final size = Camera3D.screen;
    final w = size.width, h = size.height;
    final hy = Camera3D.horizonY.clamp(0.0, h);
    final top = _mix(
      const Color(0xFF02060F),
      const Color(0xFF3C86D6),
      const Color(0xFF3B3B78),
    );
    final mid = _mix(
      const Color(0xFF0A1730),
      const Color(0xFF7DB8EA),
      const Color(0xFFE88A5A),
    );
    final sky = Rect.fromLTWH(0, 0, w, hy + 2);
    _p.shader = Gradient.linear(
      Offset.zero,
      Offset(0, hy),
      [top, mid, haze],
      [0, 0.65, 1],
    );
    canvas.drawRect(sky, _p);
    // Below the horizon (until the sea mesh covers it): far haze.
    _p.shader = Gradient.linear(Offset(0, hy), Offset(0, h), [
      haze,
      Color.lerp(haze, const Color(0xFF0E3A4E), 0.6)!,
    ]);
    canvas.drawRect(Rect.fromLTWH(0, hy, w, h - hy), _p);
    _p.shader = null;

    // Stars at night.
    final night = SceneLight.night;
    if (night > 0.05) {
      for (var i = 0; i < 40; i++) {
        final x = ((i * 2654435761) & 0xffff) / 0xffff * w;
        final y = ((i * 40503) & 0xffff) / 0xffff * hy * 0.9;
        final tw = 0.5 + 0.5 * math.sin(_t * 1.7 + i);
        _p.color = Color.fromRGBO(255, 255, 255, 0.7 * night * tw);
        canvas.drawCircle(Offset(x, y), 0.6 + (i % 3) * 0.4, _p);
      }
    }
    // Sun or moon over the sea.
    final ph = SceneLight.phase;
    final daylight = SceneLight.day > 0.3;
    final arc = daylight ? (ph - 0.25) / 0.5 : ((ph + 0.25) % 1.0) / 0.5;
    // The sun hangs over the north-west sea; it slides across the sky as
    // the camera turns, and is out of view when you sail away from it.
    final sv = Camera3D.toView(-0.42, -0.9);
    final bx = w / 2 + (sv.dx / math.max(0.25, -sv.dy)) * w * 0.45;
    final by = hy * (0.85 - 0.6 * math.sin(arc.clamp(0.0, 1.0) * math.pi));
    final sunVisible = sv.dy < 0.1 && bx > -w * 0.3 && bx < w * 1.3;
    final disc = daylight ? const Color(0xFFFFF2C4) : const Color(0xFFE6ECF5);
    final clear = 1 - SceneLight.overcast * 0.9;
    if (sunVisible && clear > 0.02) {
      _p.shader = Gradient.radial(Offset(bx, by), hy * 0.6, [
        disc.withValues(alpha: 0.45 * clear),
        disc.withValues(alpha: 0),
      ]);
      canvas.drawCircle(Offset(bx, by), hy * 0.6, _p);
      _p.shader = null;
      _p.color = disc.withValues(alpha: clear);
      canvas.drawCircle(Offset(bx, by), math.max(6, hy * 0.09), _p);
    }
    // Soft clouds drifting along the horizon.
    final cloudy = SceneLight.overcast;
    for (var i = 0; i < 5 + (cloudy * 7).round(); i++) {
      final turn = Camera3D.yaw / (math.pi * 2) * 1.3;
      final cx =
          ((i * 0.27 + _t * 0.004 * (1 + i % 2) + turn) % 1.3 - 0.15) * w;
      final cy = hy * (0.45 + (i % 3) * 0.14);
      final cw = w * (0.28 + (i % 2) * 0.12 + cloudy * 0.2);
      final fair = Color.lerp(
        const Color(0xFF26324A),
        const Color(0xFFF5F8FC),
        SceneLight.day,
      )!;
      // Rain clouds are thicker and slate grey.
      _p.color = Color.lerp(
        fair,
        const Color(0xFF4A5663),
        cloudy * 0.75,
      )!.withValues(alpha: 0.75 + 0.2 * cloudy);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, cy),
          width: cw,
          height: cw * (0.14 + 0.1 * cloudy),
        ),
        _p,
      );
    }
  }
}
