import 'dart:math' as math;

import 'dart:ui' show Color;

import '../../art/ship_25d_painter.dart';
import '../../models/faction.dart';
import '../../models/ship_definition.dart';
import '../../models/weapon_definition.dart';
import '../../services/audio_manager.dart';
import '../camera3d.dart';
import '../combat/cannon_projectile.dart';
import '../combat/damage_system.dart';
import '../combat/weapon_system.dart';
import 'ship_component.dart';
import 'ship_controller.dart';
import 'ship_stats.dart';

/// One loaded cannon mount with its own reload timer.
class MountGun {
  MountGun({
    required this.mount,
    this.slot = 0,
    this.slotsInMount = 1,
    required this.weapon,
    required this.stats,
    required this.shots,
  }) : cooldown = WeaponCooldown(stats.reloadSeconds);

  final Mount mount;

  /// Which of the cannons sharing this direction (0-based).
  final int slot;
  final int slotsInMount;
  final WeaponDefinition weapon;
  final ShipStats stats;
  final int shots;
  final WeaponCooldown cooldown;

  /// Updated every frame: an enemy within range is closest to this
  /// mount's direction (auto-fire shoots).
  bool hasTarget = false;

  /// An enemy within sensing distance is closest to this mount's direction
  /// (the fire button shoots).
  bool sensed = false;

  /// A friendly ship is closer than the enemy in this arc, so auto-fire
  /// holds (the ball would hit the friend first).
  bool friendInWay = false;
}

class PlayerShip extends ShipComponent {
  PlayerShip({
    required ShipDefinition def,
    ShipStyle? style,
    required this.stats,
    required this.guns,
    required double x,
    required double y,
    required double health,
    required super.uid,
  }) : super(
         faction: Faction.player,
         style: style ?? def.style,
         motion: ShipMotion(
           x: x,
           y: y,
           heading: -math.pi / 2,
           maxSpeed: stats.maxSpeed,
           acceleration: stats.acceleration,
           turnRate: stats.turnRate,
         ),
         health: HealthState(
           max: stats.maxHealth,
           current: health,
           armor: stats.armor,
         ),
       );

  final ShipStats stats;

  /// Loaded mounts. Each fires straight out from its side of the hull, so a
  /// shot misses unless an enemy is in that direction.
  final List<MountGun> guns;
  final WeaponCooldown specialAttack = WeaponCooldown(18);
  static const int specialBalls = 12;

  /// Readiness of the fastest-reloading mount (0..1), for the HUD.
  double get readiness =>
      guns.fold(0.0, (r, g) => math.max(r, g.cooldown.readiness));

  @override
  bool get removeWhenSunk => false;

  @override
  double get drawScale => 1.2;

  /// A ship loaded with cargo sails slower.
  @override
  double get loadFactor => game.sites.carrying ? 0.78 : 1;

  @override
  void controlUpdate(double dt) {
    for (final g in guns) {
      g.cooldown.update(dt);
    }
    specialAttack.update(dt);
    motion.maxSpeed = stats.maxSpeed * sailFactor;
    _scanArcs();
    final input = game.input;
    final mag = math.sqrt(
      input.moveX * input.moveX + input.moveY * input.moveY,
    );
    if (mag > 0.12) {
      motion.update(
        dt,
        // The stick is screen-relative: up = where the camera looks.
        desiredHeading: math.atan2(input.moveY, input.moveX) - Camera3D.yaw,
        throttle: ((mag - 0.12) / 0.88).clamp(0.0, 1.0),
      );
    } else {
      motion.update(dt);
    }
    if (input.fireHeld) {
      fireReadyMounts();
    } else if (game.settingsAutoFire) {
      _autoFire();
    }
    if (input.specialRequested) {
      input.specialRequested = false;
      if (specialAttack.tryFire()) fireSpecial();
    }
  }

  /// Marks each mount that has a hostile ship inside its firing arc, and
  /// whether a friendly ship is in the way.
  void _scanArcs() {
    for (final g in guns) {
      g
        ..hasTarget = false
        ..sensed = false
        ..friendInWay = false;
    }
    if (guns.isEmpty) return;
    final mounts = {for (final g in guns) g.mount};
    final maxRange = guns.fold(0.0, (r, g) => math.max(r, g.stats.range));
    final sense = maxRange * senseFactor;
    // Each enemy is assigned to the loaded mount pointing closest to it, so
    // only the cannons on that side answer it.
    final enemyD = <Mount, double>{};
    final friendD = <Mount, double>{};
    var nearest = double.infinity;
    for (final e in game.npcs) {
      if (!e.alive) continue;
      final dx = e.motion.x - motion.x, dy = e.motion.y - motion.y;
      final d = math.sqrt(dx * dx + dy * dy);
      if (d > sense + e.radius) continue;
      final rel = Angles.diff(motion.heading, math.atan2(dy, dx));
      Mount? best;
      var bestOff = double.infinity;
      for (final m in mounts) {
        final off = Angles.diff(m.angle, rel).abs();
        if (off < bestOff) {
          bestOff = off;
          best = m;
        }
      }
      if (best == null) continue;
      if (!game.hostile(this, e)) {
        if (d < (friendD[best] ?? double.infinity)) friendD[best] = d;
        continue;
      }
      if (!game.map.lineOfSight(motion.x, motion.y, e.motion.x, e.motion.y)) {
        continue;
      }
      if (d < (enemyD[best] ?? double.infinity)) enemyD[best] = d;
      for (final g in guns) {
        if (g.mount != best) continue;
        g.sensed = true;
        if (d <= g.stats.range + e.radius && bestOff <= autoFireArc) {
          g.hasTarget = true;
        }
      }
      if (d < nearest) {
        nearest = d;
        game.lastTargeted = e;
      }
    }
    for (final g in guns) {
      final f = friendD[g.mount];
      g.friendInWay = f != null && f < (enemyD[g.mount] ?? double.infinity);
    }
  }

  /// Enemies this far (times the longest cannon range) turn the fire button
  /// toward them.
  static const double senseFactor = 1.6;

  /// Auto-fire waits until an enemy is roughly in line with the cannon.
  static const double autoFireArc = 0.6;

  /// Auto-fire: every loaded mount that faces an enemy fires on its own, so
  /// ships on both sides are engaged at once.
  void _autoFire() {
    final firing = guns
        .where((g) => g.cooldown.ready && g.hasTarget && !g.friendInWay)
        .toList();
    if (firing.isNotEmpty) _fire(firing);
  }

  /// The fire button. With "smart fire" on, only the cannons on the side
  /// of each nearby enemy fire (both sides when enemies are on both); with
  /// nobody around, the forward guns fire.
  void fireReadyMounts() {
    final ready = guns.where((g) => g.cooldown.ready).toList();
    if (ready.isEmpty) return;
    var firing = ready;
    if (game.settingsSmartFire) {
      if (guns.any((g) => g.sensed)) {
        firing = ready.where((g) => g.sensed).toList();
      } else {
        final ahead = ready.where((g) => g.mount == Mount.front).toList();
        if (ahead.isNotEmpty) firing = ahead;
      }
    }
    if (firing.isNotEmpty) _fire(firing);
  }

  void _fire(List<MountGun> firing) {
    var heavy = false;
    for (final g in firing) {
      g.cooldown.tryFire();
      _fireMount(g);
      heavy |= g.weapon.heavySound;
    }
    game.audio.playSfx(heavy ? Sfx.cannonHeavy : Sfx.cannonFire, volume: 0.8);
    game.addShake(heavy ? 4 : 2);
    game.onPlayerFired();
  }

  /// Cannon positions on deck. They match where [_fireMount] launches each
  /// ball, so shots visibly leave from the barrels.
  static (double, double) mountBase(
    ShipStyle style,
    Mount m,
    int slot,
    int slotsInMount,
  ) {
    final spread = slotsInMount <= 1
        ? 0.0
        : (slot - (slotsInMount - 1) / 2) *
              (m.isSide ? style.length * 0.42 : style.beam * 0.5);
    return switch (m) {
      Mount.front => (style.length * 0.36, spread),
      Mount.back => (-style.length * 0.4, spread),
      Mount.right => (spread, style.beam * 0.3),
      Mount.left => (spread, -style.beam * 0.3),
    };
  }

  @override
  List<CannonSpot> get cannonSpots => [
    for (final g in guns)
      () {
        final (x, y) = mountBase(style, g.mount, g.slot, g.slotsInMount);
        return CannonSpot(x, y, g.mount.angle, flash: gunFlash[g.mount] ?? 0);
      }(),
  ];

  @override
  Color get captainCoat => const Color(0xFFB0221C);

  void _fireMount(MountGun g) {
    flashGuns(g.mount);
    final aim = motion.heading + g.mount.angle;
    final c = math.cos(aim), s = math.sin(aim);
    // Balls leave from the barrel tips drawn on deck.
    final barrel = style.beam * 0.42;
    final (bx, by) = mountBase(style, g.mount, g.slot, g.slotsInMount);
    final muzzle = g.mount.isSide ? by.abs() + barrel : bx.abs() + barrel;
    // Broadside balls leave from gunports spread along the hull.
    final lane = g.mount.isSide
        ? style.length * 0.6 / math.max(1, g.shots)
        : 11.0;
    // Cannons sharing a direction fire from separate gunports: spaced
    // along the hull on the sides, side by side at the bow and stern.
    final slotOffset = g.slotsInMount <= 1
        ? 0.0
        : (g.slot - (g.slotsInMount - 1) / 2) *
              (g.mount.isSide ? style.length * 0.42 : style.beam * 0.5);
    for (final (angOff, lateral0) in VolleyPattern.build(
      g.shots,
      g.stats.spreadRadians,
      laneSpacing: lane,
    )) {
      final lateral = lateral0 + slotOffset;
      final ox = motion.x + c * muzzle - s * lateral;
      final oy = motion.y + s * muzzle + c * lateral;
      game.projectiles.spawn(
        x: ox,
        y: oy,
        angle: aim + angOff,
        speed: g.stats.projectileSpeed,
        damage: g.stats.damage,
        range: g.stats.range,
        team: ProjectilePool.teamPlayer,
        owner: uid,
        effect: g.weapon.effect,
        splash: g.stats.splashRadius,
        inheritVx: motion.vx,
        inheritVy: motion.vy,
      );
      game.fx.muzzle(ox, oy, aim);
    }
    motion.pushX -= c * 8;
    motion.pushY -= s * 8;
  }

  /// Storm barrage: a ring of cannonballs in every direction.
  void fireSpecial() {
    for (var i = 0; i < specialBalls; i++) {
      final a = motion.heading + i / specialBalls * math.pi * 2;
      final ox = motion.x + math.cos(a) * radius,
          oy = motion.y + math.sin(a) * radius;
      game.projectiles.spawn(
        x: ox,
        y: oy,
        angle: a,
        speed: stats.projectileSpeed * 0.9,
        damage: stats.damage * 1.3,
        range: stats.range * 0.85,
        team: ProjectilePool.teamPlayer,
        owner: uid,
        splash: stats.splashRadius,
      );
      game.fx.muzzle(ox, oy, a);
    }
    game.audio.playSfx(Sfx.explosion, volume: 0.7);
    game.addShake(8);
    game.services.vibrate(heavy: true);
  }

  @override
  void onDamaged(DamageResult r, int attacker) => game.onPlayerDamaged(r);

  @override
  void onKilled() => game.onPlayerKilled();
}
