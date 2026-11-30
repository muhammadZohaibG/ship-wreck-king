import '../ships/ship_stats.dart';

/// Hull points of a single ship. Guarantees health stays in [0, max] and that
/// the transition to destroyed happens exactly once.
class HealthState {
  HealthState({required double max, double? current, this.armor = 0})
    : _max = max <= 0 ? 1 : max,
      _current = (current ?? max).clamp(0.0, max <= 0 ? 1 : max);

  double _max;
  double _current;
  double armor;
  bool _destroyed = false;

  double get max => _max;
  double get current => _current;
  double get fraction => _current / _max;
  bool get isDestroyed => _destroyed;
  bool get isAlive => !_destroyed;

  /// Applies [raw] damage reduced by armour. Returns the result of the hit;
  /// hits on an already destroyed ship are ignored.
  ///
  /// [pierce] skips armour (fire burns through iron plating).
  DamageResult takeDamage(double raw, {bool pierce = false}) {
    if (_destroyed) return const DamageResult(0, false);
    final dealt = pierce
        ? (raw.isNaN || raw <= 0 ? 0.0 : raw)
        : DamageMath.mitigate(raw, armor);
    _current = (_current - dealt).clamp(0.0, _max);
    if (_current <= 0) {
      _destroyed = true;
      return DamageResult(dealt, true);
    }
    return DamageResult(dealt, false);
  }

  /// Restores health; returns the amount actually healed.
  double heal(double amount) {
    if (_destroyed || amount <= 0) return 0;
    final before = _current;
    _current = (_current + amount).clamp(0.0, _max);
    return _current - before;
  }

  /// Brings a destroyed ship back afloat with [hp] hull points.
  void revive(double hp) {
    _destroyed = false;
    _current = hp.clamp(1.0, _max);
  }

  void setMax(double max) {
    _max = max <= 0 ? 1 : max;
    _current = _current.clamp(0.0, _max);
  }
}

class DamageResult {
  const DamageResult(this.dealt, this.killed);

  final double dealt;

  /// True only for the hit that destroyed the ship.
  final bool killed;
}
