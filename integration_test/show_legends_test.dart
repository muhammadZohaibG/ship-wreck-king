// Parks the ship near a coast castle, then near the Ember Dragon, so both
// can be watched on the emulator.
import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ship_wreck_king/data/missions_data.dart';
import 'package:ship_wreck_king/game/ship_wreck_game.dart';
import 'package:ship_wreck_king/game/ships/sea_creatures.dart';
import 'package:ship_wreck_king/screens/gameplay_screen.dart';

import '../test/test_helpers.dart';

Future<ShipWreckGame> open(WidgetTester t, String region) async {
  final s = await setUpServices();
  s.profile.data.completedMissions.addAll([
    for (final m in kMissions.takeWhile((m) => m.id != 'm80')) m.id,
  ]);
  s.profile.progression.refreshRegionUnlocks();
  await t.pumpWidget(MaterialApp(home: GameplayScreen(regionId: region)));
  final g = t
      .widget<GameWidget<ShipWreckGame>>(find.byType(GameWidget<ShipWreckGame>))
      .game!;
  for (var i = 0; i < 1200 && !g.isReady; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
  return g;
}

Future<void> hold(
  WidgetTester t,
  ShipWreckGame g,
  double x,
  double y,
  double heading,
  int frames,
) async {
  for (var i = 0; i < frames; i++) {
    g.player.motion
      ..x = x
      ..y = y
      ..heading = heading
      ..speed = 0;
    g.player.health.revive(g.player.health.max);
    await t.pump(const Duration(milliseconds: 33));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('castle', (t) async {
    final g = await open(t, 'kings_ocean');
    final c = g.npcs.whereType<Castle>().first;
    final f = g.map.forts.first;
    debugPrint('SCENE: castle');
    await hold(
      t, g,
      c.motion.x + math.cos(f.facing) * (f.islandRadius + 330),
      c.motion.y + math.sin(f.facing) * (f.islandRadius + 330),
      f.facing + math.pi, 1200,
    );
  }, timeout: const Timeout(Duration(minutes: 30)));

  testWidgets('dragon', (t) async {
    final g = await open(t, 'volcano_isles');
    final d = g.npcs.whereType<Dragon>().first;
    debugPrint('SCENE: dragon');
    await hold(t, g, d.motion.x + 480, d.motion.y + 300, math.pi, 1500);
  }, timeout: const Timeout(Duration(minutes: 30)));
}
