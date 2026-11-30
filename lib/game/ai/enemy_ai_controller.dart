import 'dart:math' as math;

import '../../models/enemy_definition.dart';
import '../combat/weapon_system.dart';
import '../world/world_map.dart';
import 'enemy_state.dart';

/// Per-frame sensor data handed to the AI.
class AiInput {
  double x = 0, y = 0, heading = 0, speed = 0, hpFraction = 1;

  /// A hostile ship to fight (the player or any other ship).
  bool hasTarget = true;
  double tx = 0, ty = 0, tvx = 0, tvy = 0;
  bool weaponReady = false;

  /// Group members without a target keep formation on this point.
  bool follow = false;
  double fx = 0, fy = 0;
}

/// Steering and firing decision produced by the AI.
class AiOutput {
  double? desiredHeading;
  double throttle = 0;
  bool wantsFire = false;
  double aimAngle = 0;
}

/// State machine driving an enemy ship.
///
/// Patrol: wander near home. Chase: close in on a detected target. Attack:
/// hold firing range and line up guns according to [GunLayout]. Retreat:
/// break off when badly damaged (once), then return to the fight.
/// Destroyed: no output.
class EnemyAiController {
  EnemyAiController({
    required this.def,
    required this.homeX,
    required this.homeY,
    required this.map,
    math.Random? random,
    this.aggressive = false,
    double? patrolRadius,
  }) : patrolRadius = patrolRadius ?? (aggressive ? 260 : 420),
       _rnd = random ?? math.Random(),
       _orbitDir = (random ?? math.Random()).nextBool() ? 1.0 : -1.0;

  final EnemyDefinition def;
  double homeX;
  double homeY;
  final WorldMap map;
  final math.Random _rnd;

  /// Harbour attackers head for home and engage from further away.
  final bool aggressive;

  /// How far from home the ship wanders while patrolling.
  double patrolRadius;

  EnemyState state = EnemyState.patrol;
  final AiOutput _out = AiOutput();

  double? _wx, _wy;
  double _stateTime = 0;
  double _orbitDir;
  double _orbitSwitch = 0;
  bool _retreated = false;
  double _stuckTimer = 0;
  double _lastX = double.nan, _lastY = double.nan;
  double _repositionTime = 0;
  double _repoHeading = 0;
  bool _breakingOff = false;

  /// Set true on the frame the AI first notices a target.
  bool justSpotted = false;

  double get detectRadius => def.detectionRadius * (aggressive ? 1.4 : 1.0);
  double get preferredRange =>
      def.range * (def.gunLayout == GunLayout.forward ? 0.62 : 0.75);

  void _setState(EnemyState s) {
    if (state == s) return;
    state = s;
    _stateTime = 0;
  }

  void markDestroyed() => _setState(EnemyState.destroyed);

  AiOutput update(double dt, AiInput i) {
    _out
      ..desiredHeading = null
      ..throttle = 0
      ..wantsFire = false;
    justSpotted = false;
    if (state == EnemyState.destroyed) return _out;
    _stateTime += dt;

    final dx = i.tx - i.x, dy = i.ty - i.y;
    final dist = math.sqrt(dx * dx + dy * dy);
    final toPlayer = math.atan2(dy, dx);

    // ---- transitions
    switch (state) {
      case EnemyState.patrol:
        if (i.hasTarget && dist < detectRadius) {
          justSpotted = true;
          _setState(EnemyState.chase);
        }
      case EnemyState.chase:
        if (!i.hasTarget || dist > detectRadius * 1.8) {
          _setState(EnemyState.patrol);
        } else if (dist < def.range * 0.95) {
          _setState(EnemyState.attack);
        }
      case EnemyState.attack:
        if (!i.hasTarget || dist > detectRadius * 1.8) {
          _setState(EnemyState.patrol);
        } else if (def.canRetreat && !_retreated && i.hpFraction < 0.25) {
          _retreated = true;
          _setState(EnemyState.retreat);
        } else if (dist > def.range * 1.3) {
          _setState(EnemyState.chase);
        }
      case EnemyState.retreat:
        if (!i.hasTarget) {
          _setState(EnemyState.patrol);
        } else if (_stateTime > 3.5) {
          _setState(EnemyState.chase);
        }
      case EnemyState.destroyed:
        break;
    }

    // ---- behaviour
    switch (state) {
      case EnemyState.patrol:
        _patrol(i);
      case EnemyState.chase:
        _out
          ..desiredHeading = toPlayer
          ..throttle = 1;
      case EnemyState.attack:
        _attack(dt, i, dist, toPlayer);
      case EnemyState.retreat:
        _out
          ..desiredHeading = toPlayer + math.pi
          ..throttle = 1;
      case EnemyState.destroyed:
        return _out;
    }

    _avoidObstacles(i);
    _unstick(dt, i);
    return _out;
  }

  void _patrol(AiInput i) {
    if (i.follow) {
      // Keep station on the group leader.
      final d = _dist(i.x, i.y, i.fx, i.fy);
      _out
        ..desiredHeading = math.atan2(i.fy - i.y, i.fx - i.x)
        ..throttle = d > 150
            ? 0.85
            : d > 55
            ? 0.5
            : 0.15;
      return;
    }
    final wx = _wx, wy = _wy;
    if (wx == null ||
        wy == null ||
        _dist(i.x, i.y, wx, wy) < 60 ||
        _stateTime > 14) {
      final p = map.randomOpenPoint(_rnd, homeX, homeY, 80, patrolRadius);
      _wx = p?.$1 ?? homeX;
      _wy = p?.$2 ?? homeY;
      _stateTime = 0;
    }
    _out
      ..desiredHeading = math.atan2(_wy! - i.y, _wx! - i.x)
      ..throttle = aggressive ? 0.75 : 0.45;
  }

  void _attack(double dt, AiInput i, double dist, double toPlayer) {
    final lead = Angles.leadAngle(
      sx: i.x,
      sy: i.y,
      tx: i.tx,
      ty: i.ty,
      tvx: i.tvx,
      tvy: i.tvy,
      speed: def.projectileSpeed,
    );
    // Gunners only partly predict the target's course, so changing course
    // after they fire makes the shot miss.
    _out.aimAngle = toPlayer + Angles.diff(toPlayer, lead) * leadFactor;
    final pref = preferredRange;
    final radial = ((dist - pref) / pref).clamp(-1.0, 1.0);
    _orbitSwitch -= dt;

    switch (def.gunLayout) {
      case GunLayout.forward:
        // Strafing runs: close in nose-first, break away when too close.
        if (_breakingOff) {
          _out
            ..desiredHeading = toPlayer + _orbitDir * 1.9
            ..throttle = 1;
          if (dist > pref * 1.1) _breakingOff = false;
        } else {
          _out
            ..desiredHeading = toPlayer
            ..throttle = dist > pref ? 0.9 : 0.35;
          if (dist < pref * 0.45) {
            _breakingOff = true;
            _orbitDir = _rnd.nextBool() ? 1.0 : -1.0;
          }
        }
        final misalign = Angles.diff(i.heading, lead).abs();
        _out.wantsFire = misalign < 0.3 && dist < def.range;
      case GunLayout.broadside:
        // Circle the target to present a broadside.
        final tangent = toPlayer + _orbitDir * (math.pi / 2 - radial * 0.6);
        _out
          ..desiredHeading = tangent
          ..throttle = 0.65;
        final side = Angles.diff(i.heading, lead).abs();
        _out.wantsFire = (side - math.pi / 2).abs() < 0.3 && dist < def.range;
      case GunLayout.swivel:
        // Orbit at range, switching direction to be harder to hit.
        if (_orbitSwitch <= 0) {
          _orbitSwitch = 3 + _rnd.nextDouble() * 3;
          _orbitDir = -_orbitDir;
        }
        final tangent = toPlayer + _orbitDir * (math.pi / 2 - radial * 0.9);
        _out
          ..desiredHeading = tangent
          ..throttle = 0.85;
        _out.wantsFire = dist < def.range;
    }
    if (_out.wantsFire && !map.lineOfSight(i.x, i.y, i.tx, i.ty)) {
      _out.wantsFire = false;
    }
  }

  void _avoidObstacles(AiInput i) {
    final h = _out.desiredHeading;
    if (h == null) return;
    const look = 130.0;
    for (final probe in [0.0, 0.35, -0.35]) {
      final a = h + probe;
      final ax = i.x + math.cos(a) * look, ay = i.y + math.sin(a) * look;
      final o = map.obstacleAt(ax, ay, 45);
      if (o != null) {
        // Turn away from the island centre.
        final cross = math.cos(h) * (o.y - i.y) - math.sin(h) * (o.x - i.x);
        // Dead ahead (cross == 0): pick the current orbit side.
        final side = cross == 0 ? _orbitDir : cross.sign;
        _out.desiredHeading = h - side * 0.95;
        return;
      }
      if (!map.inBounds(ax, ay, 60)) {
        _out.desiredHeading = math.atan2(
          map.size / 2 - i.y,
          map.size / 2 - i.x,
        );
        return;
      }
    }
  }

  void _unstick(double dt, AiInput i) {
    if (_repositionTime > 0) {
      _repositionTime -= dt;
      _out
        ..desiredHeading = _repoHeading
        ..throttle = 0.8;
      return;
    }
    if (_lastX.isNaN) {
      _lastX = i.x;
      _lastY = i.y;
    }
    _stuckTimer += dt;
    if (_stuckTimer >= 1.2) {
      final moved = _dist(i.x, i.y, _lastX, _lastY);
      if (_out.throttle > 0.3 && moved < 18) {
        // Blocked: back off sideways for a moment.
        _repositionTime = 1.5;
        _repoHeading =
            i.heading + (math.pi * 0.6) * (_rnd.nextBool() ? 1.0 : -1.0);
        _wx = null;
      }
      _stuckTimer = 0;
      _lastX = i.x;
      _lastY = i.y;
    }
  }

  /// How much of the target's movement gunners anticipate (0 = none).
  static const double leadFactor = 0.5;

  bool get isRepositioning => _repositionTime > 0;

  static double _dist(double ax, double ay, double bx, double by) =>
      math.sqrt((ax - bx) * (ax - bx) + (ay - by) * (ay - by));
}
