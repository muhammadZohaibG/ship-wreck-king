import 'dart:math' as math;

/// Reload timer for a cannon battery.
class WeaponCooldown {
  WeaponCooldown(this.reloadSeconds) : _remaining = 0;

  double reloadSeconds;
  double _remaining;

  bool get ready => _remaining <= 0;

  /// 0 when just fired, 1 when ready.
  double get readiness =>
      reloadSeconds <= 0 ? 1 : 1 - (_remaining / reloadSeconds).clamp(0.0, 1.0);

  void update(double dt) {
    if (_remaining > 0) _remaining = math.max(0, _remaining - dt);
  }

  /// Consumes the shot if ready. Returns whether the cannon fired.
  bool tryFire() {
    if (!ready) return false;
    _remaining = reloadSeconds;
    return true;
  }

  void reset() => _remaining = 0;
}

/// Computes launch directions/offsets for a volley.
class VolleyPattern {
  /// Returns `(angleOffset, lateralOffset)` pairs for each ball.
  ///
  /// With a spread, balls fan out by [spread] radians; otherwise they fly in
  /// parallel lanes [laneSpacing] apart.
  static List<(double, double)> build(
    int shots,
    double spread, {
    double laneSpacing = 11,
  }) {
    final out = <(double, double)>[];
    final n = math.max(1, shots);
    for (var i = 0; i < n; i++) {
      final centered = i - (n - 1) / 2;
      if (spread > 0) {
        out.add((centered * spread, 0));
      } else {
        out.add((0, centered * laneSpacing));
      }
    }
    return out;
  }
}

/// Angle helpers shared by AI and player aiming.
class Angles {
  static double normalize(double a) {
    var r = a % (2 * math.pi);
    if (r > math.pi) r -= 2 * math.pi;
    if (r < -math.pi) r += 2 * math.pi;
    return r;
  }

  static double diff(double from, double to) => normalize(to - from);

  /// Rotates [current] toward [target] by at most [maxStep].
  static double approach(double current, double target, double maxStep) {
    final d = diff(current, target);
    if (d.abs() <= maxStep) return normalize(target);
    return normalize(current + maxStep * d.sign);
  }

  /// Direction to aim at a moving target so a projectile of [speed] meets it.
  /// Falls back to direct aim when no intercept exists.
  static double leadAngle({
    required double sx,
    required double sy,
    required double tx,
    required double ty,
    required double tvx,
    required double tvy,
    required double speed,
  }) {
    final dx = tx - sx, dy = ty - sy;
    final a = tvx * tvx + tvy * tvy - speed * speed;
    final b = 2 * (dx * tvx + dy * tvy);
    final c = dx * dx + dy * dy;
    double t = -1;
    if (a.abs() < 1e-6) {
      if (b.abs() > 1e-6) t = -c / b;
    } else {
      final disc = b * b - 4 * a * c;
      if (disc >= 0) {
        final s = math.sqrt(disc);
        final t1 = (-b - s) / (2 * a), t2 = (-b + s) / (2 * a);
        t = [
          t1,
          t2,
        ].where((x) => x > 0).fold(-1.0, (p, x) => p < 0 ? x : math.min(p, x));
      }
    }
    if (t <= 0 || t > 3) return math.atan2(dy, dx);
    return math.atan2(dy + tvy * t, dx + tvx * t);
  }
}

/// Firing arc of a fixed cannon mount.
class MountArc {
  /// Half-width of the arc in which a mount counts as "facing" a target.
  static const double halfWidth = 0.42;

  /// True when a target at offset (dx, dy) lies within [range] and inside the
  /// arc of a mount pointing at absolute angle [mountAngle].
  static bool covers(double mountAngle, double dx, double dy, double range) {
    final d2 = dx * dx + dy * dy;
    if (d2 > range * range) return false;
    return Angles.diff(mountAngle, math.atan2(dy, dx)).abs() <= halfWidth;
  }
}
