import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/widgets/mount_loadout.dart';

import 'test_helpers.dart';

import 'package:ship_wreck_king/data/ships_data.dart';
import 'package:ship_wreck_king/data/weapons_data.dart';
import 'package:ship_wreck_king/game/ships/ship_stats.dart';

void main() {
  final rapid = kWeapons.firstWhere((w) => w.id == 'rapid');
  final basic = kWeapons.firstWhere((w) => w.id == 'basic');

  test('a cannon shows the same upgraded numbers everywhere', () {
    // The case reported: Basic Cannon with damage 1, reload 2, range 3.
    const ups = {'damage': 1, 'reload': 2, 'range': 3};
    expect(
      ShipStats.upgradedDamage(basic, ups),
      closeTo(basic.damage * 1.1, 1e-9),
    );
    expect(
      ShipStats.upgradedReload(basic, ups),
      closeTo(basic.reloadSeconds * 0.86, 1e-9),
    );
    expect(
      ShipStats.upgradedRange(basic, ups),
      closeTo(basic.range * 1.18, 1e-9),
    );
  });

  test('upgrades make the picker numbers better than the base', () {
    const ups = {'damage': 3, 'reload': 3, 'range': 3};
    expect(ShipStats.upgradedDamage(rapid, ups), greaterThan(rapid.damage));
    expect(ShipStats.upgradedReload(rapid, ups), lessThan(rapid.reloadSeconds));
    expect(ShipStats.upgradedRange(rapid, ups), greaterThan(rapid.range));
    // No upgrades: unchanged.
    expect(ShipStats.upgradedDamage(rapid, const {}), rapid.damage);
  });

  test('the battle uses the same upgraded numbers', () {
    const ups = {'damage': 2, 'reload': 1, 'range': 2};
    final ship = kShips.first;
    final s = ShipStats.compute(
      ship: ship,
      shipUpgrades: const {},
      weapon: rapid,
      weaponUpgrades: ups,
    );
    expect(
      s.damage,
      closeTo(
        ShipStats.upgradedDamage(rapid, ups) * ship.damageMultiplier,
        1e-9,
      ),
    );
    expect(s.reloadSeconds, ShipStats.upgradedReload(rapid, ups));
    expect(s.range, ShipStats.upgradedRange(rapid, ups));
  });

  testWidgets('the dockyard picker shows the upgraded numbers', (tester) async {
    final svc = await setUpServices();
    final prog = svc.profile.progression;
    svc.profile.data.unlockedWeapons.add('rapid');
    svc.profile.data.weaponUpgrades['rapid'] = {
      'damage': 3,
      'reload': 2,
      'range': 4,
    };
    final ship = prog.activeShip;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () => pickWeaponForMount(c, ship, ship.mounts.first),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    // Rapid-fire with damage 3, reload 2, range 4 (the workshop's numbers).
    final dmg = ShipStats.upgradedDamage(rapid, {
      'damage': 3,
    }).toStringAsFixed(1);
    final reload = ShipStats.upgradedReload(rapid, {
      'reload': 2,
    }).toStringAsFixed(2);
    final range = ShipStats.upgradedRange(rapid, {'range': 4}).round();
    expect(find.text('$dmg dmg • ${reload}s • $range range'), findsOneWidget);
    // The plain base numbers are not what is shown for it.
    expect(
      find.text(
        '${rapid.damage.toStringAsFixed(1)} dmg • '
        '${rapid.reloadSeconds.toStringAsFixed(2)}s • ${rapid.range.round()} range',
      ),
      findsNothing,
    );
    // A cannon with no upgrades still shows its own base numbers.
    expect(
      find.text(
        '${basic.damage.toStringAsFixed(1)} dmg • '
        '${basic.reloadSeconds.toStringAsFixed(2)}s • ${basic.range.round()} range',
      ),
      findsOneWidget,
    );
  });
}
