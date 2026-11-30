// Holds each new scene on screen for a screenshot (SCENE: lines): a sunny
// day, a moonlit night, the waiting ally, the cargo crate and the drop ring.
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ship_wreck_king/art/ship_25d_painter.dart';
import 'package:ship_wreck_king/data/missions_data.dart';
import 'package:ship_wreck_king/game/ship_wreck_game.dart';
import 'package:ship_wreck_king/game/weather.dart';
import 'package:ship_wreck_king/screens/gameplay_screen.dart';
import 'package:ship_wreck_king/services/services.dart';

import '../test/test_helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<ShipWreckGame> launch(WidgetTester t, String region) async {
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(MaterialApp(home: GameplayScreen(regionId: region)));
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

  Future<void> frames(WidgetTester t, int n) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
  }

  Future<void> scene(WidgetTester t, String name) async {
    await frames(t, 40);
    debugPrint('SCENE: $name');
    await frames(t, 130);
  }

  void doneBefore(Services s, String id) {
    s.profile.data.completedMissions.addAll([
      for (final m in kMissions.takeWhile((m) => m.id != id)) m.id,
    ]);
    s.profile.progression.refreshRegionUnlocks();
  }

  testWidgets('journey scenes', (t) async {
    final s = await setUpServices();

    // A sunny day, then a moonlit night, in a calm sea.
    doneBefore(s, 'm4');
    var g = await launch(t, 'beginners_bay');
    calmSea(g);
    g.weather
      ..sky = Sky.clear
      ..overcast = 0
      ..rain = 0;
    SceneLight.phase = 0.5;
    await scene(t, 'sunny_day');
    SceneLight.phase = 0.02;
    await scene(t, 'moon_night');
    SceneLight.phase = 0.5;

    // The waiting ally.
    doneBefore(s, 'm47');
    g = await launch(t, 'forbidden_islands');
    await frames(t, 160);
    final e = g.sites.envoy!;
    g.player.motion
      ..x = e.motion.x + 420
      ..y = e.motion.y + 60
      ..heading = 3.14;
    await scene(t, 'ally');

    // Cargo: crate beside the harbour, then the green drop ring.
    doneBefore(s, 'm48');
    g = await launch(t, 'coral_reefs');
    await frames(t, 160);
    final crate = g.sites.cargoTarget!;
    g.player.motion
      ..x = crate.dx + 260
      ..y = crate.dy + 90
      ..heading = 3.14;
    await scene(t, 'crate');
    final drop = g.sites.dropPoint!;
    g.player.motion
      ..x = drop.dx + 300
      ..y = drop.dy + 60
      ..heading = 3.14;
    await scene(t, 'drop');
  }, timeout: const Timeout(Duration(minutes: 20)));
}
