import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ship_wreck_king/data/missions_data.dart';
import 'package:ship_wreck_king/game/ship_wreck_game.dart';
import 'package:ship_wreck_king/screens/gameplay_screen.dart';

import '../test/test_helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('sail button', (t) async {
    final s = await setUpServices();
    s.profile.data.completedMissions.addAll([
      for (final m in kMissions.takeWhile((m) => m.id != 'm25')) m.id,
    ]);
    s.profile.progression.refreshRegionUnlocks();
    await t.pumpWidget(
      const MaterialApp(home: GameplayScreen(regionId: 'beginners_bay')),
    );
    var g = t
        .widget<GameWidget<ShipWreckGame>>(
          find.byType(GameWidget<ShipWreckGame>),
        )
        .game!;
    for (var i = 0; i < 1200 && !g.isReady; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    calmSea(g);
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
    debugPrint('SCENE: before');
    for (var i = 0; i < 150; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
    await t.tap(find.text('Sail to Coral Reefs'));
    for (var i = 0; i < 80; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    g = t
        .widget<GameWidget<ShipWreckGame>>(
          find.byType(GameWidget<ShipWreckGame>),
        )
        .game!;
    for (var i = 0; i < 1200 && !g.isReady; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    debugPrint('CHECK: region=${g.region.id}');
    debugPrint('SCENE: after');
    for (var i = 0; i < 200; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
    debugPrint('CHECK: DONE');
  }, timeout: const Timeout(Duration(minutes: 8)));
}
