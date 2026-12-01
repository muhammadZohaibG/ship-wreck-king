import 'dart:ui';

import 'enemy_definition.dart';

/// Who a ship sails for. Decides who it attacks and who it leaves alone.
enum Faction {
  /// The player.
  player,

  /// Harbour Guard: the player's allies, they hunt pirates near home.
  guard,

  /// Crimson Fleet: a pirate gang of fast raiders with fire cannons.
  crimson,

  /// Black Tide: a pirate gang of heavy ships with chain shot.
  blackTide,

  /// Lone rogues: ungrouped pirates who attack anyone.
  rogue,

  /// Dreadnoughts: ships too strong to fight alone; attack anyone close.
  titan,

  /// Mission bosses.
  boss,

  /// Sea monsters: they guard a lair and attack every ship that enters it.
  monster,
}

/// How ships of a faction sail.
enum FactionKind { ally, gang, loner, titan, boss, monster }

class FactionDefinition {
  const FactionDefinition({
    required this.faction,
    required this.name,
    required this.kind,
    required this.color,
    this.memberTypes = const {},
    this.groupMin = 1,
    this.groupMax = 1,
  });

  final Faction faction;
  final String name;
  final FactionKind kind;

  /// Sail stripe, radar dot and territory border colour.
  final Color color;

  /// Ship types this faction sails, weighted. Empty means the region's mix.
  final Map<EnemyType, double> memberTypes;
  final int groupMin;
  final int groupMax;

  bool get grouped => kind == FactionKind.ally || kind == FactionKind.gang;
}
