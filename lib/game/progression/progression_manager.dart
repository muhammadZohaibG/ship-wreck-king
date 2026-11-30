import 'dart:math' as math;

import '../../data/missions_data.dart';
import '../../data/regions_data.dart';
import '../../data/ships_data.dart';
import '../../data/upgrades_data.dart';
import '../../data/weapons_data.dart';
import '../../models/player_save_data.dart';
import '../../models/region_definition.dart';
import '../../models/ship_definition.dart';
import '../../models/weapon_definition.dart';
import '../economy/currency_manager.dart';
import '../ships/ship_stats.dart';

enum TxResult {
  success,
  insufficientFunds,
  maxLevel,
  locked,
  notOwned,
  alreadyOwned,
  levelTooLow,
  missionRequired,
  notNeeded,
  invalid,
}

const Map<TxResult, String> kTxMessages = {
  TxResult.success: 'Success!',
  TxResult.insufficientFunds:
      'Not enough coins! Sink more enemies to earn coins.',
  TxResult.maxLevel: 'Already at max level.',
  TxResult.locked: 'This is still locked.',
  TxResult.notOwned: 'Buy this ship first.',
  TxResult.alreadyOwned: 'You already own this.',
  TxResult.levelTooLow: 'Captain level too low.',
  TxResult.missionRequired: 'Complete the required mission first.',
  TxResult.notNeeded: 'Ship is already fully repaired.',
  TxResult.invalid: 'That is not possible.',
};

/// Validated mutations of ships, weapons, levels and regions.
class ProgressionManager {
  ProgressionManager(this.data) : currency = CurrencyManager(data);

  final PlayerSaveData data;
  final CurrencyManager currency;

  static const int maxLevel = 30;
  static const double repairCoinsPerHp = 0.35;

  /// Health the salvage crew restores after the ship sinks.
  static const double salvageFraction = 0.25;

  // ---------------------------------------------------------------- levels

  static int xpToNext(int level) => (60 * math.pow(level, 1.45)).round();

  /// Adds XP and returns how many levels were gained.
  int addXp(int amount) {
    if (amount <= 0) return 0;
    data.xp += amount;
    var gained = 0;
    while (data.level < maxLevel && data.xp >= xpToNext(data.level)) {
      data.xp -= xpToNext(data.level);
      data.level++;
      gained++;
    }
    if (data.level >= maxLevel) data.xp = math.min(data.xp, xpToNext(maxLevel));
    return gained;
  }

  // ----------------------------------------------------------------- stats

  ShipDefinition get activeShip => shipById(data.selectedShipId);
  WeaponDefinition get equippedWeapon => weaponById(data.equippedWeaponId);

  Map<String, int> shipUpgradesOf(String shipId) =>
      data.shipUpgrades[shipId] ?? const {};
  Map<String, int> weaponUpgradesOf(String weaponId) =>
      data.weaponUpgrades[weaponId] ?? const {};

  int shipUpgradeLevel(String shipId, String track) =>
      shipUpgradesOf(shipId)[track] ?? 0;
  int weaponUpgradeLevel(String weaponId, String track) =>
      weaponUpgradesOf(weaponId)[track] ?? 0;

  ShipStats statsFor(String shipId, {String? weaponId}) => ShipStats.compute(
    ship: shipById(shipId),
    shipUpgrades: shipUpgradesOf(shipId),
    weapon: weaponById(weaponId ?? data.equippedWeaponId),
    weaponUpgrades: weaponUpgradesOf(weaponId ?? data.equippedWeaponId),
  );

  ShipStats get activeStats => statsFor(data.selectedShipId);

  // ---------------------------------------------------------------- health

  double healthOf(String shipId) {
    final max = statsFor(shipId).maxHealth;
    return (data.shipHealth[shipId] ?? max).clamp(0.0, max);
  }

  double get activeHealth => healthOf(data.selectedShipId);

  void setHealth(String shipId, double hp) {
    final max = statsFor(shipId).maxHealth;
    data.shipHealth[shipId] = hp.isFinite ? hp.clamp(0.0, max) : max;
  }

  /// After a sinking the ship is salvaged with a small amount of health so
  /// the player can always sail again.
  void salvageAfterDefeat(String shipId) {
    final max = statsFor(shipId).maxHealth;
    setHealth(shipId, math.max(healthOf(shipId), max * salvageFraction));
  }

  /// Ad reward: restores [fraction] of max hull for free.
  TxResult freeRepair(String shipId, double fraction) {
    if (!data.ownedShips.contains(shipId)) return TxResult.notOwned;
    final max = statsFor(shipId).maxHealth;
    final hp = healthOf(shipId);
    if (max - hp <= 0.0001) return TxResult.notNeeded;
    setHealth(shipId, math.min(max, hp + max * fraction));
    return TxResult.success;
  }

  int repairCost(String shipId, {double? amount}) {
    final max = statsFor(shipId).maxHealth;
    final missing = max - healthOf(shipId);
    final hp = math.min(missing, amount ?? missing);
    if (hp <= 0.0001) return 0;
    return math.max(1, (hp * repairCoinsPerHp).ceil());
  }

  /// Repairs [amount] HP (or to full when null).
  TxResult repair(String shipId, {double? amount}) {
    if (!data.ownedShips.contains(shipId)) return TxResult.notOwned;
    if (amount != null && amount <= 0) return TxResult.invalid;
    final max = statsFor(shipId).maxHealth;
    final current = healthOf(shipId);
    final missing = max - current;
    if (missing <= 0.0001) return TxResult.notNeeded;
    final hp = math.min(missing, amount ?? missing);
    final cost = repairCost(shipId, amount: hp);
    if (!currency.spend(cost)) return TxResult.insufficientFunds;
    setHealth(shipId, current + hp);
    return TxResult.success;
  }

  // -------------------------------------------------------------- upgrades

  static int _roundCost(double c) => (c / 5).round() * 5;

  /// Price reduction earned by watching an optional ad.
  static const double adDiscount = 0.3;

  /// [cost] after a discount of [discount] (0..0.9).
  static int discounted(int cost, double discount) =>
      _roundCost(cost * (1 - discount.clamp(0.0, 0.9)));

  int shipUpgradeCost(String shipId, UpgradeTrack track) {
    final level = shipUpgradeLevel(shipId, track.id);
    final tier = shipById(shipId).tier;
    return _roundCost(
      track.baseCost * (1 + 0.55 * tier) * math.pow(1.55, level),
    );
  }

  int weaponUpgradeCost(String weaponId, UpgradeTrack track) {
    final level = weaponUpgradeLevel(weaponId, track.id);
    final tier = weaponById(weaponId).tier;
    return _roundCost(track.baseCost * (1 + 0.5 * tier) * math.pow(1.5, level));
  }

  TxResult upgradeShip(String shipId, String trackId, {double discount = 0}) {
    final track = shipTrackById(trackId);
    if (track == null || !isKnownShip(shipId)) return TxResult.invalid;
    if (!data.ownedShips.contains(shipId)) return TxResult.notOwned;
    final level = shipUpgradeLevel(shipId, trackId);
    if (level >= track.maxLevel) return TxResult.maxLevel;
    final cost = discounted(shipUpgradeCost(shipId, track), discount);
    final oldMax = statsFor(shipId).maxHealth;
    final oldHp = healthOf(shipId);
    if (!currency.spend(cost)) return TxResult.insufficientFunds;
    data.shipUpgrades.putIfAbsent(shipId, () => {})[trackId] = level + 1;
    data.upgradesPurchased++;
    // Keep the same amount of damage when max health grows.
    final newMax = statsFor(shipId).maxHealth;
    if (newMax != oldMax) setHealth(shipId, oldHp + (newMax - oldMax));
    return TxResult.success;
  }

  TxResult upgradeWeapon(
    String weaponId,
    String trackId, {
    double discount = 0,
  }) {
    final track = weaponTrackById(trackId);
    if (track == null || !isKnownWeapon(weaponId)) return TxResult.invalid;
    if (!data.unlockedWeapons.contains(weaponId)) return TxResult.locked;
    final level = weaponUpgradeLevel(weaponId, trackId);
    if (level >= track.maxLevel) return TxResult.maxLevel;
    if (!currency.spend(
      discounted(weaponUpgradeCost(weaponId, track), discount),
    )) {
      return TxResult.insufficientFunds;
    }
    data.weaponUpgrades.putIfAbsent(weaponId, () => {})[trackId] = level + 1;
    data.upgradesPurchased++;
    return TxResult.success;
  }

  // ----------------------------------------------------------------- ships

  TxResult checkShipUnlock(String shipId) {
    if (!isKnownShip(shipId)) return TxResult.invalid;
    final ship = shipById(shipId);
    if (data.ownedShips.contains(shipId)) return TxResult.alreadyOwned;
    if (data.level < ship.requiredLevel) return TxResult.levelTooLow;
    final req = ship.requiredMissionId;
    if (req != null && !data.completedMissions.contains(req)) {
      return TxResult.missionRequired;
    }
    if (!currency.canAfford(ship.unlockCost)) return TxResult.insufficientFunds;
    return TxResult.success;
  }

  TxResult unlockShip(String shipId) {
    final check = checkShipUnlock(shipId);
    if (check != TxResult.success) return check;
    if (!currency.spend(shipById(shipId).unlockCost)) {
      return TxResult.insufficientFunds;
    }
    data.ownedShips.add(shipId);
    return TxResult.success;
  }

  TxResult selectShip(String shipId) {
    if (!isKnownShip(shipId)) return TxResult.invalid;
    if (!data.ownedShips.contains(shipId)) return TxResult.locked;
    data.selectedShipId = shipId;
    return TxResult.success;
  }

  // --------------------------------------------------------------- weapons

  TxResult checkWeaponUnlock(String weaponId) {
    if (!isKnownWeapon(weaponId)) return TxResult.invalid;
    final w = weaponById(weaponId);
    if (data.unlockedWeapons.contains(weaponId)) return TxResult.alreadyOwned;
    if (data.level < w.requiredLevel) return TxResult.levelTooLow;
    if (!currency.canAfford(w.unlockCost)) return TxResult.insufficientFunds;
    return TxResult.success;
  }

  TxResult unlockWeapon(String weaponId) {
    final check = checkWeaponUnlock(weaponId);
    if (check != TxResult.success) return check;
    if (!currency.spend(weaponById(weaponId).unlockCost)) {
      return TxResult.insufficientFunds;
    }
    data.unlockedWeapons.add(weaponId);
    return TxResult.success;
  }

  TxResult equipWeapon(String weaponId) {
    if (!isKnownWeapon(weaponId)) return TxResult.invalid;
    if (!data.unlockedWeapons.contains(weaponId)) return TxResult.locked;
    // Weapon change can alter nothing about max health, but keep health valid.
    data.equippedWeaponId = weaponId;
    return TxResult.success;
  }

  // ---------------------------------------------------------------- mounts

  /// Save key for one cannon slot: 'front' for slot 0 (older saves), then
  /// 'front#1', 'front#2'...
  static String slotKey(Mount m, int slot) =>
      slot == 0 ? m.name : '${m.name}#$slot';

  /// Weapon in [slot] of [mount] on [shipId], or null when the slot is empty
  /// or the hull has no such slot.
  WeaponDefinition? mountedWeapon(String shipId, Mount mount, [int slot = 0]) {
    if (slot < 0 || slot >= shipById(shipId).slotsAt(mount)) return null;
    final id =
        data.loadouts[shipId]?[slotKey(mount, slot)] ?? data.equippedWeaponId;
    if (id.isEmpty) return null;
    if (!data.unlockedWeapons.contains(id)) {
      return weaponById(PlayerSaveData.starterWeaponId);
    }
    return weaponById(id);
  }

  /// All loaded cannons pointing in [mount].
  List<WeaponDefinition> weaponsAt(String shipId, Mount mount) => [
    for (var i = 0; i < shipById(shipId).slotsAt(mount); i++)
      ?mountedWeapon(shipId, mount, i),
  ];

  int loadedCannons(String shipId) =>
      shipById(shipId).mounts
          .fold(0, (n, m) => n + weaponsAt(shipId, m).length);

  /// Stats of one cannon slot (ship upgrades + that weapon's own).
  ShipStats mountStats(String shipId, Mount mount, [int slot = 0]) {
    final w = mountedWeapon(shipId, mount, slot) ?? equippedWeapon;
    return statsFor(shipId, weaponId: w.id);
  }

  /// Balls per shot from one slot; the "Extra Cannons" upgrade adds a ball
  /// to every broadside slot.
  int mountShots(String shipId, Mount mount, [int slot = 0]) {
    final w = mountedWeapon(shipId, mount, slot);
    if (w == null) return 0;
    return w.shots + (mount.isSide ? shipUpgradeLevel(shipId, 'gundeck') : 0);
  }

  /// Installs [weaponId] in one slot, or empties it when null.
  TxResult setMount(
    String shipId,
    Mount mount,
    String? weaponId, {
    int slot = 0,
  }) {
    if (!isKnownShip(shipId)) return TxResult.invalid;
    if (!data.ownedShips.contains(shipId)) return TxResult.notOwned;
    if (slot < 0 || slot >= shipById(shipId).slotsAt(mount)) {
      return TxResult.locked;
    }
    if (weaponId != null) {
      if (!isKnownWeapon(weaponId)) return TxResult.invalid;
      if (!data.unlockedWeapons.contains(weaponId)) return TxResult.locked;
    }
    // Never allow a ship with every slot empty.
    if (weaponId == null &&
        mountedWeapon(shipId, mount, slot) != null &&
        loadedCannons(shipId) <= 1) {
      return TxResult.invalid;
    }
    data.loadouts.putIfAbsent(shipId, () => {})[slotKey(mount, slot)] =
        weaponId ?? '';
    return TxResult.success;
  }

  // --------------------------------------------------------------- regions

  bool isRegionUnlocked(String regionId) =>
      data.unlockedRegions.contains(regionId);

  /// Unlocks any region whose required mission is complete. Returns the
  /// newly unlocked regions.
  List<RegionDefinition> refreshRegionUnlocks() {
    final fresh = <RegionDefinition>[];
    for (final r in kRegions) {
      if (data.unlockedRegions.contains(r.id)) continue;
      final req = r.requiredMissionId;
      if (req == null || data.completedMissions.contains(req)) {
        data.unlockedRegions.add(r.id);
        fresh.add(r);
      }
    }
    return fresh;
  }

  TxResult selectRegion(String regionId) {
    if (!isKnownRegion(regionId)) return TxResult.invalid;
    if (!isRegionUnlocked(regionId)) return TxResult.locked;
    data.currentRegionId = regionId;
    return TxResult.success;
  }

  // ------------------------------------------------------------- integrity

  /// Repairs inconsistent save data (e.g. hand-edited or from an old build).
  void sanitize() {
    data.ownedShips.removeWhere((id) => !isKnownShip(id));
    data.ownedShips.add(PlayerSaveData.starterShipId);
    if (!data.ownedShips.contains(data.selectedShipId)) {
      data.selectedShipId = PlayerSaveData.starterShipId;
    }
    data.unlockedWeapons.removeWhere((id) => !isKnownWeapon(id));
    data.unlockedWeapons.add(PlayerSaveData.starterWeaponId);
    if (!data.unlockedWeapons.contains(data.equippedWeaponId)) {
      data.equippedWeaponId = PlayerSaveData.starterWeaponId;
    }
    data.loadouts.removeWhere((id, _) => !isKnownShip(id));
    data.loadouts.forEach((shipId, slots) {
      final ship = shipById(shipId);
      final valid = {
        for (final m in ship.mounts)
          for (var i = 0; i < ship.slotsAt(m); i++) slotKey(m, i),
      };
      slots.removeWhere(
        (m, w) =>
            !valid.contains(m) ||
            (w.isNotEmpty && !data.unlockedWeapons.contains(w)),
      );
    });
    data.shipUpgrades.removeWhere((id, _) => !isKnownShip(id));
    data.shipUpgrades.forEach((_, tracks) {
      tracks.removeWhere((t, _) => shipTrackById(t) == null);
      tracks.updateAll((t, l) => l.clamp(0, shipTrackById(t)!.maxLevel));
    });
    data.weaponUpgrades.removeWhere((id, _) => !isKnownWeapon(id));
    data.weaponUpgrades.forEach((_, tracks) {
      tracks.removeWhere((t, _) => weaponTrackById(t) == null);
      tracks.updateAll((t, l) => l.clamp(0, weaponTrackById(t)!.maxLevel));
    });
    data.shipHealth.removeWhere((id, _) => !isKnownShip(id));
    for (final id in data.shipHealth.keys.toList()) {
      setHealth(id, data.shipHealth[id]!);
    }
    data.completedMissions.removeWhere((id) => missionById(id) == null);
    data.missionProgress.removeWhere((id, _) => missionById(id) == null);
    data.unlockedRegions.removeWhere((id) => !isKnownRegion(id));
    data.unlockedRegions.add(PlayerSaveData.starterRegionId);
    refreshRegionUnlocks();
    if (!data.unlockedRegions.contains(data.currentRegionId)) {
      data.currentRegionId = PlayerSaveData.starterRegionId;
    }
    data.level = data.level.clamp(1, maxLevel);
    if (data.coins < 0) data.coins = 0;
  }
}
