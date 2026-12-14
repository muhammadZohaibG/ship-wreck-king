import 'ship_definition.dart';
import 'weapon_definition.dart';

enum EnemyType {
  scout,
  raider,
  heavy,
  elite,
  boss,

  /// Harbour Guard frigate (the player's ally).
  guard,

  /// Dreadnought: too strong to fight alone.
  titan,

  /// A sea serpent rising from the deep.
  monster,

  /// A shark: fast, circles a ship and bites.
  shark,

  /// A fire-breathing dragon that lives by the volcano.
  dragon,

  /// A coastal castle that fires cannons at passing ships.
  fortress,

  /// An enemy captain: when beaten he strikes his colours and can be taken
  /// prisoner.
  captain,
}

/// How an enemy positions itself to fire.
enum GunLayout {
  /// Bow guns: must face the target.
  forward,

  /// Broadside guns: must present its side to the target.
  broadside,

  /// Rotating deck guns: wide firing arc.
  swivel,
}

class EnemyDefinition {
  const EnemyDefinition({
    required this.id,
    required this.type,
    required this.name,
    required this.health,
    required this.speed,
    required this.acceleration,
    required this.turnRate,
    required this.armor,
    required this.damage,
    required this.reloadSeconds,
    required this.projectileSpeed,
    required this.range,
    required this.detectionRadius,
    required this.coinReward,
    required this.xpReward,
    required this.gunLayout,
    required this.style,
    this.shots = 1,
    this.canRetreat = false,
    this.effect = ShotEffect.none,
  });

  final String id;
  final EnemyType type;
  final String name;
  final double health;
  final double speed;
  final double acceleration;
  final double turnRate;
  final double armor;
  final double damage;
  final double reloadSeconds;
  final double projectileSpeed;
  final double range;
  final double detectionRadius;
  final int coinReward;
  final int xpReward;
  final GunLayout gunLayout;
  final int shots;
  final bool canRetreat;
  final ShipStyle style;

  /// Special ammunition (fire, chain shot) this ship always fires.
  final ShotEffect effect;

  bool get isBoss => type == EnemyType.boss;
}
