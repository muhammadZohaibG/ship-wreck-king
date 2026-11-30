import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/data/enemies_data.dart';
import 'package:ship_wreck_king/data/factions_data.dart';
import 'package:ship_wreck_king/data/regions_data.dart';
import 'package:ship_wreck_king/data/weapons_data.dart';
import 'package:ship_wreck_king/game/ai/enemy_ai_controller.dart';
import 'package:ship_wreck_king/game/combat/cannon_projectile.dart';
import 'package:ship_wreck_king/game/game_hud_state.dart';
import 'package:ship_wreck_king/game/mission_guide.dart';
import 'package:ship_wreck_king/game/ship_wreck_game.dart';
import 'package:ship_wreck_king/game/ships/enemy_ship.dart';
import 'package:ship_wreck_king/game/world/treasure_component.dart';
import 'package:ship_wreck_king/game/world/world_map.dart';
import 'package:ship_wreck_king/models/enemy_definition.dart';
import 'package:ship_wreck_king/models/faction.dart';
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
  return game;
}

/// A ship of [faction] at (x, y) that holds still unless [active].
EnemyShip place(
  ShipWreckGame game,
  Faction faction,
  double x,
  double y, {
  EnemyDefinition def = kRaider,
  bool active = false,
}) {
  final e = EnemyShip(
    def: def,
    ai: EnemyAiController(
      def: def,
      homeX: x,
      homeY: y,
      map: game.map,
      random: math.Random(3),
    ),
    x: x,
    y: y,
    difficulty: 1,
    uid: game.nextUid(),
    faction: faction,
  );
  if (!active) e.ai.markDestroyed();
  game.addEnemy(e);
  return e;
}

/// Fires one ball from ship [from] (uid) at (x, y) heading [angle].
void shoot(
  ShipWreckGame game,
  int owner,
  double x,
  double y,
  double angle, {
  double damage = 10,
}) {
  game.projectiles.spawn(
    x: x,
    y: y,
    angle: angle,
    speed: 400,
    damage: damage,
    range: 600,
    team: ProjectilePool.teamEnemy,
    owner: owner,
  );
}

void main() {
  group('Factions', () {
    test('who fights whom', () {
      expect(factionsHostile(Faction.player, Faction.guard), isFalse);
      expect(factionsHostile(Faction.crimson, Faction.crimson), isFalse);
      expect(factionsHostile(Faction.crimson, Faction.blackTide), isTrue);
      expect(factionsHostile(Faction.crimson, Faction.player), isTrue);
      expect(factionsHostile(Faction.guard, Faction.blackTide), isTrue);
      expect(factionsHostile(Faction.rogue, Faction.rogue), isTrue);
      expect(factionsHostile(Faction.titan, Faction.guard), isTrue);
    });

    test('every region has guard, two gang and a dreadnought territory', () {
      for (final r in kRegions) {
        final map = WorldMap.generate(r);
        expect(map.territories.map((t) => t.faction).toSet(), {
          Faction.guard,
          Faction.crimson,
          Faction.blackTide,
          Faction.titan,
        });
        for (final t in map.territories) {
          expect(map.inBounds(t.x, t.y), isTrue, reason: '${r.id} $t');
        }
        expect(
          map.territoryOf(Faction.guard)!.contains(map.portX, map.portY),
          isTrue,
        );
      }
    });

    testWidgets('the sea is populated with groups, loners and allies', (
      tester,
    ) async {
      await setUpServices();
      final game = await start(tester);
      final factions = game.npcs.map((e) => e.faction).toSet();
      expect(
        factions,
        containsAll([
          Faction.guard,
          Faction.crimson,
          Faction.blackTide,
          Faction.rogue,
          Faction.titan,
        ]),
      );
      expect(game.npcs.length, greaterThanOrEqualTo(7));
      // Gang ships keep to their own waters, some in a pack, some alone.
      final crimson = game.npcs.where((e) => e.faction == Faction.crimson);
      for (final e in crimson) {
        expect(e.leash?.faction, Faction.crimson);
      }
      final titan = game.npcs.firstWhere((e) => e.faction == Faction.titan);
      expect(titan.def.health, greaterThan(kHeavy.health * 3));
    });

    testWidgets('a new captain meets small packs, lone ships and weak foes '
        'near home, with the big ships far out', (tester) async {
      await setUpServices();
      final game = await start(tester);
      final gangs = game.spawner.squads.where(
        (q) => q.faction == Faction.crimson || q.faction == Faction.blackTide,
      );
      expect(gangs.every((q) => q.size <= 2), isTrue);
      expect(gangs.where((q) => q.size == 1), isNotEmpty);
      // Gentle at first, toughening further from the harbour.
      final sp = game.spawner;
      expect(sp.experience, lessThan(0.7));
      final m = game.map;
      expect(
        sp.distanceFactor(m.portX + 300, m.portY),
        lessThan(sp.distanceFactor(m.portX + m.size * 0.45, m.portY)),
      );
      final titan = game.npcs.firstWhere((e) => e.faction == Faction.titan);
      expect(
        m.distanceToPort(titan.motion.x, titan.motion.y),
        greaterThan(m.size * 0.3),
      );
      // Near the harbour only the region's weakest ships sail.
      for (final e in game.npcs) {
        if (e.faction != Faction.rogue) continue;
        if (m.distanceToPort(e.motion.x, e.motion.y) < m.size * 0.18) {
          expect(e.def.type, EnemyType.scout);
        }
      }
    });
  });

  group('Mission guide', () {
    testWidgets('points the way to the current goal', (tester) async {
      await setUpServices();
      final game = await start(tester);
      await tester.pump(const Duration(milliseconds: 50));
      // Nothing is shown until the mission card is tapped.
      expect(game.guide.visibility, 0);
      expect(game.hud.guideToast.value, isNull);
      // First voyage: tap, and it points somewhere to sail with a toast.
      game.guide.show();
      expect(game.guide.kind, GuideKind.sail);
      expect(game.guide.target, isNotNull);
      expect(game.guide.visibility, 1);
      expect(game.hud.guideToast.value, isNotNull);
      expect(game.hud.missionGuide.value, GuideKind.sail);
      // It hides after a few seconds.
      game.guide.update(MissionGuide.showSeconds + 1);
      expect(game.guide.visibility, 0);
      expect(game.hud.guideToast.value, isNull);
      // Next mission hunts ships: tapping picks out an enemy and keeps it.
      game.services.profile.data.completedMissions.add('m1');
      await tester.pump(const Duration(milliseconds: 50));
      game.guide.show();
      expect(game.guide.kind, GuideKind.enemy);
      expect(game.guide.ship, isNotNull);
      expect(game.guide.ship!.alive, isTrue);
      final ship = game.guide.ship;
      for (var i = 0; i < 20; i++) {
        game.guide.update(0.4);
      }
      expect(game.guide.ship, same(ship));
    });
  });

  group('Ships fight each other', () {
    testWidgets('a ball hits anywhere along the hull, not only the centre', (
      tester,
    ) async {
      await setUpServices();
      final game = await start(tester);
      final e = place(game, Faction.crimson, 1500, 1500);
      final half = e.style.length * 0.5 * e.visualScale;
      final along = math.cos(e.motion.heading),
          side = math.sin(e.motion.heading);
      // Near the bow and near the stern: well outside the old circle.
      expect(half * 0.85 > e.radius, isTrue);
      expect(
        e.hullContains(
          e.motion.x + along * half * 0.85,
          e.motion.y + side * half * 0.85,
        ),
        isTrue,
      );
      expect(
        e.hullContains(
          e.motion.x - along * half * 0.85,
          e.motion.y - side * half * 0.85,
        ),
        isTrue,
      );
      // Beside the ship, past the beam, it is a miss.
      expect(
        e.hullContains(e.motion.x - side * 80, e.motion.y + along * 80),
        isFalse,
      );
    });

    testWidgets(
      'a starting cannon reaches 450 and hits the far end of a hull',
      (tester) async {
        await setUpServices();
        final game = await start(tester);
        calmSea(game);
        final p = game.player.motion;
        expect(game.player.stats.range, greaterThanOrEqualTo(450));
        final e = place(game, Faction.crimson, p.x + 450, p.y);
        e.motion.heading = math.pi / 2; // hull lies across the line of fire
        final hp = e.health.current;
        final half = e.style.length * 0.5 * e.visualScale;
        // Aimed 80% of the way to the bow: far outside the old circle.
        expect(half * 0.8 > e.radius, isTrue);
        game.projectiles.spawn(
          x: p.x,
          y: p.y + half * 0.8,
          angle: 0,
          speed: game.player.stats.projectileSpeed,
          damage: 10,
          range: game.player.stats.range,
          team: ProjectilePool.teamPlayer,
          owner: game.player.uid,
        );
        for (var i = 0; i < 90; i++) {
          await tester.pump(const Duration(milliseconds: 33));
        }
        expect(e.health.current, lessThan(hp));
      },
    );

    testWidgets('rival gangs target each other', (tester) async {
      await setUpServices();
      final game = await start(tester);
      calmSea(game);
      final p = game.player.motion;
      // Far from the player so only each other are in range.
      final a = place(game, Faction.crimson, p.x + 1200, p.y, active: true);
      final b = place(game, Faction.blackTide, p.x + 1450, p.y, active: true);
      final hpA = a.health.current, hpB = b.health.current;
      for (var i = 0; i < 150; i++) {
        await tester.pump(const Duration(milliseconds: 33));
      }
      expect(a.target, same(b));
      expect(b.target, same(a));
      expect(
        a.health.current < hpA || b.health.current < hpB,
        isTrue,
        reason: 'they exchanged fire',
      );
    });

    testWidgets('a ball hits the first ship in its path, even an ally', (
      tester,
    ) async {
      await setUpServices();
      final game = await start(tester);
      calmSea(game);
      final p = game.player.motion;
      final pirate = place(game, Faction.crimson, p.x + 400, p.y);
      final mate = place(game, Faction.crimson, p.x + 200, p.y);
      final playerHp = game.player.health.current;
      // The pirate fires at the player; its own mate is in the way.
      shoot(game, pirate.uid, p.x + 340, p.y, math.pi);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 33));
      }
      expect(mate.health.current, lessThan(mate.health.max));
      expect(game.player.health.current, playerHp);
      expect(pirate.health.current, pirate.health.max);
    });

    testWidgets('the player\'s shots hit allies too; allies hit 3 times turn', (
      tester,
    ) async {
      await setUpServices();
      final game = await start(tester);
      calmSea(game);
      final p = game.player.motion;
      final guard = place(
        game,
        Faction.guard,
        p.x + 200,
        p.y,
        def: kGuardFrigate,
      );
      expect(game.hostile(guard, game.player), isFalse);
      for (var k = 0; k < 3; k++) {
        shoot(game, game.player.uid, p.x + 120, p.y, 0, damage: 5);
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 33));
        }
      }
      expect(guard.health.current, lessThan(guard.health.max));
      expect(game.hostile(guard, game.player), isTrue);
    });

    testWidgets('a ship sunk by others leaves treasure but pays nothing', (
      tester,
    ) async {
      final s = await setUpServices();
      final game = await start(tester);
      calmSea(game);
      final p = game.player.motion;
      final a = place(game, Faction.crimson, p.x + 900, p.y);
      final b = place(game, Faction.blackTide, p.x + 1000, p.y);
      final coins = s.profile.data.coins;
      b.hit(1e6, attacker: a.uid);
      expect(s.profile.data.coins, coins);
      expect(s.profile.data.totalKills, 0);
      final wreck = game.pickups.singleWhere((x) => x.kind == PickupKind.wreck);
      expect(wreck.coins, greaterThan(0));
      // Saved with the region so it can be collected on a later voyage.
      game.persist();
      expect(s.profile.data.wreckLoot['beginners_bay'], hasLength(1));
      // Sail over it to collect.
      game.player.motion
        ..x = wreck.position.x
        ..y = wreck.position.y;
      await tester.pump(const Duration(milliseconds: 33));
      await tester.pump(const Duration(milliseconds: 33));
      expect(s.profile.data.coins, coins + wreck.coins);
      expect(s.profile.data.wreckLoot['beginners_bay'], isEmpty);
    });

    testWidgets('saved wreck treasure is back on the next voyage', (
      tester,
    ) async {
      final s = await setUpServices();
      s.profile.data.wreckLoot['beginners_bay'] = [
        [900, 900, 77],
      ];
      final game = await start(tester);
      final w = game.pickups.where((x) => x.kind == PickupKind.wreck).single;
      expect(w.coins, 77);
      expect(w.position.x, 900);
    });
  });

  group('Special cannons', () {
    testWidgets('fire burns for a few seconds through armour', (tester) async {
      await setUpServices();
      final game = await start(tester);
      calmSea(game);
      final p = game.player.motion;
      final e = place(game, Faction.rogue, p.x + 600, p.y, def: kHeavy);
      final fire = weaponById('fire');
      e.hit(fire.damage, attacker: game.player.uid);
      e.applyEffect(fire.effect, game.player.uid);
      final afterImpact = e.health.current;
      expect(e.burning, isTrue);
      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(milliseconds: 33));
      }
      expect(e.burning, isFalse);
      final burnt = afterImpact - e.health.current;
      // 6 dps for 3 s, armour ignored.
      expect(burnt, closeTo(fire.effect.burnDps * fire.effect.burnSeconds, 2));
    });

    testWidgets('chain shot slows a ship for a while', (tester) async {
      await setUpServices();
      final game = await start(tester);
      final chain = weaponById('chain');
      game.player.applyEffect(chain.effect, 999);
      expect(game.player.sailFactor, closeTo(1 - chain.effect.slow, 1e-6));
      for (var i = 0; i < 100; i++) {
        await tester.pump(const Duration(milliseconds: 33));
      }
      expect(game.player.sailFactor, 1);
    });

    test('new cannons are in the workshop', () {
      for (final id in ['fire', 'chain', 'grape', 'dragon']) {
        final w = weaponById(id);
        expect(w.id, id);
      }
      expect(weaponById('fire').effect.burns, isTrue);
      expect(weaponById('dragon').effect.burns, isTrue);
      expect(weaponById('dragon').splashRadius, greaterThan(0));
      expect(weaponById('chain').effect.slows, isTrue);
      expect(weaponById('grape').shots, 5);
    });
  });
}
