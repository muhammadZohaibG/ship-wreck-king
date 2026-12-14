import 'dart:convert';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/data/missions_data.dart';
import 'package:ship_wreck_king/game/ship_wreck_game.dart';
import 'package:ship_wreck_king/game/world/sea_life.dart';
import 'package:ship_wreck_king/models/mission_definition.dart';
import 'package:ship_wreck_king/models/player_save_data.dart';
import 'package:ship_wreck_king/screens/gameplay_screen.dart';
import 'package:ship_wreck_king/services/save_service.dart';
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

void main() {
  test('the missions form one unbroken chain, in order', () {
    expect(kMissions.length, 100);
    for (var i = 0; i < kMissions.length; i++) {
      expect(kMissions[i].order, i + 1, reason: kMissions[i].id);
      expect(
        kMissions[i].requiresMissionId,
        i == 0 ? isNull : kMissions[i - 1].id,
        reason: kMissions[i].id,
      );
    }
    expect(missionById('m13')!.order, 69, reason: 'the crown ends the story');
    expect(kMissions.last.id, 'm100', reason: 'the Emperor returns last');
  });

  test('every sea has new missions, and the hard kinds are all there', () {
    for (final id in [for (var i = 54; i <= 69; i++) 'm$i']) {
      expect(missionById(id), isNotNull, reason: id);
    }
    final objectives = {
      for (var i = 54; i <= 69; i++) missionById('m$i')!.objective,
    };
    expect(
      objectives,
      containsAll([
        MissionObjective.race,
        MissionObjective.deliverCargo,
        MissionObjective.discover,
        MissionObjective.destroyType,
        MissionObjective.lootWrecks,
        MissionObjective.sailDistance,
      ]),
    );
    // Kraken hunts need more than one kill.
    expect(missionById('m63')!.target, 2);
    expect(missionById('m69')!.target, 2);
  });

  test('older missions ask for more than they did', () {
    expect(missionById('m2')!.target, 4);
    expect(missionById('m6')!.target, 8);
    expect(missionById('m15')!.target, 12);
    expect(missionById('m19')!.target, 16);
  });

  test(
    'a captain on version 6 is credited with the new missions behind them',
    () {
      final old = PlayerSaveData.newGame().toJson()
        ..['version'] = 6
        ..['completedMissions'] = [
          for (final m in kMissions.take(14))
            if (int.parse(m.id.substring(1)) < 54) m.id,
        ];
      final d = SaveService.decode(jsonEncode(old))!;
      // The first missions are done, so the new ones before them are too.
      for (final id in ['m54', 'm55']) {
        expect(d.completedMissions.contains(id), isTrue, reason: id);
      }
      // One further on is still to be done.
      expect(d.completedMissions.contains('m69'), isFalse);
    },
  );

  testWidgets('a hidden chest is not pointed at exactly', (tester) async {
    final s = await setUpServices();
    doneBefore(s, 'm3');
    final game = await start(tester, 'beginners_bay');
    expect(s.profile.missions.currentMission!.id, 'm3');
    final chests = game.pickups.where((p) => !p.collected);
    expect(chests, isNotEmpty);
    // Far from every chest: only a direction and a search area are given.
    game.player.motion
      ..x = game.map.size * 0.06
      ..y = game.map.size * 0.06;
    final far = chests.every(
      (c) =>
          (Offset(c.position.x, c.position.y) -
                  Offset(game.player.motion.x, game.player.motion.y))
              .distance >
          2500,
    );
    expect(far, isTrue);
    game.guide.show();
    final text = game.hud.guideToast.value!.text;
    expect(text, contains('hidden somewhere'));
    expect(text, contains('Search a wide area'));
    expect(text, isNot(contains('straight ahead')));
    // The arrow points to the middle of a wide area, not at any chest.
    final t = game.guide.target!;
    for (final c in chests) {
      expect(
        (Offset(c.position.x, c.position.y) - t).distance,
        greaterThan(150),
        reason: 'not on top of a chest',
      );
    }
    // Right beside one, the guide only says to look carefully.
    final c0 = chests.first;
    game.player.motion
      ..x = c0.position.x + 40
      ..y = c0.position.y;
    game.guide.show();
    expect(
      game.hud.guideToast.value!.text,
      contains('Look carefully all around you'),
    );
  });

  test('finding things takes getting close', () {
    expect(VolcanoLandmark.findRange, lessThan(500));
    expect(Whale.spotRange, lessThan(260));
    expect(Whale.surfaceTime, lessThan(7));
  });
}
