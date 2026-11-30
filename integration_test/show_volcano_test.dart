// Parks the ship at the Volcano Isles and slowly circles the volcano, so it
// can be watched on the emulator. Runs for about ten minutes.
import 'dart:math' as math;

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

  testWidgets('circle the volcano', (t) async {
    final s = await setUpServices();
    s.profile.data.completedMissions.addAll([
      for (final m in kMissions.takeWhile((m) => m.id != 'm18')) m.id,
    ]);
    s.profile.progression.refreshRegionUnlocks();
    await t.pumpWidget(
      const MaterialApp(home: GameplayScreen(regionId: 'volcano_isles')),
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
    final v = g.map.volcano!;
    debugPrint('SCENE: volcano_orbit');
    // Open water all round the volcano at this distance, found once.
    var radius = 640.0;
    for (var r = 640.0; r < 1000; r += 40) {
      var clear = true;
      for (var k = 0; k < 24; k++) {
        final a = k / 24 * math.pi * 2;
        if (g.map.isBlocked(v.x + math.cos(a) * r, v.y + math.sin(a) * r, 90)) {
          clear = false;
          break;
        }
      }
      if (clear) {
        radius = r;
        break;
      }
    }
    var angle = math.pi / 2; // start south of it, looking north
    for (var i = 0; i < 18000; i++) {
      angle -= 0.0022;
      final m = g.player.motion;
      m
        ..x = v.x + math.cos(angle) * radius
        ..y = v.y + math.sin(angle) * radius
        ..heading =
            angle +
            math
                .pi // always facing the volcano
        ..speed = 0;
      g.player.health.revive(g.player.health.max);
      await t.pump(const Duration(milliseconds: 33));
    }
  }, timeout: const Timeout(Duration(minutes: 30)));
}
