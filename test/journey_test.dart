import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/data/missions_data.dart';
import 'package:ship_wreck_king/data/regions_data.dart';
import 'package:ship_wreck_king/data/ocean_graph.dart';
import 'package:ship_wreck_king/game/ship_wreck_game.dart';
import 'package:ship_wreck_king/game/weather.dart';
import 'package:ship_wreck_king/models/faction.dart';
import 'package:ship_wreck_king/models/region_definition.dart';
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

void main() {
  group('Whirlpools come and go in new places', () {
    testWidgets('they form, rage, die away and open again somewhere else', (
      tester,
    ) async {
      final s = await setUpServices();
      doneBefore(s, 'm2'); // stay clear of mission one's distance counter
      final game = await start(tester, 'beginners_bay');
      calmSea(game);
      final w = game.whirlpools.first;
      final x = w.x, y = w.y;
      expect(w.active, isTrue, reason: 'a sea starts with them turning');
      var gone = false, returned = false;
      final spots = <String>{'$x,$y'};
      for (var t = 0; t < 900; t++) {
        w.update(1);
        spots.add('${w.x},${w.y}');
        // Always in open water, away from the harbour.
        expect(game.map.distanceToNearestHarbor(w.x, w.y), greaterThan(600));
        if (w.scale < 0.01) gone = true;
        if (gone && w.scale > 0.99) returned = true;
        if (!w.active) {
          // Nothing pulls or hurts while it is gone.
          expect(w.size, lessThan(w.radius * 0.25));
        }
      }
      expect(gone, isTrue, reason: 'it dies away');
      expect(returned, isTrue, reason: 'and forms again');
      expect(spots.length, greaterThan(2), reason: 'it keeps moving about');
    });

    testWidgets('a gone whirlpool does not hurt a ship in its place', (
      tester,
    ) async {
      final s = await setUpServices();
      doneBefore(s, 'm2');
      final game = await start(tester, 'beginners_bay');
      calmSea(game);
      final w = game.whirlpools.first;
      // Run it until it has died away.
      for (var t = 0; t < 400 && w.active; t++) {
        w.update(1);
      }
      for (var t = 0; t < 400 && w.scale > 0.0; t++) {
        w.update(1);
      }
      expect(w.active, isFalse);
      final p = game.player;
      final hp = p.health.current;
      p.motion
        ..x = w.x
        ..y = w.y;
      for (var i = 0; i < 20; i++) {
        p.motion
          ..x = w.x
          ..y = w.y;
        w.update(0.05);
      }
      expect(p.health.current, hp);
    });

    testWidgets('one set by a mission stays until the mission is over', (
      tester,
    ) async {
      await setUpServices();
      final game = await start(tester, 'beginners_bay');
      calmSea(game);
      final w = game.addWhirlpool(game.map.size / 2 + 800, game.map.size / 2);
      for (var t = 0; t < 600; t++) {
        w.update(1);
      }
      expect(w.scale, 1);
      game.removeWhirlpool(w);
      expect(game.whirlpools.contains(w), isFalse);
    });
  });

  group('Fair weather, and storms that come and go', () {
    test('calm seas are mostly clear and nights are clearer still', () {
      double share(RegionDefinition r, Sky s, double night) {
        final rnd = math.Random(3);
        var n = 0;
        for (var i = 0; i < 5000; i++) {
          if (WeatherSystem.pickSky(r, rnd, night: night) == s) n++;
        }
        return n / 5000;
      }

      final calm = kRegions.firstWhere((r) => r.id == 'beginners_bay');
      final wet = kRegions.firstWhere((r) => r.id == 'stormy_waters');
      expect(share(calm, Sky.clear, 0), greaterThan(0.6));
      expect(share(calm, Sky.rain, 0), lessThan(0.12));
      expect(share(wet, Sky.clear, 0), greaterThan(share(wet, Sky.rain, 0)));
      expect(share(calm, Sky.clear, 1), greaterThan(share(calm, Sky.clear, 0)));
      expect(share(wet, Sky.rain, 1), lessThan(share(wet, Sky.rain, 0)));
    });

    testWidgets('storms form in fixed stormy areas, rage, fade and rest', (
      tester,
    ) async {
      await setUpServices();
      final game = await start(tester, 'stormy_waters');
      final w = game.weather;
      expect(w.areas, isNotEmpty);
      expect(w.storms, isNotEmpty, reason: 'one is already under way');
      // Every storm is over one of the area spots (give or take its drift).
      for (final st in w.storms) {
        final a = st.area!;
        expect(w.areas.contains(a), isTrue);
        expect((st.x - a.x).abs(), lessThan(700));
      }
      final seen = <StormCell>{};
      var quiet = false;
      var max = 0;
      for (var t = 0; t < 1500; t++) {
        w.update(1);
        seen.addAll(w.storms);
        max = math.max(max, w.storms.length);
        if (w.storms.isEmpty) quiet = true;
      }
      expect(seen.length, greaterThan(2), reason: 'new storms keep forming');
      expect(max, lessThanOrEqualTo(w.maxStorms));
      expect(quiet, isTrue, reason: 'the sea has quiet spells with no storm');
      // Each storm formed over an area, never in the open.
      for (final st in seen) {
        expect(w.areas.contains(st.area), isTrue);
      }
    });
  });

  group('Ally and cargo missions', () {
    testWidgets('the ally waits far away; reaching it completes the mission', (
      tester,
    ) async {
      final s = await setUpServices();
      doneBefore(s, 'm47');
      final game = await start(tester, 'forbidden_islands');
      expect(s.profile.missions.currentMission!.id, 'm47');
      for (var i = 0; i < 160; i++) {
        await tester.pump(const Duration(milliseconds: 33));
      }
      final envoy = game.sites.envoy;
      expect(envoy, isNotNull, reason: 'the ally is set out');
      final p = game.player.motion;
      final far = math.sqrt(
        math.pow(envoy!.motion.x - p.x, 2) + math.pow(envoy.motion.y - p.y, 2),
      );
      expect(far, greaterThan(game.map.size * 0.25), reason: 'a long way off');
      expect(envoy.faction, Faction.guard);
      expect(envoy.hit(1e9).dealt, 0, reason: 'it cannot be sunk');
      // The way is hard: the sea holds hostile ships and a mission whirlpool.
      expect(game.npcs.where((e) => game.hostile(game.player, e)), isNotEmpty);
      // The guide points at it.
      game.guide.show();
      expect(game.guide.target, isNotNull);
      // Sailing there completes it.
      game.player.motion
        ..x = envoy.motion.x + 60
        ..y = envoy.motion.y;
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.profile.missions.isCompleted('m47'), isTrue);
    });

    testWidgets(
      'cargo: load it, run the gauntlet, drop it at the far outpost',
      (tester) async {
        final s = await setUpServices();
        doneBefore(s, 'm48');
        final game = await start(tester, 'coral_reefs');
        expect(s.profile.missions.currentMission!.id, 'm48');
        for (var i = 0; i < 160; i++) {
          await tester.pump(const Duration(milliseconds: 33));
        }
        final sites = game.sites;
        expect(sites.carrying, isFalse);
        final crate = sites.cargoTarget!;
        final drop = sites.dropPoint!;
        expect(
          math.sqrt(
            math.pow(drop.dx - crate.dx, 2) + math.pow(drop.dy - crate.dy, 2),
          ),
          greaterThan(game.map.size * 0.3),
          reason: 'the drop is across the sea',
        );
        // Delivering without the cargo does nothing.
        game.player.motion
          ..x = drop.dx
          ..y = drop.dy;
        await tester.pump(const Duration(milliseconds: 100));
        expect(s.profile.missions.isCompleted('m48'), isFalse);
        // Load the crate.
        game.player.motion
          ..x = crate.dx
          ..y = crate.dy;
        await tester.pump(const Duration(milliseconds: 100));
        expect(sites.carrying, isTrue);
        expect(sites.checksLeft, 2, reason: 'two buoys to round first');
        expect(
          sites.cargoTarget,
          isNot(drop),
          reason: 'the arrow leads to the first buoy, not the drop',
        );
        expect(game.player.loadFactor, lessThan(1), reason: 'cargo is heavy');
        // Dropping it before rounding the buoys does nothing.
        game.player.motion
          ..x = drop.dx
          ..y = drop.dy;
        await tester.pump(const Duration(milliseconds: 100));
        expect(s.profile.missions.isCompleted('m48'), isFalse);
        game.player.motion
          ..x = crate.dx
          ..y = crate.dy;
        await tester.pump(const Duration(milliseconds: 100));
        // Pirates come for the cargo ship while it sails.
        final sent = sites.ambushesSent;
        game.player.motion
          ..x = crate.dx + 400
          ..y = crate.dy;
        for (var i = 0; i < 480; i++) {
          game.player.health.revive(game.player.health.max);
          game.player.invulnerable = 2;
          await tester.pump(const Duration(milliseconds: 33));
        }
        expect(
          sites.ambushesSent,
          greaterThan(sent),
          reason: 'an ambush is sprung',
        );
        // Hard knocks wreck the cargo.
        expect(sites.carrying, isTrue);
        game.player.invulnerable = 0;
        game.player.health.revive(game.player.health.max);
        game.player.hit(game.player.health.max * 0.7, pierce: true);
        await tester.pump(const Duration(milliseconds: 100));
        expect(sites.carrying, isFalse, reason: 'the cargo broke up');
        // A fresh crate is set out a few seconds later.
        game.player.health.revive(game.player.health.max);
        for (var i = 0; i < 200; i++) {
          await tester.pump(const Duration(milliseconds: 33));
        }
        expect(sites.cargoTarget, isNotNull, reason: 'a new crate');
        expect(sites.carrying, isFalse);
      },
    );

    testWidgets('delivering the cargo completes the mission', (tester) async {
      final s = await setUpServices();
      doneBefore(s, 'm48');
      final game = await start(tester, 'coral_reefs');
      for (var i = 0; i < 160; i++) {
        await tester.pump(const Duration(milliseconds: 33));
      }
      final crate = game.sites.cargoTarget!;
      final drop = game.sites.dropPoint!;
      game.player.motion
        ..x = crate.dx
        ..y = crate.dy;
      await tester.pump(const Duration(milliseconds: 100));
      expect(game.sites.carrying, isTrue);
      // Round both buoys, then drop it.
      for (var i = 0; i < 2; i++) {
        final buoy = game.sites.cargoTarget!;
        game.player.motion
          ..x = buoy.dx
          ..y = buoy.dy;
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(game.sites.checksLeft, 0);
      game.player.motion
        ..x = drop.dx
        ..y = drop.dy;
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.profile.missions.isCompleted('m48'), isTrue);
    });
  });

  group('Mission guide wording', () {
    testWidgets('a goal in another sea says how to get there truthfully', (
      tester,
    ) async {
      final s = await setUpServices();
      doneBefore(s, 'm25'); // the Reef Tyrant lives in the Coral Reefs
      final game = await start(tester, 'beginners_bay');
      calmSea(game);
      game.guide.show();
      final t = game.hud.guideToast.value!;
      expect(t.text, contains('Coral Reefs'));
      // The way there is through the cloud gates, not a button or a chart.
      expect(t.text, contains('cloud gate'));
      expect(t.text, isNot(contains('Sail button')));
      expect(t.text, isNot(contains('sea chart')));
      // The arrow points at the gate that leads toward the Coral Reefs, and
      // the words name its edge of the sea.
      final next = nextOceanToward(
        'beginners_bay',
        'coral_reefs',
        canEnter: s.profile.progression.isRegionUnlocked,
      )!;
      final gate = game.map.gateTo(next)!;
      expect(t.text, contains('${gate.side.label.toLowerCase()} edge'));
      expect(game.guide.target, Offset(gate.x, gate.y));
      // The pause menu has no map or dockyard, so it must not be promised.
      expect(t.text, isNot(contains('pause')));
      expect(t.text, contains(s.profile.missions.currentMission!.hint));
    });
  });

  group('Gate hints', () {
    testWidgets('a hunt set in another sea points at the gate when nothing '
        'is in sight', (tester) async {
      final s = await setUpServices();
      doneBefore(s, 'm6'); // m6: sink ships on the Pirate Coast
      expect(s.profile.missions.currentMission!.id, 'm6');
      final game = await start(tester, 'beginners_bay');
      calmSea(game);
      game.guide.show();
      final t = game.hud.guideToast.value!;
      expect(t.text, contains('cloud gate'));
      expect(t.text, isNot(contains('Sail to Pirate')));
      expect(game.guide.target, isNotNull);
    });
  });

  group('No button to jump to another sea', () {
    testWidgets('a goal in another sea shows no Sail button at all', (
      tester,
    ) async {
      final s = await setUpServices();
      doneBefore(s, 'm25');
      final game = await start(tester, 'beginners_bay');
      calmSea(game);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('Sail to '), findsNothing);
      expect(game.region.id, 'beginners_bay');
    });
  });
}
