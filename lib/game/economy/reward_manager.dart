/// Per-sortie reward ledger. Each enemy and treasure has a unique runtime id
/// and can pay out exactly once, no matter how many hits or pickup checks
/// report it.
class RewardManager {
  RewardManager({required this.grantCoins, required this.grantXp});

  final int Function(int coins) grantCoins;
  final void Function(int xp) grantXp;

  final Set<int> _rewardedEnemies = {};
  final Set<int> _rewardedTreasures = {};

  int sessionCoins = 0;
  int sessionKills = 0;
  int sessionTreasures = 0;

  /// Returns the coins granted, or null if this enemy already paid out.
  int? rewardEnemyKill(int enemyUid, {required int coins, required int xp}) {
    if (!_rewardedEnemies.add(enemyUid)) return null;
    sessionKills++;
    final got = grantCoins(coins);
    sessionCoins += got;
    grantXp(xp);
    return got;
  }

  int? rewardTreasure(int treasureUid, int coins) {
    if (!_rewardedTreasures.add(treasureUid)) return null;
    sessionTreasures++;
    final got = grantCoins(coins);
    sessionCoins += got;
    return got;
  }

  /// Coins from loose pickups (barrels); each pickup id pays once.
  int? rewardPickup(int pickupUid, int coins) {
    if (!_rewardedTreasures.add(-pickupUid - 1)) return null;
    final got = grantCoins(coins);
    sessionCoins += got;
    return got;
  }

  bool wasEnemyRewarded(int uid) => _rewardedEnemies.contains(uid);
}
