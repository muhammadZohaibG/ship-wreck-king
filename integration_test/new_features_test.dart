// Plays each new kind of mission on a device and checks that it completes:
// whales, wrecks, rare chest, sea monster, race, volcano; also the whirlpool
// and the outpost dockyards. Results are logged as `CHECK:` lines and the
// Missions and mission-complete screens are held for a screenshot (`SCENE:`).

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ship_wreck_king/data/missions_data.dart';
import 'package:ship_wreck_king/game/game_hud_state.dart';
import 'package:ship_wreck_king/game/ship_wreck_game.dart';
import 'package:ship_wreck_king/game/ships/sea_monster.dart';
import 'package:ship_wreck_king/game/world/treasure_component.dart';
import 'package:ship_wreck_king/screens/gameplay_screen.dart';
import 'package:ship_wreck_king/screens/missions_screen.dart';
import 'package:ship_wreck_king/services/services.dart';

import '../test/test_helpers.dart';

void check(String name, bool ok, [String extra = '']) =>
    debugPrint('CHECK: ${ok ? 'PASS' : 'FAIL'} $name $extra');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<ShipWreckGame> launch(WidgetTester t, String region) async {
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(MaterialApp(home: GameplayScreen(regionId: region)));
    final g = t
        .widget<GameWidget<ShipWreckGame>>(
          find.byType(GameWidget<ShipWreckGame>),
        )
        .game!;
    for (var i = 0; i < 1200 && !g.isReady; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    return g;
  }

  Future<void> frames(WidgetTester t, int n) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
  }

  Future<void> scene(WidgetTester t, String name) async {
    debugPrint('SCENE: $name');
    await frames(t, 130);
  }

  void doneBefore(Services s, String id) {
    s.profile.data.completedMissions.addAll([
      for (final m in kMissions.takeWhile((m) => m.id != id)) m.id,
    ]);
    s.profile.progression.refreshRegionUnlocks();
  }

  testWidgets('every new mission type can be completed', (t) async {
    final s = await setUpServices();
    final missions = s.profile.missions;
    check('43 missions in the chain', kMissions.length == 43);

    // The Missions screen with a whale mission current.
    doneBefore(s, 'm33');
    check(
      'Whale Watch is the current mission',
      missions.currentMission?.id == 'm33',
    );
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(const MaterialApp(home: MissionsScreen()));
    await frames(t, 10);
    await scene(t, 'missions');

    // Whales: sail up to two of them.
    var g = await launch(t, 'beginners_bay');
    calmSea(g);
    check('whales swim in the sea', g.whales.length >= 8, '${g.whales.length}');
    for (final w in g.whales.take(2)) {
      while (!w.surfaced) {
        w.update(0.5);
      }
      g.player.motion
        ..x = w.x + 100
        ..y = w.y;
      await frames(t, 8);
    }
    check(
      'two whales spotted -> Whale Watch done',
      missions.isCompleted('m33'),
    );
    await frames(t, 70);
    check(
      'mission-complete screen shows',
      g.hud.phase.value == GamePhase.victory,
    );
    await scene(t, 'victory_whales');

    // Wrecks: sail over three floating wrecks.
    doneBefore(s, 'm34');
    g = await launch(t, 'pirate_coast');
    calmSea(g);
    for (var i = 0; i < 3; i++) {
      final p = g.player.motion;
      final wreck = PickupComponent(
        kind: PickupKind.wreck,
        uid: g.nextUid(),
        coins: 20,
        x: p.x,
        y: p.y,
      );
      g.pickups.add(wreck);
      g.sea.add(wreck);
      await frames(t, 6);
    }
    check('three wrecks looted -> Salvage done', missions.isCompleted('m34'));

    // Rare chest.
    doneBefore(s, 'm36');
    g = await launch(t, 'forbidden_islands');
    calmSea(g);
    final rare = g.pickups.where((p) => p.rare).toList();
    check('one rare chest is hidden', rare.length == 1);
    g.player.motion
      ..x = rare.first.position.x
      ..y = rare.first.position.y;
    await frames(t, 8);
    check(
      'rare chest found -> The Rare Find done',
      missions.isCompleted('m36'),
    );

    // Sea monster.
    doneBefore(s, 'm37');
    g = await launch(t, 'coral_reefs');
    final monsters = g.npcs.whereType<SeaMonster>().toList();
    check('a sea monster is in the water', monsters.isNotEmpty);
    if (monsters.isNotEmpty) {
      monsters.first.hit(1e9, attacker: g.player.uid);
      await frames(t, 100);
    }
    check('monster slain -> Sea Monster! done', missions.isCompleted('m37'));

    // Race.
    doneBefore(s, 'm38');
    g = await launch(t, 'smugglers_strait');
    calmSea(g);
    g.race.startNow();
    final goal = g.race.goal!;
    check('a race starts with a flag and a racer', g.race.running);
    g.player.motion
      ..x = goal.x
      ..y = goal.y;
    await frames(t, 8);
    check('first to the flag -> race won', g.race.wins == 1);
    check('Race the Harbour Racer done', missions.isCompleted('m38'));

    // Volcano.
    doneBefore(s, 'm35');
    g = await launch(t, 'volcano_isles');
    calmSea(g);
    final v = g.map.volcano!;
    g.player.motion
      ..x = v.x
      ..y = v.y + 620;
    await frames(t, 8);
    check(
      'volcano found -> Smoke on the Horizon done',
      missions.isCompleted('m35'),
    );

    // Whirlpool damage by distance from its eye.
    doneBefore(s, 'm2');
    g = await launch(t, 'beginners_bay');
    calmSea(g);
    final w = g.whirlpools.first;
    Future<double> lost(double fromEye) async {
      g.player.health.revive(g.player.health.max);
      final hp = g.player.health.current;
      for (var i = 0; i < 45; i++) {
        g.player.motion
          ..x = w.x + fromEye
          ..y = w.y
          ..speed = 0
          ..pushX = 0
          ..pushY = 0;
        await t.pump(const Duration(milliseconds: 33));
      }
      return hp - g.player.health.current;
    }

    final outside = await lost(w.radius * 1.25);
    final edge = await lost(w.radius * 0.85);
    final eye = await lost(w.radius * 0.1);
    check('whirlpool: none outside', outside == 0, '$outside');
    check('whirlpool: edge hurts', edge > 0, '$edge');
    check('whirlpool: eye hurts far more', eye > edge * 2, '$eye');

    // Outpost dockyards.
    final harbors = g.map.harbors;
    check('four harbours in the sea', harbors.length == 4);
    var all = true;
    for (final h in g.map.outposts) {
      g.player.motion
        ..x = h.x + 200
        ..y = h.y;
      await frames(t, 6);
      all &= g.hud.canDock.value;
    }
    check('can dock at every outpost', all);
    debugPrint('CHECK: DONE');
    await frames(t, 30);
  }, timeout: const Timeout(Duration(minutes: 20)));
}
