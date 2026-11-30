// Sails a ship into a storm under rain, so the weather can be watched on the
// emulator: the sky darkens, the rain slants, the wind pushes and slows the
// ship. Runs for about five minutes.
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ship_wreck_king/data/missions_data.dart';
import 'package:ship_wreck_king/game/ship_wreck_game.dart';
import 'package:ship_wreck_king/game/weather.dart';
import 'package:ship_wreck_king/screens/gameplay_screen.dart';

import '../test/test_helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('sail into a storm', (t) async {
    final s = await setUpServices();
    s.profile.data.completedMissions.addAll([
      for (final m in kMissions.takeWhile((m) => m.id != 'm4')) m.id,
    ]);
    await t.pumpWidget(
      const MaterialApp(home: GameplayScreen(regionId: 'beginners_bay')),
    );
    final g = t
        .widget<GameWidget<ShipWreckGame>>(
          find.byType(GameWidget<ShipWreckGame>),
        )
        .game!;
    for (var i = 0; i < 1200 && !g.isReady; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    calmSea(g);
    final w = g.weather;
    w
      ..sky = Sky.rain
      ..overcast = 1
      ..rain = 1;
    final p = g.player.motion;
    // A storm just ahead, drifting across the ship's path.
    w.storms.add(
      StormCell(
        x: p.x,
        y: p.y - 420,
        radius: 1100,
        vx: 22,
        vy: 4,
        life: 900,
        age: 60,
      ),
    );
    debugPrint('SCENE: storm');
    for (var i = 0; i < 9000; i++) {
      // Hold the joystick straight ahead.
      g.input
        ..moveX = 0
        ..moveY = -1;
      g.player.health.revive(g.player.health.max);
      await t.pump(const Duration(milliseconds: 33));
    }
  }, timeout: const Timeout(Duration(minutes: 30)));
}
