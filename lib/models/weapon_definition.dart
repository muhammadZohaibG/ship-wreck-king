/// Extra effect a cannonball carries besides its impact damage.
class ShotEffect {
  const ShotEffect({
    this.burnDps = 0,
    this.burnSeconds = 0,
    this.slow = 0,
    this.slowSeconds = 0,
  });

  /// Fire: damage per second while the target burns (ignores armour).
  final double burnDps;
  final double burnSeconds;

  /// Chain shot: fraction of top speed lost while the sails are torn.
  final double slow;
  final double slowSeconds;

  static const ShotEffect none = ShotEffect();

  bool get burns => burnDps > 0 && burnSeconds > 0;
  bool get slows => slow > 0 && slowSeconds > 0;
  bool get isNone => !burns && !slows;
}

/// Immutable base configuration of a cannon type.
class WeaponDefinition {
  const WeaponDefinition({
    required this.id,
    required this.name,
    required this.description,
    required this.tier,
    required this.damage,
    required this.reloadSeconds,
    required this.projectileSpeed,
    required this.range,
    required this.unlockCost,
    required this.requiredLevel,
    this.shots = 1,
    this.spreadRadians = 0,
    this.splashRadius = 0,
    this.heavySound = false,
    this.effect = ShotEffect.none,
  });

  final String id;
  final String name;
  final String description;
  final int tier;
  final double damage;
  final double reloadSeconds;
  final double projectileSpeed;
  final double range;
  final int unlockCost;
  final int requiredLevel;

  /// Cannonballs per volley.
  final int shots;

  /// Angle between neighbouring balls of a spread volley. Zero means the
  /// balls fly in parallel lanes.
  final double spreadRadians;

  /// Area damage radius; zero for a plain solid shot.
  final double splashRadius;
  final bool heavySound;

  /// Fire or chain-shot effect applied to the ship that is hit.
  final ShotEffect effect;
}
