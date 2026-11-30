import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/data/ships_data.dart';
import 'package:ship_wreck_king/data/weapons_data.dart';
import 'package:ship_wreck_king/game/combat/cannon_projectile.dart';
import 'package:ship_wreck_king/game/combat/damage_system.dart';
import 'package:ship_wreck_king/game/combat/weapon_system.dart';
import 'package:ship_wreck_king/game/ships/ship_controller.dart';
import 'package:ship_wreck_king/game/ships/ship_stats.dart';

void main() {
  group('HealthState', () {
    test('damage reduces health and never goes below zero', () {
      final h = HealthState(max: 100);
      expect(h.takeDamage(30).dealt, 30);
      expect(h.current, 70);
      final kill = h.takeDamage(500);
      expect(kill.killed, isTrue);
      expect(h.current, 0);
      expect(h.isDestroyed, isTrue);
    });

    test('destroyed ships ignore further hits (no repeated kill)', () {
      final h = HealthState(max: 10);
      expect(h.takeDamage(20).killed, isTrue);
      final again = h.takeDamage(20);
      expect(again.killed, isFalse);
      expect(again.dealt, 0);
    });

    test('armour reduces damage, minimum 1 per hit', () {
      final h = HealthState(max: 100, armor: 60);
      expect(h.takeDamage(20).dealt, closeTo(10, 1e-9)); // 60 armour halves
      expect(DamageMath.mitigate(0.5, 1000), 1);
      expect(DamageMath.mitigate(0, 10), 0);
    });

    test('heal is capped at max and does nothing when destroyed', () {
      final h = HealthState(max: 50, current: 40);
      expect(h.heal(100), 10);
      expect(h.current, 50);
      h.takeDamage(999);
      expect(h.heal(10), 0);
    });

    test('current is clamped into range on construction', () {
      expect(HealthState(max: 50, current: 80).current, 50);
      expect(HealthState(max: 50, current: -5).current, 0);
    });
  });

  group('WeaponCooldown', () {
    test('fires once then waits for reload', () {
      final c = WeaponCooldown(1.0);
      expect(c.tryFire(), isTrue);
      expect(c.tryFire(), isFalse);
      c.update(0.5);
      expect(c.ready, isFalse);
      expect(c.readiness, closeTo(0.5, 1e-9));
      c.update(0.5);
      expect(c.tryFire(), isTrue);
    });

    test('large frame times do not grant extra shots', () {
      final c = WeaponCooldown(0.5)..tryFire();
      c.update(10);
      expect(c.tryFire(), isTrue);
      expect(c.tryFire(), isFalse);
    });
  });

  group('ProjectilePool', () {
    test('spawns, moves with dt and expires at range', () {
      final p = ProjectilePool(4);
      final i = p.spawn(
        x: 0,
        y: 0,
        angle: 0,
        speed: 100,
        damage: 5,
        range: 150,
        team: 0,
      );
      expect(i, isNot(-1));
      final expired = <int>[];
      p.step(1.0, 10000, expired.add);
      expect(p.x[i], closeTo(100, 1e-9));
      expect(p.active[i], isTrue);
      p.step(1.0, 10000, expired.add);
      expect(p.active[i], isFalse);
      expect(expired, [i]);
      expect(p.activeCount, 0);
    });

    test('a killed projectile cannot be killed twice or counted twice', () {
      final p = ProjectilePool(2);
      final i = p.spawn(
        x: 0,
        y: 0,
        angle: 0,
        speed: 1,
        damage: 5,
        range: 10,
        team: 0,
      );
      p.kill(i);
      p.kill(i);
      expect(p.activeCount, 0);
    });

    test('pool is bounded: full pool refuses new shots', () {
      final p = ProjectilePool(2);
      p.spawn(x: 0, y: 0, angle: 0, speed: 1, damage: 1, range: 10, team: 0);
      p.spawn(x: 0, y: 0, angle: 0, speed: 1, damage: 1, range: 10, team: 0);
      expect(
        p.spawn(x: 0, y: 0, angle: 0, speed: 1, damage: 1, range: 10, team: 0),
        -1,
      );
    });

    test('balls leaving the world are removed without splash callback', () {
      final p = ProjectilePool(1);
      p.spawn(
        x: 990,
        y: 10,
        angle: 0,
        speed: 1000,
        damage: 1,
        range: 5000,
        team: 1,
      );
      var called = false;
      p.step(0.2, 1000, (_) => called = true);
      expect(p.activeCount, 0);
      expect(called, isFalse);
    });
  });

  group('Volley & aiming', () {
    test('parallel lanes are centred', () {
      final v = VolleyPattern.build(3, 0, laneSpacing: 10);
      expect(v.map((e) => e.$2), [-10, 0, 10]);
    });

    test('spread fans out symmetrically', () {
      final v = VolleyPattern.build(3, 0.2);
      expect(v.map((e) => e.$1).toList(), [
        closeTo(-0.2, 1e-9),
        0,
        closeTo(0.2, 1e-9),
      ]);
    });

    test('lead angle aims ahead of a crossing target', () {
      final a = Angles.leadAngle(
        sx: 0,
        sy: 0,
        tx: 300,
        ty: 0,
        tvx: 0,
        tvy: 100,
        speed: 400,
      );
      expect(a, greaterThan(0)); // aims "down" toward where the target goes
      final direct = Angles.leadAngle(
        sx: 0,
        sy: 0,
        tx: 300,
        ty: 0,
        tvx: 0,
        tvy: 0,
        speed: 400,
      );
      expect(direct, closeTo(0, 1e-9));
    });

    test('approach turns by at most maxStep and wraps', () {
      expect(Angles.approach(0, math.pi / 2, 0.1), closeTo(0.1, 1e-9));
      expect(Angles.approach(3.0, -3.0, 1), closeTo(-3.0, 1e-9));
    });
  });

  group('ShipMotion', () {
    test('accelerates toward max speed and is frame-rate independent', () {
      ShipMotion make() =>
          ShipMotion(x: 0, y: 0, maxSpeed: 100, acceleration: 50, turnRate: 2);
      final a = make(), b = make();
      for (var i = 0; i < 60; i++) {
        a.update(1 / 60, desiredHeading: 0, throttle: 1);
      }
      for (var i = 0; i < 30; i++) {
        b.update(1 / 30, desiredHeading: 0, throttle: 1);
      }
      expect(a.speed, closeTo(50, 1e-6));
      expect(b.speed, closeTo(50, 1e-6));
      expect(a.x, closeTo(b.x, 1.0));
    });

    test('never exceeds max speed and brakes to a stop', () {
      final m = ShipMotion(
        x: 0,
        y: 0,
        maxSpeed: 100,
        acceleration: 400,
        turnRate: 2,
      );
      for (var i = 0; i < 120; i++) {
        m.update(1 / 60, desiredHeading: 0, throttle: 1);
      }
      expect(m.speed, lessThanOrEqualTo(100));
      for (var i = 0; i < 120; i++) {
        m.update(1 / 60);
      }
      expect(m.speed, 0);
    });

    test('turns smoothly instead of snapping', () {
      final m = ShipMotion(
        x: 0,
        y: 0,
        maxSpeed: 100,
        acceleration: 100,
        turnRate: 1,
      );
      m.update(0.1, desiredHeading: math.pi, throttle: 1);
      expect(m.heading.abs(), lessThan(0.25));
    });
  });

  group('ShipStats', () {
    test('upgrades change combat statistics', () {
      final ship = shipById('skiff');
      final w = weaponById('basic');
      final base = ShipStats.compute(
        ship: ship,
        shipUpgrades: {},
        weapon: w,
        weaponUpgrades: {},
      );
      final up = ShipStats.compute(
        ship: ship,
        shipUpgrades: {'hull': 2, 'sails': 1, 'gundeck': 1, 'armor': 1},
        weapon: w,
        weaponUpgrades: {'reload': 2, 'damage': 1},
      );
      expect(up.maxHealth, closeTo(base.maxHealth * 1.3, 1e-9));
      expect(up.maxSpeed, greaterThan(base.maxSpeed));
      expect(up.shots, base.shots + 1);
      expect(up.reloadSeconds, lessThan(base.reloadSeconds));
      expect(up.damage, greaterThan(base.damage));
      expect(up.armor, base.armor + 5);
      expect(up.power, greaterThan(base.power));
    });

    test('weapon types differ', () {
      final ship = shipById('skiff');
      ShipStats s(String id) => ShipStats.compute(
        ship: ship,
        shipUpgrades: {},
        weapon: weaponById(id),
        weaponUpgrades: {},
      );
      expect(s('heavy').damage, greaterThan(s('basic').damage));
      expect(s('rapid').reloadSeconds, lessThan(s('basic').reloadSeconds));
      expect(s('double').shots, 2);
      expect(s('explosive').splashRadius, greaterThan(0));
      expect(s('advanced').range, greaterThan(s('basic').range));
    });
  });
}
