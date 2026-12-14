import 'dart:math' as math;

import '../../data/missions_data.dart';
import '../../data/ships_data.dart';
import '../../data/upgrades_data.dart';
import '../../models/mission_definition.dart';
import '../../models/player_save_data.dart';
import '../progression/progression_manager.dart';
import 'game_event.dart';

/// Result of completing a mission.
class MissionCompletion {
  const MissionCompletion(this.mission, this.coins, this.levelsGained);

  final MissionDefinition mission;
  final int coins;
  final int levelsGained;
}

/// Event-driven mission tracking. Rewards are paid exactly once, when the
/// mission id is first added to the completed set.
class MissionManager {
  MissionManager(this.data, this.progression);

  final PlayerSaveData data;
  final ProgressionManager progression;

  bool isCompleted(String id) => data.completedMissions.contains(id);

  bool isUnlocked(MissionDefinition m) {
    final req = m.requiresMissionId;
    return req == null || isCompleted(req);
  }

  bool isActive(MissionDefinition m) => !isCompleted(m.id) && isUnlocked(m);

  int progressOf(MissionDefinition m) {
    if (isCompleted(m.id)) return m.target;
    if (m.objective.isStateBased) return _stateValue(m).clamp(0, m.target);
    return (data.missionProgress[m.id] ?? 0).clamp(0, m.target);
  }

  /// The mission shown on the HUD and menu: the first active one by order.
  MissionDefinition? get currentMission {
    for (final m in kMissions) {
      if (isActive(m)) return m;
    }
    return null;
  }

  bool get allComplete => kMissions.every((m) => isCompleted(m.id));

  int get completedCount => data.completedMissions.length;

  /// Applies an event to every active mission and returns the missions that
  /// were completed by it (rewards already granted).
  List<MissionCompletion> handle(GameEvent event) {
    final done = <MissionCompletion>[];
    for (final m in kMissions) {
      if (!isActive(m)) continue;
      final inc = _increment(m, event);
      if (inc <= 0) continue;
      final next = ((data.missionProgress[m.id] ?? 0) + inc).clamp(0, m.target);
      data.missionProgress[m.id] = next;
      if (next >= m.target) {
        final c = _complete(m);
        if (c != null) done.add(c);
      }
    }
    return [...done, ...refresh()];
  }

  /// Completes upgrade missions the saved game already satisfies. Runs after
  /// every event and when a save loads, so work done ahead of time counts and
  /// finishing one task can finish the next.
  List<MissionCompletion> refresh() {
    final done = <MissionCompletion>[];
    var again = true;
    while (again) {
      again = false;
      for (final m in kMissions) {
        if (!m.objective.isStateBased || !isActive(m)) continue;
        final v = _stateValue(m).clamp(0, m.target);
        data.missionProgress[m.id] = v;
        if (v >= m.target) {
          final c = _complete(m);
          if (c != null) {
            done.add(c);
            again = true;
          }
        }
      }
    }
    return done;
  }

  /// Upgrade levels the player owns for an upgrade mission.
  int _stateValue(MissionDefinition m) {
    final ship = data.selectedShipId;
    int shipLevels(bool Function(UpgradeGroup g) pick) => [
      for (final t in kShipTracks)
        if (pick(t.group)) progression.shipUpgradeLevel(ship, t.id),
    ].fold(0, (a, b) => a + b);
    return switch (m.objective) {
      MissionObjective.upgradeShip => shipLevels(
        (g) => g == UpgradeGroup.hull || g == UpgradeGroup.speed,
      ),
      MissionObjective.upgradeCannon =>
        shipLevels((g) => g == UpgradeGroup.cannon) +
            [
              for (final t in kWeaponTracks)
                progression.weaponUpgradeLevel(data.equippedWeaponId, t.id),
            ].fold(0, (a, b) => a + b),
      MissionObjective.reachLevel => data.level,
      MissionObjective.ownShip => [
        for (final id in data.ownedShips) shipById(id).tier,
      ].fold(0, math.max),
      _ => 0,
    };
  }

  MissionCompletion? _complete(MissionDefinition m) {
    if (!data.completedMissions.add(m.id)) return null;
    final coins = progression.currency.earn(m.coinReward);
    final levels = progression.addXp(m.xpReward);
    progression.refreshRegionUnlocks();
    return MissionCompletion(m, coins, levels);
  }

  int _increment(MissionDefinition m, GameEvent e) {
    switch (m.objective) {
      case MissionObjective.sailDistance:
        return e.type == GameEventType.distanceSailed ? e.amount.round() : 0;
      case MissionObjective.destroyAny:
        return e.type == GameEventType.enemyDestroyed ? 1 : 0;
      case MissionObjective.destroyType:
        return e.type == GameEventType.enemyDestroyed &&
                e.enemyType == m.enemyType
            ? 1
            : 0;
      case MissionObjective.collectTreasure:
        return e.type == GameEventType.treasureCollected ? 1 : 0;
      case MissionObjective.purchaseUpgrade:
        return e.type == GameEventType.upgradePurchased ? 1 : 0;
      case MissionObjective.defendHarbor:
        return e.type == GameEventType.enemyDestroyed && e.nearHarbor ? 1 : 0;
      case MissionObjective.upgradeShip:
      case MissionObjective.upgradeCannon:
      case MissionObjective.reachLevel:
      case MissionObjective.ownShip:
        return 0; // read from the save by [refresh]
      case MissionObjective.discover:
        return e.type == GameEventType.landmarkFound && e.landmark == m.landmark
            ? 1
            : 0;
      case MissionObjective.lootWrecks:
        return e.type == GameEventType.wreckLooted ? 1 : 0;
      case MissionObjective.race:
        return e.type == GameEventType.raceWon ? 1 : 0;
      case MissionObjective.meetAlly:
        return e.type == GameEventType.allyMet ? 1 : 0;
      case MissionObjective.deliverCargo:
        return e.type == GameEventType.cargoDelivered ? 1 : 0;
      case MissionObjective.captureCaptain:
        return e.type == GameEventType.captainTaken ? 1 : 0;
      case MissionObjective.rescueCaptain:
        return e.type == GameEventType.captainRescued ? 1 : 0;
      case MissionObjective.defeatBoss:
        return e.type == GameEventType.enemyDestroyed && e.bossId == m.bossId
            ? 1
            : 0;
    }
  }
}
