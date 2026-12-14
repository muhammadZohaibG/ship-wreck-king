import '../../models/enemy_definition.dart';
import '../../models/mission_definition.dart';

enum GameEventType {
  enemyDestroyed,
  treasureCollected,
  upgradePurchased,
  distanceSailed,
  landmarkFound,
  wreckLooted,
  raceWon,
  allyMet,
  cargoDelivered,
  captainTaken,
  captainRescued,
}

/// Something that happened in play which missions may care about.
class GameEvent {
  const GameEvent._(
    this.type, {
    this.enemyType,
    this.bossId,
    this.nearHarbor = false,
    this.amount = 1,
    this.landmark,
  });

  factory GameEvent.enemyDestroyed(
    EnemyType type, {
    String? bossId,
    bool nearHarbor = false,
  }) => GameEvent._(
    GameEventType.enemyDestroyed,
    enemyType: type,
    bossId: bossId,
    nearHarbor: nearHarbor,
  );

  factory GameEvent.treasureCollected() =>
      const GameEvent._(GameEventType.treasureCollected);

  factory GameEvent.upgradePurchased() =>
      const GameEvent._(GameEventType.upgradePurchased);

  factory GameEvent.distanceSailed(double units) =>
      GameEvent._(GameEventType.distanceSailed, amount: units);

  factory GameEvent.landmarkFound(LandmarkKind kind) =>
      GameEvent._(GameEventType.landmarkFound, landmark: kind);

  factory GameEvent.wreckLooted() =>
      const GameEvent._(GameEventType.wreckLooted);

  factory GameEvent.raceWon() => const GameEvent._(GameEventType.raceWon);

  factory GameEvent.allyMet() => const GameEvent._(GameEventType.allyMet);

  factory GameEvent.cargoDelivered() =>
      const GameEvent._(GameEventType.cargoDelivered);

  factory GameEvent.captainTaken() =>
      const GameEvent._(GameEventType.captainTaken);

  factory GameEvent.captainRescued() =>
      const GameEvent._(GameEventType.captainRescued);

  final LandmarkKind? landmark;
  final GameEventType type;
  final EnemyType? enemyType;
  final String? bossId;
  final bool nearHarbor;
  final double amount;
}
