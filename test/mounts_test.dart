import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/data/missions_data.dart';
import 'package:ship_wreck_king/data/ships_data.dart';
import 'package:ship_wreck_king/game/combat/weapon_system.dart';
import 'package:ship_wreck_king/game/progression/progression_manager.dart';
import 'package:ship_wreck_king/game/ship_wreck_game.dart';
import 'package:ship_wreck_king/game/ships/enemy_ship.dart';
import 'package:ship_wreck_king/models/player_save_data.dart';
import 'package:ship_wreck_king/models/ship_definition.dart';
import 'package:ship_wreck_king/screens/gameplay_screen.dart';
import 'package:ship_wreck_king/services/localization.dart';
import 'package:ship_wreck_king/services/save_service.dart';

import 'test_helpers.dart';

void main() {
  group('Mount rules', () {
    late PlayerSaveData d;
    late ProgressionManager p;
    setUp(() {
      d = PlayerSaveData.newGame();
      p = ProgressionManager(d);
    });

    test('bigger ships have more directions and more cannons', () {
      final cannons = [for (final sh in kShips) sh.totalCannons];
      expect(shipById('skiff').mounts.length, 2);
      expect(shipById('corsair').mounts.length, 3);
      expect(shipById('wreck_king').mounts.length, 4);
      expect(shipById('skiff').totalCannons, 2);
      expect(shipById('wreck_king').totalCannons, 8);
      for (var i = 1; i < cannons.length; i++) {
        expect(cannons[i], greaterThanOrEqualTo(cannons[i - 1]));
      }
      // Big ships can put two cannons in one direction.
      expect(shipById('brig').slotsAt(Mount.left), 2);
      expect(shipById('skiff').slotsAt(Mount.front), 1);
    });

    test('each of two cannons in a direction holds its own weapon', () {
      d.ownedShips.add('brig');
      d.unlockedWeapons.addAll({'heavy', 'rapid'});
      expect(p.setMount('brig', Mount.left, 'heavy'), TxResult.success);
      expect(
        p.setMount('brig', Mount.left, 'rapid', slot: 1),
        TxResult.success,
      );
      expect(p.mountedWeapon('brig', Mount.left, 0)!.id, 'heavy');
      expect(p.mountedWeapon('brig', Mount.left, 1)!.id, 'rapid');
      expect(p.weaponsAt('brig', Mount.left).length, 2);
      // A third slot doesn't exist.
      expect(p.setMount('brig', Mount.left, 'basic', slot: 2), TxResult.locked);
      // The skiff can't take a second front cannon.
      expect(
        p.setMount('skiff', Mount.front, 'basic', slot: 1),
        TxResult.locked,
      );
    });

    test('a mount the hull does not have cannot be used', () {
      expect(p.setMount('skiff', Mount.left, 'basic'), TxResult.locked);
      expect(p.mountedWeapon('skiff', Mount.left), isNull);
    });

    test('only unlocked weapons can be mounted', () {
      expect(p.setMount('skiff', Mount.front, 'heavy'), TxResult.locked);
      d.unlockedWeapons.add('heavy');
      expect(p.setMount('skiff', Mount.front, 'heavy'), TxResult.success);
      expect(p.mountedWeapon('skiff', Mount.front)!.id, 'heavy');
      expect(p.mountedWeapon('skiff', Mount.back)!.id, 'basic');
    });

    test('mount stats follow that weapon and its upgrades', () {
      d.unlockedWeapons.add('heavy');
      d.coins = 1 << 20;
      p.setMount('skiff', Mount.front, 'heavy');
      p.upgradeWeapon('heavy', 'damage');
      expect(
        p.mountStats('skiff', Mount.front).damage,
        greaterThan(p.mountStats('skiff', Mount.back).damage),
      );
    });

    test('cannot empty the last loaded mount', () {
      expect(p.setMount('skiff', Mount.front, null), TxResult.success);
      expect(p.setMount('skiff', Mount.back, null), TxResult.invalid);
      expect(p.mountedWeapon('skiff', Mount.back), isNotNull);
    });

    test('the Extra Cannons upgrade adds balls to side cannons only', () {
      d.ownedShips.add('brig');
      d.coins = 1 << 20;
      expect(p.mountShots('brig', Mount.left), 1);
      p.upgradeShip('brig', 'gundeck');
      expect(p.mountShots('brig', Mount.left), 2);
      expect(p.mountShots('brig', Mount.front), 1);
    });

    test('loadouts are per ship and survive save/load and sanitize', () async {
      d.ownedShips.add('corsair');
      d.unlockedWeapons.add('rapid');
      p.setMount('corsair', Mount.left, 'rapid');
      d.loadouts['corsair']!['back'] = 'rapid'; // corsair has no rear mount
      d.loadouts['corsair']!['left#1'] = 'rapid'; // nor a second left slot
      d.loadouts['ghost'] = {'front': 'basic'};
      final storage = MemoryStorage();
      await SaveService(storage).save(d);
      final back = await SaveService(storage).load();
      ProgressionManager(back).sanitize();
      expect(back.loadouts['corsair'], {'left': 'rapid'});
      expect(back.loadouts.containsKey('ghost'), isFalse);
      expect(
        ProgressionManager(back).mountedWeapon('skiff', Mount.front)!.id,
        'basic',
      );
    });
  });

  test('mount arcs only cover their own direction', () {
    // Ship heading east (0): front arc covers a target due east.
    expect(MountArc.covers(0 + Mount.front.angle, 200, 0, 300), isTrue);
    expect(MountArc.covers(0 + Mount.front.angle, 0, 200, 300), isFalse);
    // Right side (y down) covers a target due south.
    expect(MountArc.covers(0 + Mount.right.angle, 0, 200, 300), isTrue);
    expect(MountArc.covers(0 + Mount.left.angle, 0, 200, 300), isFalse);
    expect(MountArc.covers(0, 400, 0, 300), isFalse); // out of range
  });

  test('every mission has a hint, in English and Urdu', () {
    final urdu = RegExp(r'[؀-ۿ]');
    L.language.value = 'ur';
    for (final m in kMissions) {
      expect(m.hint.length, greaterThan(20), reason: m.id);
      expect(urdu.hasMatch(L.t(m.hint)), isTrue, reason: m.id);
    }
    L.language.value = 'en';
  });

  group('Shots are not guided', () {
    Future<ShipWreckGame> start(WidgetTester tester) async {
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
      await tester.pump(const Duration(milliseconds: 16));
      return game;
    }

    Future<double> fireAt(
      WidgetTester tester,
      ShipWreckGame game,
      double angle,
    ) async {
      final e = game.spawner.spawnRegular()!;
      await tester.pump(const Duration(milliseconds: 16));
      final p = game.player.motion;
      e.motion
        ..x = p.x + math.cos(p.heading + angle) * 160
        ..y = p.y + math.sin(p.heading + angle) * 160
        ..maxSpeed = 0
        ..speed = 0;
      e.ai.markDestroyed(); // hold still, don't shoot back
      final hp = e.health.current;
      game.input.fireHeld = true;
      for (var i = 0; i < 25; i++) {
        await tester.pump(const Duration(milliseconds: 33));
      }
      game.input.fireHeld = false;
      return hp - e.health.current;
    }

    testWidgets('an enemy in front of the skiff is hit', (tester) async {
      await setUpServices();
      final game = await start(tester);
      expect(await fireAt(tester, game, 0), greaterThan(0));
    });

    testWidgets('a big ship fires every cannon in a direction', (tester) async {
      final svc = await setUpServices();
      svc.profile.data
        ..ownedShips.add('brig')
        ..selectedShipId = 'brig';
      final game = await start(tester);
      final left = game.player.guns.where((g) => g.mount == Mount.left);
      expect(left.length, 2);
      svc.profile.settings.aimAssist = false; // fire everything
      final before = game.projectiles.activeCount;
      game.player.fireReadyMounts();
      // brig: front 1 + rear 1 + left 2 + right 2 = 6 cannons fire.
      expect(game.projectiles.activeCount - before, 6);
    });

    testWidgets('smart fire shoots only toward enemies, on both sides', (
      tester,
    ) async {
      final svc = await setUpServices();
      svc.profile.data
        ..ownedShips.add('brig')
        ..selectedShipId = 'brig';
      svc.profile.settings.autoFire = false;
      final game = await start(tester);
      final p = game.player.motion;
      EnemyShip place(double angle) {
        final e = game.spawner.spawnRegular()!;
        e.motion
          ..x = p.x + math.cos(p.heading + angle) * 170
          ..y = p.y + math.sin(p.heading + angle) * 170;
        e.ai.markDestroyed();
        return e;
      }

      // Nobody around: only the bow gun answers the fire button.
      var before = game.projectiles.activeCount;
      game.player.fireReadyMounts();
      expect(game.projectiles.activeCount - before, 1);
      for (final g in game.player.guns) {
        g.cooldown.reset();
      }
      // An enemy on the left: both left cannons fire, nothing else.
      place(-math.pi / 2);
      await tester.pump(const Duration(milliseconds: 16));
      before = game.projectiles.activeCount;
      game.player.fireReadyMounts();
      expect(game.projectiles.activeCount - before, 2);
      for (final g in game.player.guns) {
        g.cooldown.reset();
      }
      // Enemies on both sides: left and right fire together.
      place(math.pi / 2);
      await tester.pump(const Duration(milliseconds: 16));
      before = game.projectiles.activeCount;
      game.player.fireReadyMounts();
      expect(game.projectiles.activeCount - before, 4);
    });

    testWidgets('an enemy behind: only the rear cannon fires toward it', (
      tester,
    ) async {
      final svc = await setUpServices();
      svc.profile.settings.autoFire = false;
      final game = await start(tester);
      final p = game.player.motion;
      // Behind and a little to the side, beyond cannon range.
      final e = game.spawner.spawnRegular()!;
      final a = p.heading + math.pi - 0.5;
      e.motion
        ..x = p.x + math.cos(a) * 450
        ..y = p.y + math.sin(a) * 450;
      e.ai.markDestroyed();
      await tester.pump(const Duration(milliseconds: 16));
      final rear = game.player.guns.singleWhere((g) => g.mount == Mount.back);
      final front = game.player.guns.singleWhere((g) => g.mount == Mount.front);
      expect(rear.sensed, isTrue);
      expect(front.sensed, isFalse);
      game.player.fireReadyMounts();
      expect(rear.cooldown.ready, isFalse, reason: 'rear fired');
      expect(front.cooldown.ready, isTrue, reason: 'front held its shot');
      // The ball flies backwards.
      final i = List.generate(
        game.projectiles.capacity,
        (i) => i,
      ).firstWhere((i) => game.projectiles.active[i]);
      final dot =
          game.projectiles.vx[i] * math.cos(p.heading) +
          game.projectiles.vy[i] * math.sin(p.heading);
      expect(dot, lessThan(0));
    });

    testWidgets('auto-fire engages an enemy that comes alongside', (
      tester,
    ) async {
      await setUpServices();
      final game = await start(tester);
      final e = game.spawner.spawnRegular()!;
      final p = game.player.motion;
      e.motion
        ..x = p.x + math.cos(p.heading) * 160
        ..y = p.y + math.sin(p.heading) * 160;
      e.ai.markDestroyed();
      final hp = e.health.current;
      for (var i = 0; i < 25; i++) {
        await tester.pump(const Duration(milliseconds: 33));
      }
      expect(e.health.current, lessThan(hp), reason: 'fired without input');
    });

    testWidgets('an enemy beside the skiff (no side cannons) is missed', (
      tester,
    ) async {
      await setUpServices();
      final game = await start(tester);
      expect(await fireAt(tester, game, math.pi / 2), 0);
    });
  });
}
