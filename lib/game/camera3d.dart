import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/components.dart';

import '../art/ship_25d_painter.dart';

/// Overhead arcade camera: a fixed, angled view of the ocean with real
/// perspective. The sea plane is pitched away from the viewer and divided by
/// depth, so it recedes to a horizon; ships and other upright things are
/// drawn as camera-facing billboards standing on it.
abstract final class Camera3D {
  /// Cosine of the pitch: how much the ground is foreshortened at the focus.
  static const double c = View25.tilt;
  static final double s = math.sqrt(1 - c * c);

  /// Perspective strength (1 / world units); set from the screen size.
  static double k = 0.002;

  /// Half the view, in world units at the focus depth.
  static double halfW = 200, halfH = 400;

  /// How far below the screen centre the focus (the player) sits.
  static double offsetDown = 80;

  /// Rotation of the sea about the focus (radians), so the direction the
  /// camera looks along points up the screen. 0 = north up.
  static double yaw = 0;

  /// World-space direction that appears straight up the screen.
  static double get upX => -math.sin(yaw);
  static double get upY => -math.cos(yaw);

  /// [dx], [dy] (world offset from the focus) in view space: x across the
  /// screen, y toward the viewer (negative = ahead / farther away).
  static Offset toView(double dx, double dy) {
    final c = math.cos(yaw), s = math.sin(yaw);
    return Offset(dx * c - dy * s, dx * s + dy * c);
  }

  /// A view-space vector back in world space.
  static Offset toWorld(double vx, double vy) {
    final c = math.cos(-yaw), s = math.sin(-yaw);
    return Offset(vx * c - vy * s, vx * s + vy * c);
  }

  /// Screen size (logical px) and zoom, for screen-space effects.
  static Size screen = const Size(400, 800);
  static double zoom = 1;

  /// Sets the camera for a screen: the horizon sits near the top and the
  /// player a little below the middle.
  static void configure(Vector2 size, double z) {
    screen = Size(size.x, size.y);
    zoom = z;
    halfW = size.x / 2 / z;
    halfH = size.y / 2 / z;
    offsetDown = halfH * 0.22;
    // Horizon (infinitely far) at 1 halfH above the focus.
    k = c / (s * halfH);
  }

  /// Screen y (logical px from the top) of the horizon.
  static double get horizonY => screen.height / 2 + (offsetDown - halfH) * zoom;

  /// Depth divisor for ground at offset [dy] from the focus (negative =
  /// ahead / farther away).
  static double w(double dy) => 1 - k * s * dy;

  /// Nearest ground (below the focus) that is on screen.
  static double get nearDy {
    final sb = halfH - offsetDown;
    return sb / (c + k * s * sb) + 40;
  }

  /// Draw distance ahead: things a quarter of their size.
  static double get farDy => 3 / (k * s);

  /// The part of the sea plane worth drawing around [f].
  static Rect seaView(Vector2 f) {
    final wf = w(-farDy);
    // The visible trapezoid in view space, turned back into the world;
    // its bounding box is what gets drawn.
    var l = double.infinity, t = double.infinity;
    var r = -double.infinity, b = -double.infinity;
    for (final (u, v) in [
      (-halfW * wf, -farDy),
      (halfW * wf, -farDy),
      (-halfW, nearDy),
      (halfW, nearDy),
    ]) {
      final p = toWorld(u, v);
      l = math.min(l, p.dx);
      r = math.max(r, p.dx);
      t = math.min(t, p.dy);
      b = math.max(b, p.dy);
    }
    return Rect.fromLTRB(f.x + l, f.y + t, f.x + r, f.y + b);
  }

  /// Ground plane: pitch then perspective (column-major).
  static Float64List get ground => Float64List.fromList([
    1, 0, 0, 0, //
    0, c, s, -k * s, //
    0, -s, c, -k * c, //
    0, 0, 0, 1,
  ]);

  /// Undoes the pitch so drawing stands upright, facing the camera.
  static final Float64List billboard = Float64List.fromList([
    1, 0, 0, 0, //
    0, c, -s, 0, //
    0, s, c, 0, //
    0, 0, 0, 1,
  ]);

  /// Moves drawing [z] units straight up off the ground plane.
  static Float64List lift(double z) => Float64List.fromList([
    1, 0, 0, 0, //
    0, 1, 0, 0, //
    0, 0, 1, 0, //
    0, 0, z, 1,
  ]);

  /// A screen-up offset of [h] expressed along the ground (for things drawn
  /// flat that should appear raised, like flying cannonballs).
  static double groundRise(double h) => h * s / c;

  /// Stands drawing up facing the camera: undo the sea's turn, then its
  /// pitch.
  static void standUp(Canvas canvas) {
    if (yaw != 0) canvas.rotate(-yaw);
    canvas.transform(billboard);
  }
}

/// Everything on the ocean lives here; it renders through [Camera3D].
class SeaPlane extends Component {
  SeaPlane(this.focus);

  /// The point the camera looks at (the player's position).
  final Vector2 focus;

  @override
  void renderTree(Canvas canvas) {
    canvas.save();
    canvas.translate(focus.x, focus.y);
    canvas.transform(Camera3D.ground);
    canvas.rotate(Camera3D.yaw);
    canvas.translate(-focus.x, -focus.y);
    super.renderTree(canvas);
    canvas.restore();
  }
}
