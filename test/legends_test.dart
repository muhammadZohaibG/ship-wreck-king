import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/data/missions_data.dart';
import 'package:ship_wreck_king/data/regions_data.dart';
import 'package:ship_wreck_king/data/ships_data.dart';
import 'package:ship_wreck_king/data/upgrades_data.dart';
import 'package:ship_wreck_king/data/weapons_data.dart';
import 'package:ship_wreck_king/game/combat/cannon_projectile.dart';
import 'package:ship_wreck_king/game/mission_sites.dart';
import 'package:ship_wreck_king/game/ship_wreck_game.dart';
import 'package:ship_wreck_king/game/ships/sea_creatures.dart';
import 'package:ship_wreck_king/game/world/world_map.dart';
import 'package:ship_wreck_king/models/enemy_definition.dart';
import 'package:ship_wreck_king/models/mission_definition.dart';
import 'package:ship_wreck_king/screens/gameplay_screen.dart';
import 'package:ship_wreck_king/services/services.dart';

import 'test_helpers.dart';

void doneBefore(Services s, String id) {
  s.profile.data.completedMissions.addAll([
    for (final m in kMissions.takeWhile((m) => m.id != id)) m.id,
  ]);
  s.profile.progression.refreshRegionUnlocks();
}

Future<ShipWreckGame> start(WidgetTester tester, String regionId) async {
  await tester.pumpWidget(
    MaterialApp(home: GameplayScreen(regionId: regionId)),
  );
  final game = tester
      .widget<GameWidget<ShipWreckGame>>(find.byType(GameWidget<ShipWreckGame>))
      .game!;
  for (var i = 0; i < 40 && !game.isReady; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  return game;
}

/// A player who cannot be sunk, so a test can watch what happens.
void tough(ShipWreckGame game) {
  game.player.health.setMax(1e7);
  game.player.health.revive(1e7);
  game.player.invulnerable = 0;
}

/// Clears the sea of everything but [keep].
void clearBut(ShipWreckGame game, Object keep) {
  game.weather.stormsEnabled = false;
  game.weather.storms.clear();
  game.spawner.squads.clear();
  for (final n in [...game.npcs]) {
    if (identical(n, keep)) continue;
    n.removeFromParent();
    game.npcs.remove(n);
  }
}

Future<void> run(WidgetTester tester, int frames) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 33));
  }
}

void main() {
  group('the new missions', () {
    test('there are a hundred, and the new ones follow the crown', () {
      expect(kMissions.length, 100);
      expect(missionById('m70')!.requiresMissionId, 'm13');
      final fresh = [for (var i = 70; i <= 100; i++) missionById('m$i')!];
      final kinds = {for (final m in fresh) m.objective};
      expect(
        kinds,
        containsAll([
          MissionObjective.captureCaptain,
          MissionObjective.rescueCaptain,
          MissionObjective.destroyType,
          MissionObjective.defeatBoss,
          MissionObjective.race,
          MissionObjective.deliverCargo,
        ]),
      );
      final foes = {
        for (final m in fresh)
          if (m.objective == MissionObjective.destroyType) m.enemyType,
      };
      expect(
        foes,
        containsAll([
          EnemyType.shark,
          EnemyType.dragon,
          EnemyType.fortress,
          EnemyType.monster,
        ]),
      );
    });

    test('they pay well, and rematch bosses name a real boss', () {
      for (var i = 70; i <= 100; i++) {
        final m = missionById('m$i')!;
        expect(m.coinReward, greaterThanOrEqualTo(3000), reason: m.id);
      }
      expect(missionById('m100')!.bossId, 'boss_king');
    });
  });

  group('prices', () {
    test('ships, cannons and upgrades cost a lot more than they did', () {
      expect(shipById('corsair').unlockCost, greaterThanOrEqualTo(3000));
      expect(shipById('wreck_king').unlockCost, greaterThanOrEqualTo(40000));
      expect(weaponById('heavy').unlockCost, greaterThanOrEqualTo(2000));
      expect(weaponById('advanced').unlockCost, greaterThanOrEqualTo(20000));
      expect(kHull.baseCost, greaterThanOrEqualTo(250));
      expect(kGunDeck.baseCost, greaterThanOrEqualTo(1500));
    });
  });

  group('enemy strength', () {
    testWidgets('grows with every mission, far past what it used to', (
      tester,
    ) async {
      final s = await setUpServices();
      final game = await start(tester, 'beginners_bay');
      final early = game.spawner.experience;
      doneBefore(s, 'm100');
      final late = game.spawner.experience;
      expect(early, lessThan(1));
      expect(late, greaterThan(1.8));
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('sharks', () {
    testWidgets('circle, dash in and bite', (tester) async {
      final s = await setUpServices();
      doneBefore(s, 'm72');
      final game = await start(tester, 'volcano_isles');
      calmSea(game);
      tough(game);
      final p = game.player;
      p.motion
        ..x = game.map.portX + 900
        ..y = game.map.portY + 900;
      final hp0 = p.health.current;
      final shark = game.spawner.spawnOf(
        EnemyType.shark,
        p.motion.x + 300,
        p.motion.y,
      );
      expect(shark, isA<Shark>());
      await run(tester, 450);
      expect(hp0 - p.health.current, greaterThan(0), reason: 'it bit');
      // A few cannon balls finish it, and that counts for the hunt.
      expect(shark.health.max, lessThan(1000));
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('castles', () {
    test('stand on the coasts of the deeper seas, clear of harbours', () {
      for (final r in kRegions) {
        final map = WorldMap.generate(r);
        if (r.index == 0) expect(map.forts, isEmpty);
        if (r.index >= 4) expect(map.forts.length, greaterThanOrEqualTo(3));
        for (final f in map.forts) {
          for (final h in map.harbors) {
            expect(
              math.sqrt(math.pow(h.x - f.x, 2) + math.pow(h.y - f.y, 2)),
              greaterThan(1000),
              reason: r.id,
            );
          }
        }
      }
    });

    testWidgets('can be shot from the sea over its island, and never turns', (
      tester,
    ) async {
      final s = await setUpServices();
      doneBefore(s, 'm71');
      final game = await start(tester, 'kings_ocean');
      final c = game.npcs.whereType<Castle>().first;
      final f = game.map.forts.first;
      clearBut(game, c);
      tough(game);
      final hp0 = c.health.current;
      // Fire a ball from just off the island's shallows straight at it.
      final d = f.islandRadius + 60;
      final sx = c.motion.x + math.cos(f.facing) * d;
      final sy = c.motion.y + math.sin(f.facing) * d;
      expect(game.map.isBlocked(sx, sy, 40), isFalse, reason: 'open water');
      expect(game.map.lineOfSight(sx, sy, c.motion.x, c.motion.y), isTrue);
      game.projectiles.spawn(
        x: sx,
        y: sy,
        angle: f.facing + math.pi,
        speed: 500,
        damage: 40,
        range: 500,
        team: ProjectilePool.teamPlayer,
        owner: game.player.uid,
      );
      game.player.motion
        ..x = sx
        ..y = sy
        ..speed = 0;
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 33));
      }
      expect(c.health.current, lessThan(hp0), reason: 'the ball hit it');
      expect(c.motion.heading, 0, reason: 'a castle never turns');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('shell any ship that sails near, and can be sunk', (
      tester,
    ) async {
      final s = await setUpServices();
      doneBefore(s, 'm71');
      final game = await start(tester, 'kings_ocean');
      final castles = game.npcs.whereType<Castle>().toList();
      expect(castles, hasLength(game.map.forts.length));
      final c = castles.first;
      clearBut(game, c);
      tough(game);
      final fx = c.motion.x, fy = c.motion.y;
      final face = game.map.forts.first.facing;
      final p = game.player;
      final hp0 = p.health.current;
      var fired = 0;
      for (var i = 0; i < 420; i++) {
        p.motion
          ..x = fx + math.cos(face) * (game.map.forts.first.islandRadius + 200)
          ..y = fy + math.sin(face) * (game.map.forts.first.islandRadius + 200)
          ..speed = 0
          ..pushX = 0
          ..pushY = 0;
        await tester.pump(const Duration(milliseconds: 33));
        for (var k = 0; k < game.projectiles.capacity; k++) {
          if (game.projectiles.active[k] &&
              game.projectiles.owner[k] == c.uid) {
            fired++;
          }
        }
      }
      expect(fired, greaterThan(0), reason: 'its cannons fire');
      expect(hp0 - p.health.current, greaterThan(0));
      expect(c.motion.x, fx, reason: 'a castle does not move');
      // Sinking one counts toward the mission.
      c.hit(1e9, attacker: p.uid, pierce: true);
      await run(tester, 10);
      expect(s.profile.data.missionProgress['m71'], 1);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('the dragon', () {
    testWidgets('lives by the volcano, breathes fire and can be slain', (
      tester,
    ) async {
      final s = await setUpServices();
      doneBefore(s, 'm74');
      final game = await start(tester, 'volcano_isles');
      final dragons = game.npcs.whereType<Dragon>().toList();
      expect(dragons, hasLength(1));
      final d = dragons.first;
      expect(d.def.health, greaterThan(2000));
      final v = game.map.volcano!;
      clearBut(game, d);
      tough(game);
      final p = game.player;
      final hp0 = p.health.current;
      var fire = 0;
      for (var i = 0; i < 700; i++) {
        p.motion
          ..x = v.x + 420
          ..y = v.y + 200
          ..speed = 0
          ..pushX = 0
          ..pushY = 0;
        await tester.pump(const Duration(milliseconds: 33));
        for (var k = 0; k < game.projectiles.capacity; k++) {
          if (game.projectiles.active[k] &&
              game.projectiles.owner[k] == d.uid) {
            fire++;
          }
        }
      }
      expect(fire, greaterThan(0), reason: 'it breathes fire');
      expect(hp0 - p.health.current, greaterThan(0));
      d.hit(1e9, attacker: p.uid, pierce: true);
      await run(tester, 10);
      expect(s.profile.missions.isCompleted('m74'), isTrue);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('enemy captains', () {
    testWidgets('give up when beaten and are taken by sailing alongside', (
      tester,
    ) async {
      final s = await setUpServices();
      doneBefore(s, 'm70');
      final game = await start(tester, 'kings_ocean');
      calmSea(game);
      tough(game);
      final p = game.player;
      final c = game.spawner.spawnOf(
        EnemyType.captain,
        p.motion.x + 350,
        p.motion.y,
      ) as CaptainShip;
      // A blow that would sink him only leaves him beaten.
      c.hit(1e9, attacker: p.uid);
      expect(c.alive, isTrue);
      expect(c.surrendered, isTrue);
      final before = c.health.current;
      c.hit(50, attacker: p.uid);
      expect(
        c.health.current,
        before,
        reason: 'a beaten captain takes no hits',
      );
      expect(s.profile.missions.isCompleted('m70'), isFalse);
      // Alongside him for a few seconds takes him prisoner.
      for (var i = 0; i < 120; i++) {
        p.motion
          ..x = c.motion.x + 60
          ..y = c.motion.y
          ..speed = 0;
        await tester.pump(const Duration(milliseconds: 33));
      }
      expect(s.profile.missions.isCompleted('m70'), isTrue);
      expect(c.isRemoved || c.taken, isTrue);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('escape and fight again if nobody comes for them', (
      tester,
    ) async {
      final s = await setUpServices();
      doneBefore(s, 'm70');
      final game = await start(tester, 'kings_ocean');
      calmSea(game);
      final p = game.player;
      p.motion
        ..x = game.map.portX
        ..y = game.map.portY + 3000;
      final c = game.spawner.spawnOf(
        EnemyType.captain,
        p.motion.x + 3000,
        p.motion.y,
      ) as CaptainShip;
      c.hit(1e9, attacker: p.uid);
      expect(c.surrendered, isTrue);
      for (var i = 0; i < 1000 && c.surrendered; i++) {
        await tester.pump(const Duration(milliseconds: 33));
      }
      expect(c.surrendered, isFalse);
      expect(c.alive, isTrue);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('rescuing the captain', () {
    testWidgets('sink the guards, then cut the chains', (tester) async {
      final s = await setUpServices();
      doneBefore(s, 'm77');
      final game = await start(tester, 'smugglers_strait');
      calmSea(game);
      tough(game);
      // The prison ship and its guards are put out at sea.
      for (var i = 0; i < 200 && game.sites.envoy == null; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final prison = game.sites.envoy;
      expect(prison, isNotNull);
      final guards = game.npcs
          .where((n) => n is! AllyEnvoy && n.alive)
          .toList();
      expect(guards.length, greaterThanOrEqualTo(5));
      final p = game.player;
      final at = game.sites.allyPoint!;
      // With the guards alive the chains hold.
      p.motion
        ..x = at.dx
        ..y = at.dy
        ..speed = 0;
      await run(tester, 120);
      expect(s.profile.missions.isCompleted('m77'), isFalse);
      // Sink every guard; more come when half are gone, so sink those too.
      for (var round = 0; round < 3; round++) {
        for (final g in game.npcs.where((n) => n is! AllyEnvoy).toList()) {
          g.hit(1e9, attacker: p.uid, pierce: true);
        }
        await run(tester, 10);
      }
      for (var i = 0; i < 160; i++) {
        p.motion
          ..x = at.dx
          ..y = at.dy
          ..speed = 0;
        await tester.pump(const Duration(milliseconds: 33));
      }
      expect(s.profile.missions.isCompleted('m77'), isTrue);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('hints', () {
    testWidgets('every new kind of mission points the way', (tester) async {
      final s = await setUpServices();
      doneBefore(s, 'm70');
      final game = await start(tester, 'kings_ocean');
      calmSea(game);
      for (final id in ['m70', 'm71', 'm74', 'm77', 'm72', 'm98', 'm100']) {
        s.profile.data.completedMissions
          ..clear()
          ..addAll([
            for (final m in kMissions.takeWhile((m) => m.id != id)) m.id,
          ]);
        s.profile.progression.refreshRegionUnlocks();
        game.guide.show();
        final t = game.hud.guideToast.value!;
        expect(t.text, isNotEmpty, reason: id);
      }
      await tester.pumpWidget(const SizedBox());
    });
  });
}
