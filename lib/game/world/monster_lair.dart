import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../camera3d.dart';
import '../ship_wreck_game.dart';
import 'world_map.dart';

/// The look of a sea monster's lair: dark, oily water with a slow red glow
/// at its edge, and the broken masts of the ships it has sunk standing out
/// of the sea. Warns the captain without a word.
class MonsterLairComponent extends Component
    with HasGameReference<ShipWreckGame> {
  MonsterLairComponent(this.lair) : super(priority: 2) {
    final r = math.Random((lair.x * 7 + lair.y * 13).toInt());
    for (var i = 0; i < 9; i++) {
      final a = i / 9 * math.pi * 2 + r.nextDouble() * 0.5;
      final d = lair.radius * (0.78 + r.nextDouble() * 0.2);
      _masts.add((
        a,
        d,
        0.8 + r.nextDouble() * 0.7,
        (r.nextDouble() - 0.5) * 0.7,
      ));
    }
  }

  final Lair lair;
  double _t = 0;
  final Paint _p = Paint();

  /// (angle, distance from the middle, size, lean) of each broken mast.
  final List<(double, double, double, double)> _masts = [];

  @override
  void update(double dt) => _t += dt;

  @override
  void render(Canvas canvas) {
    final c = Offset(lair.x, lair.y);
    final view = game.seaView;
    if (!view.overlaps(Rect.fromCircle(center: c, radius: lair.radius + 200))) {
      return;
    }
    final pulse = 0.5 + 0.5 * math.sin(_t * 1.6);
    // Dark, oily water.
    _p
      ..style = PaintingStyle.fill
      ..shader = Gradient.radial(
        c,
        lair.radius,
        [
          const Color(0x99040E14),
          const Color(0x66061A22),
          const Color(0x00061A22),
        ],
        const [0.0, 0.75, 1.0],
      );
    canvas.drawCircle(c, lair.radius, _p);
    _p.shader = null;
    // A slow whirl of dark streaks.
    _p
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 4
      ..color = const Color(0x33000000);
    for (var i = 0; i < 7; i++) {
      final a = _t * 0.12 + i / 7 * math.pi * 2;
      final r = lair.radius * (0.35 + 0.1 * i);
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), a, 0.9, false, _p);
    }
    // The red rim, breathing.
    _p
      ..strokeWidth = 8
      ..color = Color.fromRGBO(200, 20, 30, 0.22 + 0.22 * pulse);
    canvas.drawCircle(c, lair.radius * 0.99, _p);
    _p
      ..strokeWidth = 3
      ..color = Color.fromRGBO(255, 90, 70, 0.35 + 0.3 * pulse);
    canvas.drawCircle(c, lair.radius * 0.97, _p);
    _p.style = PaintingStyle.fill;

    // Broken masts and torn flags standing out of the water.
    for (final (a, d, size, lean) in _masts) {
      final at = Offset(lair.x + math.cos(a) * d, lair.y + math.sin(a) * d);
      if (!view.inflate(150).contains(at)) continue;
      canvas.save();
      canvas.translate(at.dx, at.dy);
      Camera3D.standUp(canvas);
      canvas.rotate(lean);
      canvas.scale(size);
      _p.color = const Color(0xFF1B120C);
      canvas.drawRect(const Rect.fromLTWH(-3, -92, 6, 92), _p);
      canvas.drawRect(const Rect.fromLTWH(-22, -76, 44, 4), _p);
      _p.color = const Color(0xFF4E1414);
      final wave = math.sin(_t * 3 + a) * 4;
      canvas.drawPath(
        Path()
          ..moveTo(3, -90)
          ..lineTo(26, -82 + wave)
          ..lineTo(14, -76)
          ..lineTo(26, -68 - wave)
          ..lineTo(3, -70)
          ..close(),
        _p,
      );
      canvas.restore();
    }
  }
}
