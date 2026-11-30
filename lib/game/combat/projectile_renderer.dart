import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../ship_wreck_game.dart';
import '../camera3d.dart';
import 'cannon_projectile.dart';

/// Draws every active cannonball in one pass: water shadow, ballistic arc,
/// smoke trail and team-coloured glint.
class ProjectileRenderer extends Component
    with HasGameReference<ShipWreckGame> {
  ProjectileRenderer(this.pool) : super(priority: 500);

  final ProjectilePool pool;
  final Paint _shadow = Paint()..color = const Color(0x44000000);
  final Paint _ball = Paint()..color = const Color(0xFF1E1E1E);
  final Paint _trail = Paint()
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 3;
  final Paint _glint = Paint();
  final Paint _glow = Paint();

  @override
  void render(Canvas canvas) {
    final view = game.seaView.inflate(30);
    for (var i = 0; i < pool.capacity; i++) {
      if (!pool.active[i]) continue;
      final x = pool.x[i], y = pool.y[i];
      if (!view.contains(Offset(x, y))) continue;
      // Balls leave the barrels at deck height and arc down to the water.
      final pr = pool.progress(i);
      final h = Camera3D.groundRise(
        math.sin(pr * math.pi) * 12 + 11 * (1 - pr),
      );
      final player = pool.team[i] == ProjectilePool.teamPlayer;
      final explosive = pool.splash[i] > 0;
      final fire = pool.burnDps[i] > 0;
      final chain = pool.slow[i] > 0;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x + 2, y + 3), width: 7, height: 4),
        _shadow,
      );
      final bx = x + Camera3D.upX * h, by = y + Camera3D.upY * h;
      _trail.color = const Color(0x66E0E0E0);
      canvas.drawLine(
        Offset(bx - pool.vx[i] * 0.045, by - pool.vy[i] * 0.045),
        Offset(bx, by),
        _trail,
      );
      if (explosive || fire) {
        _glow.color = fire ? const Color(0xAAFF5722) : const Color(0x88FF9800);
        canvas.drawCircle(Offset(bx, by), fire ? 8 : 7, _glow);
      }
      if (fire) {
        // Flame tail.
        _trail.color = const Color(0xCCFFB300);
        canvas.drawLine(
          Offset(bx - pool.vx[i] * 0.03, by - pool.vy[i] * 0.03),
          Offset(bx, by),
          _trail,
        );
      }
      if (chain) {
        // Two balls on a spinning chain.
        final spin = pool.travelled[i] * 0.06;
        final ox = math.cos(spin) * 6, oy = math.sin(spin) * 6;
        _trail.color = const Color(0xFF9E9E9E);
        canvas.drawLine(
          Offset(bx - ox, by - oy),
          Offset(bx + ox, by + oy),
          _trail,
        );
        canvas.drawCircle(Offset(bx - ox, by - oy), 3.4, _ball);
        canvas.drawCircle(Offset(bx + ox, by + oy), 3.4, _ball);
        continue;
      }
      canvas.drawCircle(Offset(bx, by), 4.2, _ball);
      _glint.color = player ? const Color(0xFFFFE082) : const Color(0xFFFF6E6E);
      canvas.drawCircle(Offset(bx - 1.3, by - 1.3), 1.5, _glint);
    }
  }
}
