import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/art/island_art.dart';
import 'package:ship_wreck_king/data/dialogue_data.dart';
import 'package:ship_wreck_king/data/enemies_data.dart';
import 'package:ship_wreck_king/data/regions_data.dart';
import 'package:ship_wreck_king/game/ai/enemy_ai_controller.dart';
import 'package:ship_wreck_king/game/ai/enemy_state.dart';
import 'package:ship_wreck_king/game/ships/ship_controller.dart';
import 'package:ship_wreck_king/game/world/world_map.dart';
import 'package:ship_wreck_king/services/dialogue_manager.dart';

WorldMap openSea([List<Obstacle> obstacles = const []]) =>
    WorldMap(size: 4000, obstacles: obstacles, portX: 200, portY: 200);

AiInput input({
  double x = 2000,
  double y = 2000,
  double px = 2000,
  double py = 2000,
  double hp = 1,
  bool alive = true,
  double heading = 0,
}) => AiInput()
  ..x = x
  ..y = y
  ..tx = px
  ..ty = py
  ..hpFraction = hp
  ..hasTarget = alive
  ..heading = heading;

void main() {
  group('Enemy AI', () {
    test('patrols until the player is detected, then chases', () {
      final ai = EnemyAiController(
        def: kRaider,
        homeX: 2000,
        homeY: 2000,
        map: openSea(),
        random: math.Random(1),
      );
      ai.update(0.1, input(px: 3500, py: 2000));
      expect(ai.state, EnemyState.patrol);
      ai.update(0.1, input(px: 2000 + kRaider.detectionRadius - 10));
      expect(ai.state, EnemyState.chase);
      expect(ai.justSpotted, isTrue);
    });

    test('closes to attack range and fires only when lined up', () {
      final ai = EnemyAiController(
        def: kRaider,
        homeX: 2000,
        homeY: 2000,
        map: openSea(),
        random: math.Random(1),
      );
      ai.update(0.1, input(px: 2400));
      final out = ai.update(0.1, input(px: 2250));
      expect(ai.state, EnemyState.attack);
      expect(out.wantsFire, isTrue); // facing the target (heading 0)
      final away = ai.update(0.1, input(px: 2250, heading: math.pi));
      expect(away.wantsFire, isFalse);
    });

    test('does not fire through islands', () {
      final island = const Obstacle(2125, 2000, 60, 60, IslandKind.rocky, 1);
      final ai = EnemyAiController(
        def: kRaider,
        homeX: 2000,
        homeY: 2000,
        map: openSea([island]),
        random: math.Random(1),
      );
      ai.update(0.1, input(px: 2400));
      final out = ai.update(0.1, input(px: 2250));
      expect(ai.state, EnemyState.attack);
      expect(out.wantsFire, isFalse);
    });

    test('retreats once when badly damaged, then returns', () {
      final ai = EnemyAiController(
        def: kScout,
        homeX: 2000,
        homeY: 2000,
        map: openSea(),
        random: math.Random(1),
      );
      ai.update(0.1, input(px: 2200));
      ai.update(0.1, input(px: 2150));
      ai.update(0.1, input(px: 2150, hp: 0.1));
      expect(ai.state, EnemyState.retreat);
      for (var i = 0; i < 40; i++) {
        ai.update(0.1, input(px: 2150, hp: 0.1));
      }
      expect(ai.state, isNot(EnemyState.retreat));
    });

    test('gives up the chase when the player escapes or dies', () {
      final ai = EnemyAiController(
        def: kRaider,
        homeX: 2000,
        homeY: 2000,
        map: openSea(),
        random: math.Random(1),
      );
      ai.update(0.1, input(px: 2300));
      expect(ai.state, isNot(EnemyState.patrol));
      ai.update(0.1, input(px: 2300, alive: false));
      expect(ai.state, EnemyState.patrol);
    });

    test('destroyed enemies produce no steering or fire', () {
      final ai = EnemyAiController(
        def: kElite,
        homeX: 2000,
        homeY: 2000,
        map: openSea(),
      );
      ai.markDestroyed();
      final out = ai.update(0.1, input(px: 2100));
      expect(out.wantsFire, isFalse);
      expect(out.throttle, 0);
    });

    test('steers around an island instead of into it', () {
      final island = const Obstacle(2110, 2000, 60, 60, IslandKind.palm, 1);
      final ai = EnemyAiController(
        def: kRaider,
        homeX: 2000,
        homeY: 2000,
        map: openSea([island]),
        random: math.Random(1),
      );
      final out = ai.update(
        0.1,
        input(px: 2500),
      ); // chase straight through island
      expect(out.desiredHeading, isNot(closeTo(0, 0.1)));
    });
  });

  group('WorldMap', () {
    test('generated regions keep the harbour and spawn clear', () {
      for (final r in kRegions) {
        final m = WorldMap.generate(r);
        expect(m.obstacles.length, greaterThan(5));
        expect(m.isBlocked(m.spawnX, m.spawnY, 40), isFalse, reason: r.id);
      }
    });

    test('resolve pushes ships out of islands and keeps them in bounds', () {
      final m = openSea([
        const Obstacle(1000, 1000, 100, 100, IslandKind.palm, 1),
      ]);
      final s = ShipMotion(
        x: 1010,
        y: 1000,
        maxSpeed: 100,
        acceleration: 10,
        turnRate: 1,
      )..speed = 80;
      expect(m.resolve(s, 20), isTrue);
      expect(
        math.sqrt(math.pow(s.x - 1000, 2) + math.pow(s.y - 1000, 2)),
        greaterThanOrEqualTo(119.9),
      );
      expect(s.speed, lessThan(80));
      final out = ShipMotion(
        x: -50,
        y: 5000,
        maxSpeed: 1,
        acceleration: 1,
        turnRate: 1,
      );
      m.resolve(out, 20);
      expect(m.inBounds(out.x, out.y), isTrue);
    });
  });

  group('DialogueManager', () {
    test('cooldown prevents repeated warnings', () {
      final d = DialogueManager(autoTick: false);
      expect(d.say(DialogueEvent.lowHealth), isTrue);
      d.skip();
      expect(d.say(DialogueEvent.lowHealth), isFalse);
      d.tick(25);
      expect(d.say(DialogueEvent.lowHealth), isTrue);
      d.dispose();
    });

    test(
      'critical lines interrupt; normal lines queue; ambient lines drop',
      () {
        final d = DialogueManager(autoTick: false);
        d.say(DialogueEvent.enemyDestroyed);
        expect(d.current.value!.line.id, startsWith('enemy_destroyed'));
        expect(d.say(DialogueEvent.cannonFire), isFalse); // ambient dropped
        d.say(DialogueEvent.enemySpotted); // normal waits
        expect(d.queuedCount, 1);
        d.say(DialogueEvent.lowHealth); // critical interrupts
        expect(d.current.value!.line.speaker, Speaker.firstMate);
        expect(d.current.value!.line.id, startsWith('low_health'));
        d.tick(4); // critical line ends, queued line is still fresh
        expect(d.current.value!.line.id, startsWith('enemy_spotted'));
        d.dispose();
      },
    );

    test('subtitle-only lines last long enough to read', () {
      final d = DialogueManager(autoTick: false);
      d.say(DialogueEvent.introRedCaptain);
      d.tick(1.5);
      expect(d.current.value, isNotNull);
      d.tick(10);
      expect(d.current.value, isNull);
      d.dispose();
    });

    test('every line has Urdu text and a unique voice id', () {
      final ids = <String>{};
      for (final l in allDialogueLines) {
        expect(RegExp(r'[؀-ۿ]').hasMatch(l.textUr), isTrue, reason: l.id);
        expect(ids.add(l.id), isTrue, reason: 'duplicate ${l.id}');
      }
    });
  });
}
