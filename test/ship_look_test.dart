import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/art/ship_look.dart';
import 'package:ship_wreck_king/data/ships_data.dart';
import 'package:ship_wreck_king/data/upgrades_data.dart';

void main() {
  Map<String, int> all(double f) => {
    for (final t in kShipTracks) t.id: (t.maxLevel * f).round(),
  };

  test('the hull class sets the starting look', () {
    expect(ShipLook.tier(shipById('skiff'), const {}), 1);
    expect(ShipLook.tier(shipById('corsair'), const {}), 2);
    expect(ShipLook.tier(shipById('ironclad'), const {}), 3);
    expect(ShipLook.tier(shipById('wreck_king'), const {}), 4);
  });

  test('upgrades bought raise the look, capped at legendary', () {
    final skiff = shipById('skiff');
    expect(ShipLook.tier(skiff, all(0.2)), 1);
    expect(ShipLook.tier(skiff, all(0.5)), 2);
    expect(ShipLook.tier(skiff, all(1)), 3);
    expect(ShipLook.tier(shipById('destroyer'), all(1)), 4);
  });

  test('each level dresses the ship without touching its stats', () {
    final skiff = shipById('skiff');
    final basic = ShipLook.style(skiff, const {});
    expect(basic.masts, 1);
    expect(basic.skullSails, isFalse);
    final elite = ShipLook.style(skiff, all(1));
    expect(elite.masts, 3);
    expect(elite.goldTrim, isTrue);
    expect(elite.skullSails, isTrue);
    expect(elite.cannonsPerSide, greaterThan(basic.cannonsPerSide));
    final legend = ShipLook.style(shipById('wreck_king'), const {});
    expect(legend.goldArmor, isTrue);
    expect(legend.glow, isTrue);
    // The definition itself is untouched.
    expect(skiff.style.masts, 1);
  });
}
