import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/data/missions_data.dart';
import 'package:ship_wreck_king/data/regions_data.dart';
import 'package:ship_wreck_king/services/services.dart';
import 'package:ship_wreck_king/game/ship_wreck_game.dart';
import 'package:ship_wreck_king/game/ships/sea_monster.dart';
import 'package:ship_wreck_king/game/world/world_map.dart';
import 'package:ship_wreck_king/screens/gameplay_screen.dart';

import 'test_helpers.dart';

/// Marks every mission before [id] as done, so teleporting about does not
/// finish a sailing mission and pause the game.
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
  test('deep seas have monster lairs, clear of harbours and islands', () {
    final counts = {
      for (final r in kRegions) r.id: WorldMap.generate(r).lairs.length,
    };
    expect(counts['beginners_bay'], 0);
    expect(counts['pirate_coast'], 0);
    expect(counts['coral_reefs'], 2);
    expect(counts['volcano_isles'], 3);
    for (final r in kRegions) {
      final map = WorldMap.generate(r);
      for (final l in map.lairs) {
        for (final h in map.harbors) {
          expect(
            math.sqrt(math.pow(h.x - l.x, 2) + math.pow(h.y - l.y, 2)),
            greaterThan(l.radius + 800),
            reason: r.id,
          );
        }
        expect(map.obstacleAt(l.x, l.y, 300), isNull, reason: r.id);
      }
    }
  });

  testWidgets('a kraken is huge, tough and lives in its lair', (tester) async {
    doneBefore(await setUpServices(), 'm37');
    final game = await start(tester, 'coral_reefs');
    final monsters = game.npcs.whereType<SeaMonster>().toList();
    expect(monsters, hasLength(game.map.lairs.length));
    for (final m in monsters) {
      expect(m.def.health, greaterThan(2000));
      expect(m.def.armor, greaterThan(20));
      expect(m.style.length, greaterThan(200));
      expect(m.def.range, 0, reason: 'no cannons');
      final l = game.map.lairAt(m.motion.x, m.motion.y)!;
      expect(l, isNotNull);
    }
  });

  testWidgets('it attacks with tentacles, not cannons, and never leaves its '
      'lair', (tester) async {
    doneBefore(await setUpServices(), 'm37');
    final game = await start(tester, 'coral_reefs');
    final m = game.npcs.whereType<SeaMonster>().first;
    final lair = game.map.lairAt(m.motion.x, m.motion.y)!;
    final p = game.player;
    p.health.setMax(1e7);
    p.health.revive(1e7);
    p.invulnerable = 0;
    final hp0 = p.health.current;
    var maxFromLair = 0.0;
    var shots = 0;
    for (var i = 0; i < 600; i++) {
      // The player sits close to the monster, inside the lair.
      p.motion
        ..x = m.motion.x + 230
        ..y = m.motion.y
        ..speed = 0
        ..pushX = 0
        ..pushY = 0;
      await tester.pump(const Duration(milliseconds: 33));
      final d = math.sqrt(
        math.pow(m.motion.x - lair.x, 2) + math.pow(m.motion.y - lair.y, 2),
      );
      maxFromLair = math.max(maxFromLair, d);
      for (var k = 0; k < game.projectiles.capacity; k++) {
        if (game.projectiles.active[k] && game.projectiles.owner[k] == m.uid) {
          shots++;
        }
      }
    }
    expect(shots, 0, reason: 'it never fires a cannonball');
    expect(
      hp0 - p.health.current,
      greaterThan(p.health.max * 0.02),
      reason: 'the tentacles hurt',
    );
    expect(maxFromLair, lessThan(lair.radius), reason: 'it stays in its lair');
  });

  testWidgets('it hits every ship in the circle, not only the player', (
    tester,
  ) async {
    doneBefore(await setUpServices(), 'm37');
    final game = await start(tester, 'coral_reefs');
    final m = game.npcs.whereType<SeaMonster>().first;
    final p = game.player;
    p.health.setMax(1e7);
    p.health.revive(1e7);
    final other = game.npcs.firstWhere((e) => e is! SeaMonster);
    var hurt = false;
    final hp = other.health.current;
    for (var i = 0; i < 400 && !hurt; i++) {
      p.motion
        ..x = m.motion.x + 260
        ..y = m.motion.y
        ..speed = 0;
      other.motion
        ..x = m.motion.x + 300
        ..y = m.motion.y + 40
        ..speed = 0;
      await tester.pump(const Duration(milliseconds: 33));
      hurt = other.health.current < hp;
    }
    expect(hurt, isTrue, reason: 'ships of every flag feel its tentacles');
  });

  testWidgets('it mends when left alone, so hit-and-run does not work', (
    tester,
  ) async {
    doneBefore(await setUpServices(), 'm37');
    final game = await start(tester, 'coral_reefs');
    final m = game.npcs.whereType<SeaMonster>().first;
    m.health.takeDamage(m.health.max * 0.4, pierce: true);
    final hp = m.health.current;
    // The player is far away: nobody in the lair.
    game.player.motion
      ..x = game.map.portX
      ..y = game.map.portY;
    for (var i = 0; i < 700; i++) {
      await tester.pump(const Duration(milliseconds: 33));
    }
    expect(m.health.current, greaterThan(hp));
  });

  testWidgets('a slain kraken comes back to its lair later', (tester) async {
    doneBefore(await setUpServices(), 'm37');
    final game = await start(tester, 'coral_reefs');
    final n = game.npcs.whereType<SeaMonster>().length;
    final m = game.npcs.whereType<SeaMonster>().first;
    m.hit(1e9, pierce: true);
    expect(m.alive, isFalse);
    game.player.motion
      ..x = game.map.portX
      ..y = game.map.portY;
    for (var i = 0; i < 30; i++) {
      game.spawner.update(10);
    }
    expect(game.npcs.whereType<SeaMonster>().where((e) => e.alive).length, n);
  });
}
