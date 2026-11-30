import 'dart:ui';

import 'enemy_definition.dart';

class RegionDefinition {
  const RegionDefinition({
    required this.id,
    required this.index,
    required this.name,
    required this.description,
    required this.deepWater,
    required this.shallowWater,
    required this.sand,
    required this.foliage,
    required this.worldSize,
    required this.islandCount,
    required this.seed,
    required this.enemyWeights,
    required this.maxEnemies,
    required this.difficulty,
    required this.treasureReward,
    this.requiredMissionId,
    this.stormy = false,
  });

  final String id;
  final int index;
  final String name;
  final String description;
  final Color deepWater;
  final Color shallowWater;
  final Color sand;
  final Color foliage;

  /// Square world edge length in world units.
  final double worldSize;
  final int islandCount;
  final int seed;
  final Map<EnemyType, double> enemyWeights;
  final int maxEnemies;

  /// Multiplier for enemy health and damage.
  final double difficulty;
  final int treasureReward;
  final String? requiredMissionId;
  final bool stormy;
}
