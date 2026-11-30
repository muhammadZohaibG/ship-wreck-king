// Drives the real game on a device to each new feature and saves a
// screenshot of it (to the app's cache folder, pulled with adb).
import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ship_wreck_king/data/missions_data.dart';
import 'package:ship_wreck_king/game/ship_wreck_game.dart';
import 'package:ship_wreck_king/game/ships/sea_monster.dart';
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

  /// Lets the scene play for [frames], then holds it for a few seconds
  /// while the host takes a screenshot (it watches the log for SCENE:).
  Future<void> shot(WidgetTester t, String name, {int frames = 25}) async {
    for (var i = 0; i < frames; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
    debugPrint('SCENE: $name');
    for (var i = 0; i < 130; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
  }

  void doneBefore(Services s, String id) {
    s.profile.data.completedMissions.addAll([
      for (final m in kMissions.takeWhile((m) => m.id != id)) m.id,
    ]);
    s.profile.progression.refreshRegionUnlocks();
    s.profile.data.coins = 50000;
  }

  testWidgets('screenshots of the new features', (t) async {
    final s = await setUpServices();
    final rnd = math.Random(5);

    // Whirlpool, with the player dragged in near its rim.
    doneBefore(s, 'm4');
    var g = await launch(t, 'beginners_bay');
    calmSea(g);
    var w = g.whirlpools.first;
    g.player.motion
      ..x = w.x + w.radius * 1.9
      ..y = w.y + w.radius * 0.8;
    await shot(t, 'whirlpool');
    g.player.motion
      ..x = w.x + w.radius * 0.55
      ..y = w.y;
    await shot(t, 'whirlpool_in', frames: 10);

    // A home-sea outpost dockyard.
    final h = g.map.outposts.first;
    g.player.motion
      ..x = h.x + 260
      ..y = h.y + 120;
    await shot(t, 'outpost');

    // A rare golden chest.
    doneBefore(s, 'm36');
    g = await launch(t, 'forbidden_islands');
    calmSea(g);
    final chest = g.pickups.firstWhere((p) => p.rare);
    final cs = g.map.randomOpenPoint(
      rnd,
      chest.position.x,
      chest.position.y,
      260,
      320,
      pad: 80,
    )!;
    g.player.motion
      ..x = cs.$1
      ..y = cs.$2
      ..heading = math.atan2(
        chest.position.y - cs.$2,
        chest.position.x - cs.$1,
      );
    await shot(t, 'rare_chest', frames: 20);

    // A sea monster.
    doneBefore(s, 'm37');
    g = await launch(t, 'coral_reefs');
    final m = g.npcs.whereType<SeaMonster>().first;
    final spot = g.map.randomOpenPoint(
      rnd,
      m.motion.x,
      m.motion.y,
      330,
      380,
      pad: 80,
    )!;
    g.player.motion
      ..x = spot.$1
      ..y = spot.$2
      ..heading = math.atan2(m.motion.y - spot.$2, m.motion.x - spot.$1);
    await shot(t, 'monster', frames: 20);

    // A race, with the flag in view.
    doneBefore(s, 'm38');
    g = await launch(t, 'smugglers_strait');
    calmSea(g);
    g.race.startNow();
    final goal = g.race.goal!;
    final near = g.map.randomOpenPoint(rnd, goal.x, goal.y, 330, 420, pad: 80)!;
    g.player.motion
      ..x = near.$1
      ..y = near.$2
      ..heading = math.atan2(goal.y - near.$2, goal.x - near.$1);
    await shot(t, 'race', frames: 20);

    // Volcano.
    doneBefore(s, 'm18');
    g = await launch(t, 'volcano_isles');
    calmSea(g);
    final v = g.map.volcano!;
    // South of the volcano, looking north at it.
    var at = (v.x, v.y + 640);
    for (var d = 640.0; d < 1100; d += 40) {
      if (!g.map.isBlocked(v.x, v.y + d, 90)) {
        at = (v.x, v.y + d);
        break;
      }
    }
    g.player.motion
      ..x = at.$1
      ..y = at.$2
      ..heading = -math.pi / 2;
    await shot(t, 'volcano', frames: 40);
  }, timeout: const Timeout(Duration(minutes: 15)));
}
