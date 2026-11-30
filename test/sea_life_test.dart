import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/game/ship_wreck_game.dart';
import 'package:ship_wreck_king/game/world/sea_life.dart';
import 'package:ship_wreck_king/screens/gameplay_screen.dart';

import 'test_helpers.dart';

Future<ShipWreckGame> start(WidgetTester tester) async {
  await tester.pumpWidget(
    const MaterialApp(home: GameplayScreen(regionId: 'beginners_bay')),
  );
  final game = tester
      .widget<GameWidget<ShipWreckGame>>(find.byType(GameWidget<ShipWreckGame>))
      .game!;
  for (var i = 0; i < 30 && !game.isReady; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  calmSea(game);
  return game;
}

void main() {
  testWidgets('every region has whirlpools away from the harbour', (
    tester,
  ) async {
    await setUpServices();
    final game = await start(tester);
    expect(game.whirlpools, isNotEmpty);
    for (final w in game.whirlpools) {
      expect(game.map.distanceToPort(w.x, w.y), greaterThan(900));
    }
    expect(game.sea.children.whereType<Whale>(), isNotEmpty);
    expect(game.sea.children.whereType<SeaCreatures>(), hasLength(1));
  });

  testWidgets('a whirlpool drags a ship in and grinds its hull', (
    tester,
  ) async {
    await setUpServices();
    final game = await start(tester);
    final w = game.whirlpools.first;
    final p = game.player;
    p.motion
      ..x = w.x + w.radius
      ..y = w.y;
    final d0 = w.radius;
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 33));
    }
    final dx = p.motion.x - w.x, dy = p.motion.y - w.y;
    expect(dx * dx + dy * dy, lessThan(d0 * d0), reason: 'pulled inward');
    // In the eye the hull takes damage.
    p.motion
      ..x = w.x
      ..y = w.y;
    final hp = p.health.current;
    for (var i = 0; i < 30; i++) {
      p.motion
        ..x = w.x
        ..y = w.y;
      await tester.pump(const Duration(milliseconds: 33));
    }
    expect(p.health.current, lessThan(hp));
  });

  testWidgets('a surfaced whale shoves ships aside', (tester) async {
    await setUpServices();
    final game = await start(tester);
    final whale = game.sea.children.whereType<Whale>().first;
    // Hold it surfaced at a known spot.
    while (!whale.surfaced) {
      whale.update(0.5);
    }
    final p = game.player.motion;
    whale
      ..x = p.x + 20
      ..y = p.y;
    final x0 = p.x;
    await tester.pump(const Duration(milliseconds: 33));
    await tester.pump(const Duration(milliseconds: 33));
    expect(p.x, lessThan(x0), reason: 'pushed away from the whale');
  });
}
