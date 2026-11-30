import '../../models/player_save_data.dart';

/// The only code path allowed to change the coin balance.
class CurrencyManager {
  CurrencyManager(this._data);

  final PlayerSaveData _data;
  static const int maxCoins = 999999999;

  int get coins => _data.coins;

  bool canAfford(int cost) => cost >= 0 && _data.coins >= cost;

  /// Deducts [cost] if affordable. Never lets the balance go negative.
  bool spend(int cost) {
    if (!canAfford(cost)) return false;
    _data.coins -= cost;
    return true;
  }

  /// Adds earned coins; non-positive amounts are ignored.
  int earn(int amount) {
    if (amount <= 0) return 0;
    final before = _data.coins;
    _data.coins = (_data.coins + amount).clamp(0, maxCoins);
    return _data.coins - before;
  }
}
