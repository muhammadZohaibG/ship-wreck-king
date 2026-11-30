import 'dart:math' as math;
import 'dart:typed_data';

import '../../models/weapon_definition.dart';

/// Fixed-capacity pool of cannonballs stored as parallel arrays so firing
/// never allocates. Pure Dart; the Flame component renders it.
class ProjectilePool {
  ProjectilePool(this.capacity)
    : x = Float64List(capacity),
      y = Float64List(capacity),
      vx = Float64List(capacity),
      vy = Float64List(capacity),
      damage = Float64List(capacity),
      travelled = Float64List(capacity),
      range = Float64List(capacity),
      splash = Float64List(capacity),
      team = Int8List(capacity),
      owner = Int32List(capacity),
      burnDps = Float32List(capacity),
      burnTime = Float32List(capacity),
      slow = Float32List(capacity),
      slowTime = Float32List(capacity),
      active = List<bool>.filled(capacity, false);

  final int capacity;
  final Float64List x, y, vx, vy, damage, travelled, range, splash;

  /// 0 = fired by the player, 1 = by anyone else (only colours the ball).
  final Int8List team;

  /// Uid of the ship that fired the ball. It never hits its own ship but
  /// hits every other ship in its path, friend or foe.
  final Int32List owner;

  /// Fire and chain-shot effect carried by each ball.
  final Float32List burnDps, burnTime, slow, slowTime;
  final List<bool> active;
  int _cursor = 0;
  int activeCount = 0;

  static const int teamPlayer = 0;
  static const int teamEnemy = 1;

  /// Launches a ball; returns its slot or -1 when the pool is full.
  int spawn({
    required double x,
    required double y,
    required double angle,
    required double speed,
    required double damage,
    required double range,
    required int team,
    double splash = 0,
    int owner = 0,
    ShotEffect effect = ShotEffect.none,
    double inheritVx = 0,
    double inheritVy = 0,
  }) {
    for (var n = 0; n < capacity; n++) {
      final i = (_cursor + n) % capacity;
      if (active[i]) continue;
      _cursor = (i + 1) % capacity;
      active[i] = true;
      activeCount++;
      this.x[i] = x;
      this.y[i] = y;
      vx[i] = math.cos(angle) * speed + inheritVx * 0.4;
      vy[i] = math.sin(angle) * speed + inheritVy * 0.4;
      this.damage[i] = damage;
      this.range[i] = range;
      this.splash[i] = splash;
      this.team[i] = team;
      this.owner[i] = owner;
      burnDps[i] = effect.burnDps;
      burnTime[i] = effect.burnSeconds;
      slow[i] = effect.slow;
      slowTime[i] = effect.slowSeconds;
      travelled[i] = 0;
      return i;
    }
    return -1;
  }

  void kill(int i) {
    if (!active[i]) return;
    active[i] = false;
    activeCount--;
  }

  void clear() {
    for (var i = 0; i < capacity; i++) {
      active[i] = false;
    }
    activeCount = 0;
  }

  /// Moves every ball. [onExpire] fires for balls that ran out of range or
  /// left the world (they are removed afterwards).
  void step(double dt, double worldSize, void Function(int i) onExpire) {
    for (var i = 0; i < capacity; i++) {
      if (!active[i]) continue;
      final dx = vx[i] * dt, dy = vy[i] * dt;
      x[i] += dx;
      y[i] += dy;
      travelled[i] += math.sqrt(dx * dx + dy * dy);
      final out =
          x[i] < -50 ||
          y[i] < -50 ||
          x[i] > worldSize + 50 ||
          y[i] > worldSize + 50;
      if (travelled[i] >= range[i] || out) {
        if (!out) onExpire(i);
        kill(i);
      }
    }
  }

  /// The effect carried by ball [i].
  ShotEffect effectOf(int i) => ShotEffect(
    burnDps: burnDps[i],
    burnSeconds: burnTime[i],
    slow: slow[i],
    slowSeconds: slowTime[i],
  );

  /// Fraction of flight completed, used to draw the ballistic arc.
  double progress(int i) => (travelled[i] / range[i]).clamp(0.0, 1.0);
}
