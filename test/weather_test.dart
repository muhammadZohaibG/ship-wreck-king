import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/data/regions_data.dart';
import 'package:ship_wreck_king/game/ship_wreck_game.dart';
import 'package:ship_wreck_king/game/weather.dart';
import 'package:ship_wreck_king/models/region_definition.dart';
import 'package:ship_wreck_king/screens/gameplay_screen.dart';

import 'test_helpers.dart';

RegionDefinition region(String id) => kRegions.firstWhere((r) => r.id == id);

Future<ShipWreckGame> start(WidgetTester tester) async {
  await tester.pumpWidget(
    const MaterialApp(home: GameplayScreen(regionId: 'beginners_bay')),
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
  group('Storm cells', () {
    test('a storm grows in, rages and fades away', () {
      final s = StormCell(x: 0, y: 0, radius: 800, vx: 0, vy: 0, life: 120);
      expect(s.strength, 0, reason: 'just born');
      s.age = 10;
      expect(s.strength, closeTo(0.5, 1e-9));
      s.age = 60;
      expect(s.strength, 1);
      s.age = 115;
      expect(s.strength, closeTo(0.25, 1e-9));
      s.age = 120;
      expect(s.over, isTrue);
      expect(s.strength, 0);
    });

    test('it is worst in the heart and nothing at the edge', () {
      final s = StormCell(
        x: 100,
        y: 100,
        radius: 800,
        vx: 0,
        vy: 0,
        life: 200,
        age: 60,
      );
      expect(s.at(100, 100), 1);
      expect(
        s.at(100 + 300, 100),
        1,
        reason: 'the inner half is full strength',
      );
      final mid = s.at(100 + 600, 100);
      expect(mid, inExclusiveRange(0.0, 1.0));
      expect(s.at(100 + 790, 100), lessThan(mid));
      expect(s.at(100 + 800, 100), 0);
      expect(s.at(100 + 2000, 100), 0);
    });
  });

  group('The sky', () {
    test('stormy seas are wetter than calm ones, and every sky happens', () {
      Map<Sky, int> tally(RegionDefinition r) {
        final rnd = math.Random(4);
        final t = {for (final s in Sky.values) s: 0};
        for (var i = 0; i < 4000; i++) {
          final s = WeatherSystem.pickSky(r, rnd);
          t[s] = t[s]! + 1;
        }
        return t;
      }

      final calm = tally(region('beginners_bay'));
      final wet = tally(region('stormy_waters'));
      for (final s in Sky.values) {
        expect(calm[s], greaterThan(0), reason: 'calm $s');
        expect(wet[s], greaterThan(0), reason: 'stormy $s');
      }
      expect(wet[Sky.rain]!, greaterThan(calm[Sky.rain]! * 2));
      expect(calm[Sky.clear]!, greaterThan(wet[Sky.clear]!));
    });

    test('a change always goes to a different sky', () {
      final rnd = math.Random(9);
      for (var i = 0; i < 200; i++) {
        final next = WeatherSystem.pickSky(
          region('pirate_coast'),
          rnd,
          not: Sky.rain,
        );
        expect(next, isNot(Sky.rain));
      }
    });

    test('stormy and huge seas have more storms', () {
      expect(
        WeatherSystem.stormCount(region('stormy_waters')),
        greaterThan(WeatherSystem.stormCount(region('beginners_bay'))),
      );
      expect(
        WeatherSystem.stormCount(region('kings_ocean')),
        greaterThanOrEqualTo(3),
      );
    });

    testWidgets('the rain comes in and the sun goes behind it', (tester) async {
      await setUpServices();
      final game = await start(tester);
      calmSea(game);
      final w = game.weather;
      final p = game.player.motion;
      w
        ..sky = Sky.clear
        ..overcast = 0
        ..rain = 0;
      expect(w.rainHere(p.x, p.y), 0);
      w.setSky(Sky.rain, announce: false);
      for (var i = 0; i < 420; i++) {
        await tester.pump(const Duration(milliseconds: 33));
      }
      expect(w.rain, greaterThan(0.6));
      expect(w.rainHere(p.x, p.y), greaterThan(0.4));
      expect(w.overcastHere(p.x, p.y), greaterThan(0.6));
    });
  });

  group('Storms at sea', () {
    testWidgets('there are storms far out, clear of the harbours', (
      tester,
    ) async {
      await setUpServices();
      final game = await start(tester);
      final storms = game.weather.storms;
      expect(storms, isNotEmpty);
      expect(
        storms.length,
        lessThanOrEqualTo(WeatherSystem.stormCount(game.region)),
      );
      final p = game.player.motion;
      for (final s in storms) {
        final d = math.sqrt(math.pow(s.x - p.x, 2) + math.pow(s.y - p.y, 2));
        expect(d, greaterThan(2300), reason: 'not on top of the start');
        for (final h in game.map.harbors) {
          final hd = math.sqrt(math.pow(s.x - h.x, 2) + math.pow(s.y - h.y, 2));
          expect(
            hd,
            greaterThan(s.radius + 500),
            reason: 'harbours stay clear',
          );
        }
      }
    });

    testWidgets('a ship in a storm is slowed, shoved and turned', (
      tester,
    ) async {
      await setUpServices();
      final game = await start(tester);
      calmSea(game);
      final p = game.player.motion;
      final top = game.player.stats.maxSpeed;
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        p.maxSpeed,
        closeTo(top, 1e-6),
        reason: 'fair weather: full speed',
      );

      game.weather.storms.add(
        StormCell(
          x: p.x,
          y: p.y,
          radius: 900,
          vx: 20,
          vy: 0,
          life: 300,
          age: 100,
        ),
      );
      final x0 = p.x, y0 = p.y, h0 = p.heading;
      var turned = 0.0;
      for (var i = 0; i < 90; i++) {
        await tester.pump(const Duration(milliseconds: 33));
        turned = math.max(turned, (p.heading - h0).abs());
      }
      expect(
        p.maxSpeed,
        lessThan(top * 0.7),
        reason: 'slowed in the heart of the storm',
      );
      expect(
        turned,
        greaterThan(0.05),
        reason: 'the bow is knocked off course',
      );
      final moved = math.sqrt(math.pow(p.x - x0, 2) + math.pow(p.y - y0, 2));
      expect(moved, greaterThan(8), reason: 'the wind shoves the ship about');

      // Out of the storm, everything is back to normal.
      game.weather.storms.clear();
      await tester.pump(const Duration(milliseconds: 100));
      expect(p.maxSpeed, closeTo(top, 1e-6));
    });

    testWidgets('enemy ships are caught in storms too', (tester) async {
      await setUpServices();
      final game = await start(tester);
      calmSea(game);
      expect(
        game.weather.speedFactorAt(100, 100),
        1,
        reason: 'no storm, no slowing',
      );
      game.weather.storms.add(
        StormCell(
          x: 100,
          y: 100,
          radius: 900,
          vx: 0,
          vy: 0,
          life: 300,
          age: 100,
        ),
      );
      expect(
        game.weather.speedFactorAt(100, 100),
        closeTo(1 - WeatherSystem.maxSlow, 1e-9),
      );
      expect(game.weather.speedFactorAt(100 + 2000, 100), 1);
    });
  });
}
