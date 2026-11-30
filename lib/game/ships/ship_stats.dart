import 'dart:math' as math;

import '../../models/ship_definition.dart';
import '../../models/weapon_definition.dart';

/// Effective combat statistics of the player's ship after applying ship
/// upgrades and the equipped weapon (with its own upgrades).
class ShipStats {
  const ShipStats({
    required this.maxHealth,
    required this.armor,
    required this.maxSpeed,
    required this.acceleration,
    required this.turnRate,
    required this.damage,
    required this.reloadSeconds,
    required this.range,
    required this.projectileSpeed,
    required this.shots,
    required this.spreadRadians,
    required this.splashRadius,
  });

  final double maxHealth;
  final double armor;
  final double maxSpeed;
  final double acceleration;
  final double turnRate;

  /// Damage per cannonball.
  final double damage;
  final double reloadSeconds;
  final double range;
  final double projectileSpeed;
  final int shots;
  final double spreadRadians;
  final double splashRadius;

  /// Fraction of incoming damage absorbed by armour (0..1).
  double get damageReduction => DamageMath.reductionFor(armor);

  /// Damage per second of sustained fire.
  double get dps => damage * shots / reloadSeconds;

  /// Single summary number shown in the dockyard.
  int get power =>
      (maxHealth * 0.35 +
              armor * 2.2 +
              maxSpeed * 0.25 +
              turnRate * 12 +
              dps * 3.0 +
              range * 0.08)
          .round();

  /// A cannon's own numbers with its upgrades applied. The workshop, the
  /// dockyard's cannon picker and the battle all use these, so they always
  /// agree.
  static double upgradedDamage(WeaponDefinition w, Map<String, int> ups) =>
      w.damage * (1 + 0.10 * math.max(0, ups['damage'] ?? 0));

  static double upgradedReload(WeaponDefinition w, Map<String, int> ups) =>
      math.max(
        0.15,
        w.reloadSeconds * (1 - 0.07 * math.max(0, ups['reload'] ?? 0)),
      );

  static double upgradedRange(WeaponDefinition w, Map<String, int> ups) =>
      w.range * (1 + 0.06 * math.max(0, ups['range'] ?? 0));

  static ShipStats compute({
    required ShipDefinition ship,
    required Map<String, int> shipUpgrades,
    required WeaponDefinition weapon,
    required Map<String, int> weaponUpgrades,
  }) {
    int lvl(Map<String, int> m, String k) => math.max(0, m[k] ?? 0);
    final hull = lvl(shipUpgrades, 'hull');
    final armor = lvl(shipUpgrades, 'armor');
    final sails = lvl(shipUpgrades, 'sails');
    final rudder = lvl(shipUpgrades, 'rudder');
    final gunnery = lvl(shipUpgrades, 'gunnery');
    final gundeck = lvl(shipUpgrades, 'gundeck');

    return ShipStats(
      maxHealth: ship.baseHealth * (1 + 0.15 * hull),
      armor: ship.baseArmor + 5.0 * armor,
      maxSpeed: ship.baseSpeed * (1 + 0.07 * sails),
      acceleration: ship.baseAcceleration * (1 + 0.10 * sails),
      turnRate: ship.baseTurnRate * (1 + 0.08 * rudder),
      damage:
          upgradedDamage(weapon, weaponUpgrades) *
          ship.damageMultiplier *
          (1 + 0.08 * gunnery),
      reloadSeconds: upgradedReload(weapon, weaponUpgrades),
      range: upgradedRange(weapon, weaponUpgrades),
      projectileSpeed: weapon.projectileSpeed * (1 + 0.05 * gunnery),
      shots: weapon.shots + ship.extraCannons + gundeck,
      spreadRadians: weapon.spreadRadians,
      splashRadius: weapon.splashRadius,
    );
  }
}

class DamageMath {
  /// Armour constant: 60 armour halves incoming damage.
  static const double armorConstant = 60;

  static double reductionFor(double armor) {
    final a = math.max(0.0, armor);
    return a / (a + armorConstant);
  }

  /// Damage actually dealt after armour, never below 1 for a positive hit.
  static double mitigate(double raw, double armor) {
    if (raw <= 0 || raw.isNaN) return 0;
    return math.max(1.0, raw * (1 - reductionFor(armor)));
  }
}
