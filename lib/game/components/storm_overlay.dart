import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../ship_wreck_game.dart';

/// Screen-space weather: rain, a grey tint under heavy cloud and flashes of
/// lightning. It follows the weather where the player is, so it fades in as
/// a ship sails into rain or a storm and out again after.
class StormOverlay extends Component with HasGameReference<ShipWreckGame> {
  StormOverlay() : super(priority: 100);

  double _t = 0;
  final Paint _tint = Paint();
  final Paint _rain = Paint()..strokeWidth = 1.2;
  final Paint _flashPaint = Paint();

  @override
  void update(double dt) => _t += dt;

  @override
  void render(Canvas canvas) {
    if (!game.isReady) return;
    final p = game.player.motion;
    final w = game.weather;
    final rainI = w.rainHere(p.x, p.y);
    final storm = w.stormAt(p.x, p.y);
    final cloud = w.overcastHere(p.x, p.y);
    final size = game.size;
    final rect = Rect.fromLTWH(0, 0, size.x, size.y);
    // Heavier cloud and storms darken the whole scene.
    final dark = 0.10 * cloud + 0.16 * storm;
    if (dark > 0.005) {
      _tint.color = Color.fromRGBO(6, 16, 32, dark);
      canvas.drawRect(rect, _tint);
    }
    if (rainI > 0.03) {
      _rain.color = Color.fromRGBO(207, 232, 255, 0.18 + 0.34 * rainI);
      final base = game.quality == 0 ? 35 : 70;
      final drops = (base * (0.3 + 1.2 * rainI)).round();
      // A storm's wind lays the rain over.
      final slant = 5 + 12 * storm;
      for (var i = 0; i < drops; i++) {
        final seed = i * 7919;
        final x =
            ((seed % 1000) / 1000 * size.x + _t * (90 + 160 * storm)) % size.x;
        final y =
            (((seed ~/ 1000) % 1000) / 1000 * size.y +
                _t * (700 + (i % 5) * 60)) %
            size.y;
        canvas.drawLine(Offset(x, y), Offset(x - slant, y + 16), _rain);
      }
    }
    final flash = w.flash;
    if (flash > 0) {
      final a = flash / 0.35;
      _flashPaint.color = Color.fromRGBO(
        220,
        235,
        255,
        0.35 * a * (math.sin(flash * 60) > 0 ? 1 : 0.4),
      );
      canvas.drawRect(rect, _flashPaint);
    }
  }
}
