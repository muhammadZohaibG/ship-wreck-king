import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/data/missions_data.dart';
import 'package:ship_wreck_king/data/regions_data.dart';
import 'package:ship_wreck_king/game/missions/game_event.dart';
import 'package:ship_wreck_king/game/missions/mission_manager.dart';
import 'package:ship_wreck_king/game/progression/progression_manager.dart';
import 'package:ship_wreck_king/game/ship_wreck_game.dart';
import 'package:ship_wreck_king/game/ships/sea_monster.dart';
import 'package:ship_wreck_king/game/world/treasure_component.dart';
import 'package:ship_wreck_king/game/world/world_map.dart';
import 'package:ship_wreck_king/models/enemy_definition.dart';
import 'package:ship_wreck_king/models/faction.dart';
import 'package:ship_wreck_king/models/mission_definition.dart';
import 'package:ship_wreck_king/models/player_save_data.dart';
import 'package:ship_wreck_king/screens/gameplay_screen.dart';
import 'package:ship_wreck_king/services/services.dart';

import 'test_helpers.dart';

/// Marks every mission before [id] as done, so [id] is the current one.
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

void main() {
  group('Bigger seas with more dockyards', () {
    test('every sea is wide and has a home port plus three outposts', () {
      for (final r in kRegions) {
        final map = WorldMap.generate(r);
        expect(map.size, greaterThanOrEqualTo(14000), reason: r.id);
        expect(map.outposts, hasLength(3), reason: r.id);
        expect(map.harbors, hasLength(4), reason: r.id);
        // Four fort islands, drawn as harbours.
        expect(
          map.obstacles.where((o) => o.seed == WorldMap.harborSeed),
          hasLength(4),
          reason: r.id,
        );
        for (final h in map.outposts) {
          expect(map.inBounds(h.x, h.y, 400), isTrue, reason: r.id);
          expect(map.distanceToPort(h.x, h.y), greaterThan(map.size * 0.3));
          // Another dockyard is a real trip away.
          for (final o in map.outposts) {
            if (identical(o, h)) continue;
            expect(
              math.sqrt(math.pow(o.x - h.x, 2) + math.pow(o.y - h.y, 2)),
              greaterThan(4000),
              reason: r.id,
            );
          }
        }
      }
    });

    test('the harbour closest to a ship is the one it can dock at', () {
      final map = WorldMap.generate(kRegions.first);
      final out = map.outposts.first;
      expect(map.nearestHarbor(out.x + 100, out.y).home, isFalse);
      expect(map.distanceToNearestHarbor(out.x + 100, out.y), closeTo(100, 1));
      expect(map.nearestHarbor(map.portX + 50, map.portY).home, isTrue);
    });

    test('each outpost is guarded and clear of pirate waters', () {
      for (final r in kRegions) {
        final map = WorldMap.generate(r);
        final guards = map.territories.where((t) => t.faction == Faction.guard);
        expect(guards, hasLength(4), reason: r.id);
        for (final h in map.outposts) {
          final owner = map.territoryAt(h.x, h.y);
          expect(owner?.faction, Faction.guard, reason: r.id);
        }
        // No island sits on top of a harbour.
        for (final o in map.obstacles) {
          if (o.seed == WorldMap.harborSeed) continue;
          for (final h in map.harbors) {
            final d = math.sqrt(
              math.pow(o.x - h.x, 2) + math.pow(o.y - h.y, 2),
            );
            expect(d, greaterThan(500), reason: r.id);
          }
        }
      }
    });

    test('only the Volcano Isles hold the volcano', () {
      for (final r in kRegions) {
        final map = WorldMap.generate(r);
        if (r.id == 'volcano_isles') {
          final v = map.volcano!;
          expect(map.inBounds(v.x, v.y, 400), isTrue);
          expect(
            map.obstacles.any((o) => o.seed == WorldMap.volcanoSeed),
            isTrue,
          );
        } else {
          expect(map.volcano, isNull, reason: r.id);
        }
      }
    });

    testWidgets('a captain can dock at an outpost, not out at sea', (
      tester,
    ) async {
      final s = await setUpServices();
      doneBefore(s, 'm33');
      final game = await start(tester, 'beginners_bay');
      final h = game.map.outposts.first;
      game.player.motion
        ..x = h.x + 200
        ..y = h.y;
      await tester.pump(const Duration(milliseconds: 100));
      expect(game.hud.canDock.value, isTrue);
      final far = game.map.randomOpenPoint(
        math.Random(1),
        game.map.size / 2,
        game.map.size / 2,
        game.map.size * 0.15,
        game.map.size * 0.2,
      )!;
      game.player.motion
        ..x = far.$1
        ..y = far.$2;
      await tester.pump(const Duration(milliseconds: 100));
      if (game.map.distanceToNearestHarbor(far.$1, far.$2) >
          WorldMap.dockRange) {
        expect(game.hud.canDock.value, isFalse);
      }
    });
  });

  group('Whirlpools hurt everything inside their radius', () {
    testWidgets('damage grows toward the eye and stops at the edge', (
      tester,
    ) async {
      final s = await setUpServices();
      // Teleporting about would count as sailing and finish mission one.
      doneBefore(s, 'm2');
      final game = await start(tester, 'beginners_bay');
      calmSea(game);
      final w = game.whirlpools.first;
      final p = game.player;
      Future<double> lost(double fromEye) async {
        p.health.revive(p.health.max);
        final hp = p.health.current;
        for (var i = 0; i < 45; i++) {
          p.motion
            ..x = w.x + fromEye
            ..y = w.y
            ..speed = 0
            ..pushX = 0
            ..pushY = 0;
          await tester.pump(const Duration(milliseconds: 33));
        }
        return hp - p.health.current;
      }

      final outside = await lost(w.radius * 1.25);
      final rim = await lost(w.radius * 0.85);
      final eye = await lost(w.radius * 0.1);
      expect(outside, 0, reason: 'outside the whirlpool nothing happens');
      expect(rim, greaterThan(0), reason: 'even the edge wears the hull down');
      expect(eye, greaterThan(rim * 2), reason: 'the eye is far worse');
    });
  });

  group('New mission types', () {
    late PlayerSaveData data;
    late ProgressionManager prog;
    late MissionManager missions;
    setUp(() {
      data = PlayerSaveData.newGame();
      prog = ProgressionManager(data);
      missions = MissionManager(data, prog);
    });

    MissionDefinition current(String id) {
      data.completedMissions.addAll([
        for (final m in kMissions.takeWhile((m) => m.id != id)) m.id,
      ]);
      expect(missions.currentMission!.id, id);
      return missionById(id)!;
    }

    test('a whale sighting counts only for a whale mission', () {
      final m = current('m33'); // two whales
      missions.handle(GameEvent.landmarkFound(LandmarkKind.volcano));
      expect(missions.progressOf(m), 0);
      missions.handle(GameEvent.landmarkFound(LandmarkKind.whales));
      expect(missions.progressOf(m), 1);
      final done = missions.handle(
        GameEvent.landmarkFound(LandmarkKind.whales),
      );
      expect(done.map((c) => c.mission.id), ['m33']);
    });

    test('the volcano and the rare chest each have their own mission', () {
      final volcano = current('m35');
      missions.handle(GameEvent.landmarkFound(LandmarkKind.rareTreasure));
      expect(missions.isCompleted('m35'), isFalse);
      missions.handle(GameEvent.landmarkFound(LandmarkKind.volcano));
      expect(missions.isCompleted(volcano.id), isTrue);
    });

    test('only looted wrecks advance a looting mission', () {
      final m = current('m34'); // three wrecks
      missions.handle(GameEvent.treasureCollected());
      missions.handle(GameEvent.enemyDestroyed(EnemyType.scout));
      expect(missions.progressOf(m), 0);
      for (var i = 0; i < 3; i++) {
        missions.handle(GameEvent.wreckLooted());
      }
      expect(missions.isCompleted('m34'), isTrue);
    });

    test('winning a race completes a racing mission', () {
      current('m38');
      missions.handle(GameEvent.enemyDestroyed(EnemyType.guard));
      expect(missions.isCompleted('m38'), isFalse);
      missions.handle(GameEvent.raceWon());
      expect(missions.isCompleted('m38'), isTrue);
    });

    test('monster hunts count sea monsters and nothing else', () {
      current('m37');
      missions.handle(GameEvent.enemyDestroyed(EnemyType.elite));
      expect(missions.isCompleted('m37'), isFalse);
      missions.handle(GameEvent.enemyDestroyed(EnemyType.monster));
      expect(missions.isCompleted('m37'), isTrue);
    });

    test('every new mission sits in a sea that has it, in order', () {
      final ids = kMissions.map((m) => m.id).toSet();
      expect(ids.length, kMissions.length);
      expect(kMissions.length, greaterThanOrEqualTo(40));
      for (final m in kMissions) {
        expect(kRegions.any((r) => r.id == m.regionId), isTrue, reason: m.id);
        if (m.objective == MissionObjective.discover) {
          expect(m.landmark, isNotNull, reason: m.id);
        }
      }
      // Each kind of new mission is in the game.
      for (final k in LandmarkKind.values) {
        expect(
          kMissions.any(
            (m) => m.objective == MissionObjective.discover && m.landmark == k,
          ),
          isTrue,
          reason: '$k',
        );
      }
      for (final o in [MissionObjective.lootWrecks, MissionObjective.race]) {
        expect(kMissions.any((m) => m.objective == o), isTrue, reason: '$o');
      }
      expect(kMissions.any((m) => m.enemyType == EnemyType.monster), isTrue);
    });
  });

  group('At sea', () {
    testWidgets('sailing up to a whale spots it', (tester) async {
      final s = await setUpServices();
      doneBefore(s, 'm33');
      final game = await start(tester, 'beginners_bay');
      calmSea(game);
      final whale = game.whales.first;
      while (!whale.surfaced) {
        whale.update(0.5);
      }
      final p = game.player.motion;
      whale
        ..x = p.x + 120
        ..y = p.y;
      await tester.pump(const Duration(milliseconds: 100));
      expect(whale.spotted, isTrue);
      expect(s.profile.missions.progressOf(missionById('m33')!), 1);
    });

    testWidgets('a rare golden chest is hidden for a treasure hunt', (
      tester,
    ) async {
      final s = await setUpServices();
      doneBefore(s, 'm36');
      final game = await start(tester, 'forbidden_islands');
      calmSea(game);
      final rare = game.pickups.where((p) => p.rare).toList();
      expect(rare, hasLength(1));
      // It is a journey away from the harbour.
      expect(
        game.map.distanceToPort(rare.first.position.x, rare.first.position.y),
        greaterThan(game.map.size * 0.17),
      );
      // Sailing over it finds it.
      game.player.motion
        ..x = rare.first.position.x
        ..y = rare.first.position.y;
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.profile.missions.isCompleted('m36'), isTrue);
    });

    testWidgets('looting a floating wreck counts toward a looting mission', (
      tester,
    ) async {
      final s = await setUpServices();
      doneBefore(s, 'm34');
      final game = await start(tester, 'pirate_coast');
      calmSea(game);
      final p = game.player.motion;
      final wreck = PickupComponent(
        kind: PickupKind.wreck,
        uid: game.nextUid(),
        coins: 20,
        x: p.x,
        y: p.y,
      );
      game.pickups.add(wreck);
      game.sea.add(wreck);
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.profile.missions.progressOf(missionById('m34')!), 1);
    });

    testWidgets('a monster hunt puts a sea monster in the water', (
      tester,
    ) async {
      final s = await setUpServices();
      doneBefore(s, 'm37');
      final game = await start(tester, 'coral_reefs');
      final monsters = game.npcs.whereType<SeaMonster>().toList();
      expect(monsters, isNotEmpty);
      final m = monsters.first;
      // It is fought like a ship: hits hurt it and it can be sunk.
      final hp = m.health.current;
      m.hit(30);
      expect(m.health.current, lessThan(hp));
      m.hit(1e6);
      expect(m.alive, isFalse);
    });

    testWidgets('a race: the flag is set, the racer is unsinkable, the first '
        'across wins', (tester) async {
      final s = await setUpServices();
      doneBefore(s, 'm38');
      final game = await start(tester, 'smugglers_strait');
      calmSea(game);
      game.race.startNow();
      final goal = game.race.goal!;
      final racer = game.race.racer!;
      expect(game.race.running, isTrue);
      // It cannot be shot out of the race.
      expect(racer.hit(1e6).dealt, 0);
      expect(racer.alive, isTrue);
      // It sails for the flag.
      final d0 = math.sqrt(
        math.pow(racer.motion.x - goal.x, 2) +
            math.pow(racer.motion.y - goal.y, 2),
      );
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 33));
      }
      final d1 = math.sqrt(
        math.pow(racer.motion.x - goal.x, 2) +
            math.pow(racer.motion.y - goal.y, 2),
      );
      expect(d1, lessThan(d0 - 40), reason: 'the racer makes ground');
      // The player gets there first.
      game.player.motion
        ..x = goal.x
        ..y = goal.y;
      await tester.pump(const Duration(milliseconds: 100));
      expect(game.race.wins, 1);
      expect(s.profile.missions.isCompleted('m38'), isTrue);
      expect(game.race.running, isFalse);
    });

    testWidgets('the course is full of mines, whirlpools and pirates', (
      tester,
    ) async {
      final s = await setUpServices();
      doneBefore(s, 'm38');
      final game = await start(tester, 'smugglers_strait');
      calmSea(game);
      final whirl0 = game.whirlpools.length;
      game.race.startNow();
      expect(game.race.mines.length, greaterThan(10));
      expect(game.whirlpools.length, greaterThan(whirl0));
      expect(game.npcs.where((e) => game.hostile(game.player, e)), isNotEmpty);
      // A mine hurts the captain's hull and slows the ship.
      final p = game.player;
      p.health.revive(p.health.max);
      final mine = game.race.mines.first;
      p.motion
        ..x = mine.x
        ..y = mine.y;
      final hp = p.health.current;
      await tester.pump(const Duration(milliseconds: 100));
      expect(mine.spent, isTrue);
      expect(p.health.current, lessThan(hp));
      expect(p.slowTime, greaterThan(0));
      // The racer is quicker than it used to be.
      expect(game.race.racer!.motion.maxSpeed, greaterThan(0));
      // The course is cleared when the race ends.
      final goal = game.race.goal!;
      p.motion
        ..x = goal.x
        ..y = goal.y;
      await tester.pump(const Duration(milliseconds: 100));
      expect(game.race.mines, isEmpty);
      expect(game.whirlpools.length, whirl0);
    });

    testWidgets('a lost race is not a win and starts over', (tester) async {
      final s = await setUpServices();
      doneBefore(s, 'm38');
      final game = await start(tester, 'smugglers_strait');
      calmSea(game);
      game.race.startNow();
      final goal = game.race.goal!;
      game.race.racer!.motion
        ..x = goal.x
        ..y = goal.y;
      await tester.pump(const Duration(milliseconds: 100));
      expect(game.race.wins, 0);
      expect(s.profile.missions.isCompleted('m38'), isFalse);
      expect(game.race.running, isFalse);
    });
  });
}
