// Checks the latest changes on a device: cannon numbers in the dockyard
// picker, the gates before the first boss, whirlpools that come and go,
// storms in fixed areas, and the ally and cargo missions. `CHECK:` lines
// report each result; `SCENE:` lines hold a screen for a screenshot.
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ship_wreck_king/data/missions_data.dart';
import 'package:ship_wreck_king/game/ship_wreck_game.dart';
import 'package:ship_wreck_king/game/ships/ship_stats.dart';
import 'package:ship_wreck_king/data/weapons_data.dart';
import 'package:ship_wreck_king/screens/gameplay_screen.dart';
import 'package:ship_wreck_king/screens/missions_screen.dart';
import 'package:ship_wreck_king/services/services.dart';
import 'package:ship_wreck_king/widgets/mount_loadout.dart';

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

  testWidgets('latest changes work on a device', (t) async {
    final s = await setUpServices();
    final missions = s.profile.missions;
    final ids = kMissions.map((m) => m.id).toList();

    // The first boss and the gates in front of him.
    final boss = ids.indexOf('m10');
    check('53 missions', kMissions.length == 53);
    check('first boss is mission ${boss + 1} (was 14)', boss + 1 == 18);
    check(
      'six gates before the boss',
      ids.sublist(boss - 6, boss).join(',') == 'm44,m53,m45,m46,m20,m21',
    );
    doneBefore(s, 'm44');
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(const MaterialApp(home: MissionsScreen()));
    await frames(t, 10);
    await scene(t, 'gates');

    // Rapid-fire with upgrades: the dockyard picker agrees with the workshop.
    final rapid = kWeapons.firstWhere((w) => w.id == 'rapid');
    s.profile.data.unlockedWeapons.add('rapid');
    s.profile.data.weaponUpgrades['rapid'] = {
      'damage': 3,
      'reload': 2,
      'range': 4,
    };
    final ship = s.profile.progression.activeShip;
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => pickWeaponForMount(c, ship, ship.mounts.first),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    final want =
        '${ShipStats.upgradedDamage(rapid, {'damage': 3}).toStringAsFixed(1)} dmg • '
        '${ShipStats.upgradedReload(rapid, {'reload': 2}).toStringAsFixed(2)}s • '
        '${ShipStats.upgradedRange(rapid, {'range': 4}).round()} range';
    check(
      'picker shows upgraded Rapid-fire: $want',
      find.text(want).evaluate().isNotEmpty,
    );
    await scene(t, 'picker');
    await t.pumpWidget(const SizedBox());

    // Whirlpool: gone and back in the same place; storms in fixed areas.
    doneBefore(s, 'm2');
    var g = await launch(t, 'stormy_waters');
    final w = g.whirlpools.first;
    final x = w.x, y = w.y;
    var gone = false, back = false;
    for (var k = 0; k < 900; k++) {
      w.update(1);
      if (w.scale < 0.01) gone = true;
      if (gone && w.scale > 0.99) back = true;
    }
    check('whirlpool dies away', gone);
    check('and returns in the same place', back && w.x == x && w.y == y);
    final wx = g.weather;
    check('stormy areas exist', wx.areas.isNotEmpty, '${wx.areas.length}');
    final seen = <Object>{};
    var quiet = false;
    for (var k = 0; k < 1500; k++) {
      wx.update(1);
      seen.addAll(wx.storms);
      if (wx.storms.isEmpty) quiet = true;
    }
    check('storms keep coming and going', seen.length > 2, '${seen.length}');
    check('with quiet spells in between', quiet);
    check('never more storms than allowed', wx.storms.length <= wx.maxStorms);

    // Ally mission.
    doneBefore(s, 'm47');
    g = await launch(t, 'forbidden_islands');
    await frames(t, 160);
    final e = g.sites.envoy;
    check('the ally is set out far away', e != null);
    if (e != null) {
      g.player.motion
        ..x = e.motion.x + 60
        ..y = e.motion.y;
      await frames(t, 8);
    }
    check(
      'reaching the ally completes Answer the Call',
      missions.isCompleted('m47'),
    );

    // Cargo mission.
    doneBefore(s, 'm48');
    g = await launch(t, 'coral_reefs');
    await frames(t, 160);
    final crate = g.sites.cargoTarget, drop = g.sites.dropPoint;
    check('crate and drop ring are set out', crate != null && drop != null);
    if (crate != null && drop != null) {
      g.player.motion
        ..x = crate.dx
        ..y = crate.dy;
      await frames(t, 8);
      check('cargo is loaded', g.sites.carrying);
      for (var i = 0; i < 480; i++) {
        g.player.health.revive(g.player.health.max);
        await t.pump(const Duration(milliseconds: 33));
      }
      check(
        'pirates ambush the cargo ship',
        g.sites.ambushesSent > 0,
        '${g.sites.ambushesSent}',
      );
      g.player.motion
        ..x = drop.dx
        ..y = drop.dy;
      await frames(t, 8);
    }
    check('delivering completes Supply Run', missions.isCompleted('m48'));
    debugPrint('CHECK: DONE');
    await frames(t, 20);
  }, timeout: const Timeout(Duration(minutes: 25)));
}
