import 'dart:math' as math;

import '../combat/weapon_system.dart';

/// Arcade sailing model shared by the player and enemy ships.
///
/// The ship turns toward a desired heading at a limited rate and accelerates
/// toward a throttle-scaled top speed; hard turns bleed speed. Everything is
/// delta-time based.
class ShipMotion {
  ShipMotion({
    required this.x,
    required this.y,
    this.heading = 0,
    required this.maxSpeed,
    required this.acceleration,
    required this.turnRate,
  });

  double x;
  double y;

  /// Radians; 0 points along +x.
  double heading;
  double speed = 0;
  double maxSpeed;
  double acceleration;
  double turnRate;

  /// External push (collisions, recoil) that decays over time.
  double pushX = 0;
  double pushY = 0;

  double get vx => math.cos(heading) * speed + pushX;
  double get vy => math.sin(heading) * speed + pushY;

  /// Advances the simulation.
  ///
  /// [desiredHeading] is ignored when [throttle] is zero. Throttle in 0..1.
  void update(double dt, {double? desiredHeading, double throttle = 0}) {
    if (dt <= 0) return;
    final t = throttle.clamp(0.0, 1.0);
    var target = 0.0;
    if (desiredHeading != null && t > 0) {
      // A ship only turns while it moves: the faster it goes the tighter it
      // can turn, so reversing course sweeps a wide arc instead of
      // spinning on the spot.
      final turnScale = 0.4 + 0.6 * (speed / maxSpeed).clamp(0.0, 1.0);
      heading = Angles.approach(
        heading,
        desiredHeading,
        turnRate * turnScale * dt,
      );
      final misalign = Angles.diff(heading, desiredHeading).abs();
      final alignFactor = (math.cos(misalign) * 0.5 + 0.5).clamp(0.55, 1.0);
      target = maxSpeed * t * alignFactor;
    }
    if (speed < target) {
      speed = math.min(target, speed + acceleration * dt);
    } else {
      // Brake harder when the player releases the stick or turns hard.
      final decel = acceleration * (target == 0 ? 0.9 : 1.3);
      speed = math.max(target, speed - decel * dt);
    }
    final pushDecay = math.exp(-4 * dt);
    pushX *= pushDecay;
    pushY *= pushDecay;
    x += vx * dt;
    y += vy * dt;
  }

  /// Immediately halts the ship (used when it is destroyed).
  void stop() {
    speed = 0;
    pushX = 0;
    pushY = 0;
  }
}
