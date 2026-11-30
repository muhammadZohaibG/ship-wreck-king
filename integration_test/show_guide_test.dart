// Taps the mission guide for a goal in another sea and for a boss in its own.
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
  testWidgets('guide toast wording', (t) async {
    final s = await setUpServices();
    s.profile.data.completedMissions.addAll([
      for (final m in kMissions.takeWhile((m) => m.id != 'm25')) m.id,
    ]);
    s.profile.progression.refreshRegionUnlocks();
    Future<ShipWreckGame> launch(String r) async {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(MaterialApp(home: GameplayScreen(regionId: r)));
      final g = t
          .widget<GameWidget<ShipWreckGame>>(
            find.byType(GameWidget<ShipWreckGame>),
          )
          .game!;
      for (var i = 0; i < 1200 && !g.isReady; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      return g;
    }

    Future<void> hold(String name, ShipWreckGame g) async {
      g.guide.show();
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 33));
      }
      debugPrint('TOAST: ${g.hud.guideToast.value?.text}');
      debugPrint('SCENE: $name');
      for (var i = 0; i < 200; i++) {
        await t.pump(const Duration(milliseconds: 33));
      }
    }

    var g = await launch('beginners_bay');
    calmSea(g);
    await hold('other_sea', g);
    g = await launch('coral_reefs');
    calmSea(g);
    await hold('own_sea', g);
    debugPrint('CHECK: DONE');
  }, timeout: const Timeout(Duration(minutes: 8)));
}
