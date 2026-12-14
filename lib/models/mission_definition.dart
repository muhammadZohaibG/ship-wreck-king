import 'enemy_definition.dart';

enum MissionObjective {
  sailDistance,
  destroyAny,
  destroyType,
  collectTreasure,
  purchaseUpgrade,
  defendHarbor,
  defeatBoss,

  /// Own this many levels of ship upgrades (hull, armour, sails, rudder).
  upgradeShip,

  /// Own this many levels of cannon upgrades (gunnery, extra cannons and the
  /// carried cannon's damage, reload, range).
  upgradeCannon,

  /// Find a landmark: a volcano, whales, or a rare treasure chest.
  discover,

  /// Sail over the wrecks that sunk ships leave behind.
  lootWrecks,

  /// Beat an allied racer to a flag.
  race,

  /// Reach this captain level.
  reachLevel,

  /// Own a ship of at least this tier (the mission's target).
  ownShip,

  /// Sail a long way to meet an allied ship waiting out at sea.
  meetAlly,

  /// Collect cargo at one harbour and drop it at another, with pirates in
  /// the way.
  deliverCargo,

  /// Beat enemy captains until they give up, then take them prisoner.
  captureCaptain,

  /// Free a captured captain from the ships that hold him.
  rescueCaptain,
}

enum LandmarkKind { volcano, whales, rareTreasure }

extension MissionObjectiveX on MissionObjective {
  /// Done at the Dockyard rather than out at sea.
  bool get isDockyardTask =>
      this == MissionObjective.purchaseUpgrade ||
      this == MissionObjective.upgradeShip ||
      this == MissionObjective.upgradeCannon ||
      this == MissionObjective.ownShip;

  /// Progress is read from the saved game, not counted from events.
  bool get isStateBased =>
      this == MissionObjective.upgradeShip ||
      this == MissionObjective.upgradeCannon ||
      this == MissionObjective.reachLevel ||
      this == MissionObjective.ownShip;
}

class MissionDefinition {
  const MissionDefinition({
    required this.id,
    required this.order,
    required this.title,
    required this.description,
    required this.objective,
    required this.target,
    required this.coinReward,
    required this.xpReward,
    required this.regionId,
    required this.hint,
    this.enemyType,
    this.bossId,
    this.landmark,
    this.requiresMissionId,
  });

  final String id;
  final int order;
  final String title;
  final String description;

  /// Step-by-step tip shown when the player taps the mission.
  final String hint;
  final MissionObjective objective;

  /// Count (or distance in world units for [MissionObjective.sailDistance])
  /// needed to complete the mission.
  final int target;
  final int coinReward;
  final int xpReward;

  /// Region where the mission is meant to be played (and where its boss
  /// appears).
  final String regionId;
  final EnemyType? enemyType;
  final String? bossId;

  /// What a [MissionObjective.discover] mission looks for.
  final LandmarkKind? landmark;
  final String? requiresMissionId;
}
