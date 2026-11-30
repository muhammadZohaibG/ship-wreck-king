import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/data/missions_data.dart';
import 'package:ship_wreck_king/game/camera3d.dart';
import 'package:ship_wreck_king/data/enemies_data.dart';
import 'package:ship_wreck_king/game/game_hud_state.dart';
import 'package:ship_wreck_king/game/ship_wreck_game.dart';
import 'package:ship_wreck_king/game/world/treasure_component.dart';
import 'package:ship_wreck_king/screens/gameplay_screen.dart';

import 'test_helpers.dart';

Future<ShipWreckGame> startGame(WidgetTester tester) async {
  await tester.pumpWidget(
    const MaterialApp(home: GameplayScreen(regionId: 'beginners_bay')),
  );
  final game = tester
      .widget<GameWidget<ShipWreckGame>>(find.byType(GameWidget<ShipWreckGame>))
      .game!;
  for (var i = 0; i < 30 && !game.isReady; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(game.isReady, isTrue, reason: 'game should finish loading');
  return game;
}

void main() {
  testWidgets('player ship sails with the joystick input', (tester) async {
    await setUpServices();
    final game = await startGame(tester);
    final y0 = game.player.motion.y;
    game.input.moveY = -1; // stick pushed up
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 33));
    }
    expect(game.player.motion.y, lessThan(y0 - 20));
    expect(game.player.motion.speed, greaterThan(0));
    // The camera follows the ship.
    // The camera follows the ship (which sits a little below centre).
    final cam = game.camera.viewfinder.position;
    final target = game.player.motion.y - Camera3D.offsetDown;
    expect((cam.y - target).abs(), lessThan(120));
    expect(game.focus.y, lessThan(y0 - 10));
  });

  testWidgets('firing launches cannonballs with a cooldown', (tester) async {
    await setUpServices();
    final game = await startGame(tester);
    game.input.fireHeld = true;
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    final first = game.projectiles.activeCount;
    expect(first, greaterThan(0));
    await tester.pump(const Duration(milliseconds: 100));
    expect(game.projectiles.activeCount, first, reason: 'still reloading');
    game.input.fireHeld = false;
  });

  testWidgets('sinking a ship pays a bounty once and leaves its treasure', (
    tester,
  ) async {
    final s = await setUpServices();
    final game = await startGame(tester);
    calmSea(game);
    final enemy = game.spawner.spawnRegular()!;
    await tester.pump(const Duration(milliseconds: 16));
    final coins = s.profile.data.coins;
    final kills = s.profile.data.totalKills;
    final me = game.player.uid;
    final r1 = enemy.hit(1e6, attacker: me);
    final r2 = enemy.hit(1e6, attacker: me);
    enemy.onKilled(); // even a duplicate kill callback must not pay twice
    expect(r1.killed, isTrue);
    expect(r2.killed, isFalse);
    expect(s.profile.data.coins, coins + game.bountyFor(enemy.def));
    expect(s.profile.data.totalKills, kills + 1);
    // The rest of the treasure floats in the wreck.
    final wrecks = game.pickups.where((p) => p.kind == PickupKind.wreck);
    expect(wrecks.length, 1);
    expect(wrecks.first.coins, greaterThan(0));
    // The wreck sinks and is removed.
    for (var i = 0; i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 33));
    }
    expect(game.npcs.contains(enemy), isFalse);
  });

  testWidgets('pause stops movement and combat; resume restarts it', (
    tester,
  ) async {
    await setUpServices();
    final game = await startGame(tester);
    calmSea(game); // no other ships firing while we check the pause
    game.input.moveX = 1;
    await tester.pump(const Duration(milliseconds: 200));
    game.pauseGame();
    await tester.pump();
    expect(game.hud.phase.value, GamePhase.paused);
    expect(game.paused, isTrue);
    expect(find.text('Resume'), findsOneWidget);
    // The pause menu only resumes or goes back to the main menu.
    expect(find.text('Main Menu'), findsOneWidget);
    for (final gone in ['Restart Mission', 'Return to Dockyard', 'Settings']) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
    final x = game.player.motion.x;
    game.input.moveX = 1;
    game.input.fireHeld = true;
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(game.player.motion.x, x);
    expect(game.projectiles.activeCount, 0);
    game.resumeGame();
    game.input.moveX = 1;
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 33));
    }
    expect(game.hud.phase.value, GamePhase.playing);
    expect(game.player.motion.x, greaterThan(x));
  });

  testWidgets(
    'player damage updates HUD; sinking shows defeat and salvages hull',
    (tester) async {
      final s = await setUpServices();
      final game = await startGame(tester);
      final max = game.player.health.max;
      game.player.hit(30);
      expect(game.player.health.current, lessThan(max));
      game.player.hit(1e6);
      expect(game.player.alive, isFalse);
      // Game time advances at most 1/30 s per frame.
      for (
        var i = 0;
        i < 200 && game.hud.phase.value != GamePhase.defeat;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 33));
      }
      expect(game.hud.phase.value, GamePhase.defeat);
      await tester.pump();
      // Only a revive circle and the way back to the Dockyard.
      expect(find.text('Dockyard'), findsOneWidget);
      for (final gone in [
        'Retry',
        'Main Menu',
        'Repair & Fight Again',
        'Double Your Loot',
      ]) {
        expect(find.textContaining(gone), findsNothing, reason: gone);
      }
      expect(s.profile.progression.activeHealth, closeTo(max * 0.25, 1e-6));

      // Optional ad: revive and keep fighting.
      await tester.pump(const Duration(milliseconds: 100));
      final revive = find.text('Revive & Continue');
      expect(revive, findsOneWidget);
      await tester.tap(revive);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('This is a pretend advert.'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1100));
      await tester.tap(find.text('Reward earned! Close'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(game.hud.phase.value, GamePhase.playing);
      expect(game.player.alive, isTrue);
      expect(game.player.health.current, closeTo(max * 0.5, 1e-6));
      expect(game.revived, isTrue);
      expect(s.profile.data.adCount, 1);
      // Briefly protected after the revive.
      expect(game.player.hit(10).dealt, 0);
      await tester.pump(const Duration(milliseconds: 100));
    },
  );

  testWidgets('no ad available means no revive', (tester) async {
    final s = await setUpServices();
    s.profile.settings.mockAdsAvailable = false;
    final game = await startGame(tester);
    game.player.hit(1e6);
    for (var i = 0; i < 200 && game.hud.phase.value != GamePhase.defeat; i++) {
      await tester.pump(const Duration(milliseconds: 33));
    }
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('No ad available • tap to retry'), findsWidgets);
    await tester.tap(find.text('Revive & Continue'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('This is a pretend advert.'), findsNothing);
    expect(game.player.alive, isFalse);
    expect(game.hud.phase.value, GamePhase.defeat);
  });

  testWidgets('boss mission spawns its boss in the right region', (
    tester,
  ) async {
    final s = await setUpServices();
    // Everything before the first boss, including its cannon and ship tasks.
    s.profile.data.completedMissions.addAll([
      for (final m in kMissions.takeWhile((m) => m.id != 'm10')) m.id,
    ]);
    s.profile.progression.refreshRegionUnlocks();
    await tester.pumpWidget(
      const MaterialApp(home: GameplayScreen(regionId: 'stormy_waters')),
    );
    final game = tester
        .widget<GameWidget<ShipWreckGame>>(
          find.byType(GameWidget<ShipWreckGame>),
        )
        .game!;
    for (var i = 0; i < 30 && !game.isReady; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    game.spawner.elapsed = 40;
    await tester.pump(const Duration(milliseconds: 50));
    expect(game.boss, isNotNull);
    expect(game.boss!.def.id, kBossStorm.id);
    expect(game.hud.boss.value?.isBoss, isTrue);
  });
}
