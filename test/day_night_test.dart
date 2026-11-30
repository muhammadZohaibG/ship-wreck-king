import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/art/ship_25d_painter.dart';
import 'package:ship_wreck_king/game/ship_wreck_game.dart';
import 'package:ship_wreck_king/screens/gameplay_screen.dart';

import 'test_helpers.dart';

void main() {
  test('noon is bright with short shadows; midnight is dark', () {
    SceneLight.phase = 0.5;
    expect(SceneLight.day, 1);
    expect(SceneLight.night, 0);
    final noon = SceneLight.shadow.distance;
    SceneLight.phase = 0.0;
    expect(SceneLight.night, 1);
    SceneLight.phase = 0.27; // just after sunrise
    expect(SceneLight.warm, greaterThan(0.4));
    expect(SceneLight.shadow.distance, greaterThan(noon));
  });

  testWidgets('the sun moves during a voyage and night is announced', (
    tester,
  ) async {
    await setUpServices();
    await tester.pumpWidget(
      const MaterialApp(home: GameplayScreen(regionId: 'beginners_bay')),
    );
    final game = tester
        .widget<GameWidget<ShipWreckGame>>(
          find.byType(GameWidget<ShipWreckGame>),
        )
        .game!;
    for (var i = 0; i < 30 && !game.isReady; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    calmSea(game);
    // Jump to just before dusk turns to night.
    SceneLight.phase = 0.80;
    final before = SceneLight.phase;
    for (var i = 0; i < 60; i++) {
      game.update(1 / 30);
    }
    expect(SceneLight.phase, greaterThan(before));
    SceneLight.phase = 0.9;
    game.update(1 / 30);
    expect(game.hud.isNight.value, isTrue);
  });
}
