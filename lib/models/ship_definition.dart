import 'dart:math' as math;
import 'dart:ui';

/// Visual description of a ship. Used by both the Flame renderer and the
/// Flutter dockyard previews so every ship looks the same everywhere.
class ShipStyle {
  const ShipStyle({
    required this.length,
    required this.beam,
    required this.hull,
    required this.hullDark,
    required this.deck,
    required this.sail,
    required this.sailTrim,
    required this.flag,
    this.masts = 1,
    this.cannonsPerSide = 1,
    this.ironPlating = false,
    this.goldTrim = false,
    this.skullSails = false,
    this.goldArmor = false,
    this.glow = false,
  });

  /// Bow-to-stern length in world units.
  final double length;

  /// Widest point of the hull in world units.
  final double beam;
  final Color hull;
  final Color hullDark;
  final Color deck;
  final Color sail;
  final Color sailTrim;
  final Color flag;
  final int masts;
  final int cannonsPerSide;
  final bool ironPlating;
  final bool goldTrim;

  /// Skull-and-crossbones painted on the main sail.
  final bool skullSails;

  /// Gold armour plates bolted along the hull.
  final bool goldArmor;

  /// Legendary aura: a soft golden glow and glints on the gold work.
  final bool glow;

  /// Radius used for physical collisions.
  double get collisionRadius => (length * 0.5 + beam * 0.5) * 0.5;

  /// The same ship painted in another flag's colours.
  ShipStyle recolor({Color? sail, Color? sailTrim, Color? flag}) => ShipStyle(
    length: length,
    beam: beam,
    hull: hull,
    hullDark: hullDark,
    deck: deck,
    sail: sail ?? this.sail,
    sailTrim: sailTrim ?? this.sailTrim,
    flag: flag ?? this.flag,
    masts: masts,
    cannonsPerSide: cannonsPerSide,
    ironPlating: ironPlating,
    goldTrim: goldTrim,
    skullSails: skullSails,
    goldArmor: goldArmor,
    glow: glow,
  );
}

/// Cannon mount positions around the hull. Each fires straight out from
/// its side of the ship; shots do not home in on targets.
enum Mount {
  front(0),
  right(math.pi / 2),
  back(math.pi),
  left(-math.pi / 2);

  const Mount(this.angle);

  /// Firing direction relative to the ship's heading (y axis points down).
  final double angle;

  String get label => switch (this) {
    Mount.front => 'Front',
    Mount.back => 'Rear',
    Mount.left => 'Left',
    Mount.right => 'Right',
  };

  bool get isSide => this == Mount.left || this == Mount.right;
}

/// Immutable base configuration of a player ship.
class ShipDefinition {
  const ShipDefinition({
    required this.id,
    required this.name,
    required this.description,
    required this.tier,
    required this.baseHealth,
    required this.baseSpeed,
    required this.baseAcceleration,
    required this.baseTurnRate,
    required this.baseArmor,
    required this.damageMultiplier,
    required this.extraCannons,
    required this.unlockCost,
    required this.requiredLevel,
    required this.style,
    required this.slots,
    this.requiredMissionId,
  });

  final String id;
  final String name;
  final String description;

  /// 0-based tier, used to scale upgrade costs.
  final int tier;
  final double baseHealth;
  final double baseSpeed;
  final double baseAcceleration;

  /// Radians per second.
  final double baseTurnRate;
  final double baseArmor;
  final double damageMultiplier;
  final int extraCannons;
  final int unlockCost;
  final int requiredLevel;
  final String? requiredMissionId;
  final ShipStyle style;

  /// Cannon slots per firing direction. Bigger hulls have more directions
  /// and can carry two cannons side by side in a direction.
  final Map<Mount, int> slots;

  /// Directions this hull can fire in, in a fixed order.
  List<Mount> get mounts => [
    for (final m in Mount.values)
      if ((slots[m] ?? 0) > 0) m,
  ];

  int slotsAt(Mount m) => slots[m] ?? 0;

  int get totalCannons => slots.values.fold(0, (a, b) => a + b);
}
