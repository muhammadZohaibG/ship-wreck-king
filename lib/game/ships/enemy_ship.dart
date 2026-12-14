import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import '../../art/ship_25d_painter.dart';
import '../../data/factions_data.dart';
import '../../models/enemy_definition.dart';
import '../../models/faction.dart';
import '../../models/ship_definition.dart';
import '../../models/weapon_definition.dart';
import '../../services/audio_manager.dart';
import '../ai/enemy_ai_controller.dart';
import '../ai/enemy_state.dart';
import '../combat/cannon_projectile.dart';
import '../combat/damage_system.dart';
import '../combat/weapon_system.dart';
import '../world/world_map.dart';
import 'player_ship.dart';
import 'ship_component.dart';
import 'ship_controller.dart';

/// Ships that sail together: the first living member leads, the others
/// keep formation behind it and join every fight one of them is in.
class Squad {
  Squad(this.id, this.faction, {this.zone, required this.size});

  final int id;
  final Faction faction;

  /// Home waters; null for ships that roam.
  final Territory? zone;

  /// How many ships the squad keeps at sea.
  final int size;
  final List<EnemyShip> members = [];

  /// Seconds until a lost member is replaced.
  double respawn = 0;

  /// Harbour raiders: they sail for the player's port.
  bool raid = false;

  Iterable<EnemyShip> get alive => members.where((m) => m.alive);

  EnemyShip? get leader {
    for (final m in members) {
      if (m.alive) return m;
    }
    return null;
  }
}

/// Every computer-controlled ship: pirates, allies, rogues, dreadnoughts
/// and bosses. Each picks the nearest ship it is hostile to as its target,
/// so ships of different flags fight each other as well as the player.
class EnemyShip extends ShipComponent {
  EnemyShip({
    required this.def,
    required this.ai,
    required double x,
    required double y,
    required double difficulty,
    required super.uid,
    double heading = 0,
    Faction? faction,
    this.squad,
    this.leash,
  }) : damage = def.damage * difficulty,
       cannon = WeaponCooldown(def.reloadSeconds),
       ammo = def.effect.isNone
           ? (kFactionAmmo[faction] ?? ShotEffect.none)
           : def.effect,
       super(
         faction: faction ?? (def.isBoss ? Faction.boss : Faction.rogue),
         style: _paint(def, faction),
         motion: ShipMotion(
           x: x,
           y: y,
           heading: heading,
           maxSpeed: def.speed,
           acceleration: def.acceleration,
           turnRate: def.turnRate,
         ),
         health: HealthState(max: def.health * difficulty, armor: def.armor),
       );

  final EnemyDefinition def;
  final EnemyAiController ai;
  final double damage;
  final WeaponCooldown cannon;

  /// Fire or chain shot loaded by this ship's gunners.
  final ShotEffect ammo;
  final Squad? squad;

  /// Home waters the ship will not chase intruders far out of.
  final Territory? leash;
  final AiInput _in = AiInput();
  final math.Random _rnd = math.Random();

  /// The ship being fought, re-chosen a few times a second.
  ShipComponent? target;
  double _scan = 0;

  /// A ship that attacked us (or our squad): hunted even out of home waters.
  int aggroUid = 0;
  double aggroTime = 0;
  final Map<int, int> _friendlyHits = {};

  /// Hits an ally takes from a friendly ship before it turns on that ship.
  static const int patience = 3;

  /// Seconds spent far from the player (used to recycle stragglers).
  double farTime = 0;

  // Boss state.
  bool enraged = false;
  int _pattern = 0;
  double _patternTime = 0;
  double _patternShot = 0;

  bool get isBoss => def.isBoss;
  bool get isAlly => !game.hostile(this, game.player);

  static ShipStyle _paint(EnemyDefinition def, Faction? f) => switch (f) {
    Faction.crimson => def.style.recolor(
      sailTrim: const Color(0xFFE53935),
      flag: const Color(0xFFE53935),
    ),
    Faction.blackTide => def.style.recolor(
      sail: const Color(0xFF2A2233),
      sailTrim: const Color(0xFF9575CD),
      flag: const Color(0xFF9575CD),
    ),
    Faction.rogue => def.style.recolor(flag: const Color(0xFFB0BEC5)),
    _ => def.style,
  };

  @override
  void controlUpdate(double dt) {
    cannon.update(dt);
    if (aggroTime > 0) aggroTime -= dt;
    _scan -= dt;
    if (_scan <= 0) {
      _scan = 0.3 + _rnd.nextDouble() * 0.1;
      target = _pickTarget();
    }
    var t = target;
    if (t != null && (!t.alive || t.isRemoved)) t = target = null;
    _in
      ..x = motion.x
      ..y = motion.y
      ..heading = motion.heading
      ..speed = motion.speed
      ..hpFraction = health.fraction
      ..hasTarget = t != null
      ..weaponReady = cannon.ready
      ..follow = false;
    if (t != null) {
      _in
        ..tx = t.motion.x
        ..ty = t.motion.y
        ..tvx = t.motion.vx
        ..tvy = t.motion.vy;
    } else {
      _formation();
    }
    final out = ai.update(dt, _in);
    // Sailors know to keep out of whirlpools.
    for (final w in game.whirlpools) {
      if (!w.active) continue;
      final dx = motion.x - w.x, dy = motion.y - w.y;
      if (dx * dx + dy * dy < math.pow(w.size * 1.4, 2)) {
        out
          ..desiredHeading = math.atan2(dy, dx) + 0.4
          ..throttle = 1;
        break;
      }
    }
    final speedScale = enraged ? 1.2 : 1.0;
    motion.maxSpeed = def.speed * speedScale * sailFactor;
    motion.update(
      dt,
      desiredHeading: out.desiredHeading,
      throttle: out.throttle,
    );
    if (ai.justSpotted && t is PlayerShip) game.onEnemySpotted(this);

    if (isBoss) {
      if (t != null) _bossCombat(dt, out, t);
      if (!enraged && health.fraction < 0.5) {
        enraged = true;
        cannon.reloadSeconds = def.reloadSeconds * 0.7;
        game.onBossEnraged(this);
      }
    } else if (out.wantsFire &&
        cannon.ready &&
        !_friendInLine(out.aimAngle, t) &&
        cannon.tryFire()) {
      _volley(out.aimAngle);
    }
  }

  /// Nearest hostile ship we can see. The current target and anyone who
  /// attacked us are kept from further away; pirates single out the player.
  ShipComponent? _pickTarget() {
    final zone = leash;
    // Strayed too far from home with nobody to avenge: sail back.
    if (zone != null &&
        aggroTime <= 0 &&
        !zone.contains(motion.x, motion.y, 1.7)) {
      return null;
    }
    final detect = ai.detectRadius;
    ShipComponent? best;
    var bestScore = double.infinity;
    for (final s in game.allShips) {
      if (identical(s, this) || !s.alive || s.invulnerable > 0) continue;
      if (!game.hostile(this, s)) continue;
      final dx = s.motion.x - motion.x, dy = s.motion.y - motion.y;
      final d = math.sqrt(dx * dx + dy * dy);
      final avenging = aggroTime > 0 && s.uid == aggroUid;
      final current = identical(s, target);
      final reach = avenging
          ? detect * 1.8
          : current
          ? detect * 1.6
          : detect;
      if (d > reach) continue;
      if (zone != null &&
          !avenging &&
          !zone.contains(s.motion.x, s.motion.y, 1.35)) {
        continue;
      }
      var score = d;
      if (s is PlayerShip) score *= faction == Faction.boss ? 0.4 : 0.85;
      if (avenging) score *= 0.5;
      if (current) score *= 0.8;
      if (score < bestScore) {
        bestScore = score;
        best = s;
      }
    }
    return best;
  }

  /// Followers keep station behind the squad leader.
  void _formation() {
    final sq = squad;
    if (sq == null) return;
    final lead = sq.leader;
    if (lead == null || identical(lead, this)) return;
    final k = sq.alive.toList().indexOf(this);
    if (k <= 0) return;
    final row = (k + 1) ~/ 2;
    final side = k.isOdd ? 1.0 : -1.0;
    final back = -75.0 * row, across = 60.0 * side;
    final h = lead.motion.heading;
    _in
      ..follow = true
      ..fx = lead.motion.x + math.cos(h) * back - math.sin(h) * across
      ..fy = lead.motion.y + math.sin(h) * back + math.cos(h) * across;
  }

  /// Gunners hold fire while a friendly ship sits between them and the
  /// target (a ball hits the first ship in its path).
  bool _friendInLine(double aim, ShipComponent? t) {
    if (t == null) return false;
    final td = math.sqrt(
      math.pow(t.motion.x - motion.x, 2) + math.pow(t.motion.y - motion.y, 2),
    );
    for (final s in game.allShips) {
      if (identical(s, this) || identical(s, t) || !s.alive) continue;
      if (game.hostile(this, s)) continue;
      final dx = s.motion.x - motion.x, dy = s.motion.y - motion.y;
      final d = math.sqrt(dx * dx + dy * dy);
      if (d > td || d < 1) continue;
      final off = Angles.diff(aim, math.atan2(dy, dx)).abs();
      if (off < math.atan2(s.radius * 1.2, d)) return true;
    }
    return false;
  }

  @override
  void onDamaged(DamageResult r, int attacker) {
    if (attacker == 0 || attacker == uid) return;
    final player = game.player;
    if (attacker == player.uid) damagedByPlayer = true;
    final src = game.shipByUid(attacker);
    if (src == null) return;
    if (!game.hostile(this, src)) {
      // Friendly fire. Gangs shrug it off; an ally hit again and again by
      // the same ship turns on it.
      if (faction != Faction.guard) return;
      final n = (_friendlyHits[attacker] ?? 0) + 1;
      _friendlyHits[attacker] = n;
      if (n < patience) return;
      grudges.add(attacker);
      if (identical(src, player)) game.onAllyTurned(this);
    }
    _avenge(attacker);
    final sq = squad;
    if (sq == null) return;
    for (final m in sq.alive) {
      if (identical(m, this)) continue;
      final dx = m.motion.x - motion.x, dy = m.motion.y - motion.y;
      // Only squadmates close by join in; the rest keep their patrol.
      if (dx * dx + dy * dy < 650 * 650) {
        if (!game.hostile(m, src)) m.grudges.add(attacker);
        m._avenge(attacker);
      }
    }
  }

  void _avenge(int attacker) {
    aggroUid = attacker;
    aggroTime = 9;
    _scan = 0;
  }

  late final List<CannonSpot> _baseSpots = _layoutSpots();

  List<CannonSpot> _layoutSpots() {
    final L = style.length, B = style.beam;
    final per = math.max(1, math.min(def.shots, 4));
    List<CannonSpot> side(double y, double dir) => [
      for (var k = 0; k < per; k++)
        CannonSpot((k - (per - 1) / 2) * L * 0.22, y, dir),
    ];
    return switch (def.gunLayout) {
      GunLayout.forward => [
        for (var k = 0; k < math.min(def.shots, 2); k++)
          CannonSpot(L * 0.36, def.shots == 1 ? 0 : (k - 0.5) * B * 0.45, 0),
      ],
      GunLayout.broadside => [
        ...side(B * 0.3, math.pi / 2),
        ...side(-B * 0.3, -math.pi / 2),
      ],
      GunLayout.swivel => [
        CannonSpot(L * 0.3, 0, 0),
        if (isBoss) ...[
          ...side(B * 0.3, math.pi / 2),
          ...side(-B * 0.3, -math.pi / 2),
        ],
      ],
    };
  }

  @override
  List<CannonSpot> get cannonSpots => [
    for (final g in _baseSpots)
      CannonSpot(
        g.x,
        g.y,
        g.dir,
        flash:
            gunFlash[g.dir == 0
                ? Mount.front
                : g.dir > 0
                ? Mount.right
                : Mount.left] ??
            0,
      ),
  ];

  @override
  Color get captainCoat => switch (faction) {
    Faction.guard => const Color(0xFF1F4E8C),
    Faction.crimson => const Color(0xFF8E1B1B),
    Faction.blackTide => const Color(0xFF2E2440),
    Faction.titan => const Color(0xFF3A3F45),
    Faction.boss => const Color(0xFF111111),
    _ => const Color(0xFF4A4038),
  };

  void _volley(double aim) {
    final inaccuracy = def.type == EnemyType.scout ? 0.12 : 0.06;
    switch (def.gunLayout) {
      case GunLayout.broadside:
        // Fire from the side facing the target.
        final side = Angles.diff(motion.heading, aim) > 0 ? 1.0 : -1.0;
        flashGuns(side > 0 ? Mount.right : Mount.left);
        final perp = motion.heading + side * math.pi / 2;
        for (var k = 0; k < def.shots; k++) {
          final along = (k - (def.shots - 1) / 2) * style.length * 0.22;
          final ox =
              motion.x +
              math.cos(motion.heading) * along +
              math.cos(perp) * style.beam * 0.72;
          final oy =
              motion.y +
              math.sin(motion.heading) * along +
              math.sin(perp) * style.beam * 0.72;
          // Broadside guns fire straight out of the hull.
          _shoot(ox, oy, perp + _jitter(inaccuracy));
        }
      case GunLayout.forward:
        flashGuns(Mount.front);
        // Bow guns fire along the bow, with only a little swivel.
        final bow =
            motion.heading +
            Angles.diff(motion.heading, aim).clamp(-0.15, 0.15);
        for (final (off, _) in VolleyPattern.build(def.shots, 0.12)) {
          _shoot(
            motion.x + math.cos(bow) * style.length * 0.45,
            motion.y + math.sin(bow) * style.length * 0.45,
            bow + off + _jitter(inaccuracy),
          );
        }
      case GunLayout.swivel:
        flashGuns(Mount.front);
        final pattern = VolleyPattern.build(
          def.shots,
          def.shots > 1 ? 0.12 : 0,
        );
        for (final (off, _) in pattern) {
          final ox = motion.x + math.cos(aim) * style.length * 0.45;
          final oy = motion.y + math.sin(aim) * style.length * 0.45;
          _shoot(ox, oy, aim + off + _jitter(inaccuracy));
        }
    }
    game.playSfxAt(
      def.type == EnemyType.heavy || def.type == EnemyType.titan
          ? Sfx.cannonHeavy
          : Sfx.cannonFire,
      motion.x,
      motion.y,
      volume: 0.45,
    );
  }

  double _jitter(double a) => (_rnd.nextDouble() - 0.5) * 2 * a;

  void _shoot(double x, double y, double angle) {
    game.projectiles.spawn(
      x: x,
      y: y,
      angle: angle,
      speed: def.projectileSpeed,
      damage: damage,
      range: def.range * 1.1,
      team: ProjectilePool.teamEnemy,
      owner: uid,
      effect: ammo,
    );
    if (visible) game.fx.muzzle(x, y, angle);
  }

  /// Boss cycles three attack patterns; faster and denser when enraged.
  void _bossCombat(double dt, AiOutput out, ShipComponent t) {
    if (ai.state != EnemyState.attack && ai.state != EnemyState.chase) return;
    final dist = math.sqrt(
      math.pow(t.motion.x - motion.x, 2) + math.pow(t.motion.y - motion.y, 2),
    );
    if (dist > def.range * 1.25) return;
    _patternTime += dt;
    _patternShot -= dt;
    if (_patternTime > 6) {
      _patternTime = 0;
      _pattern = (_pattern + 1) % 3;
    }
    final rate = enraged ? 0.7 : 1.0;
    final toTarget = math.atan2(t.motion.y - motion.y, t.motion.x - motion.x);
    switch (_pattern) {
      case 0: // Aimed fan.
        if (_patternShot <= 0) {
          flashGuns(Mount.front);
          _patternShot = def.reloadSeconds * rate;
          for (final (off, _) in VolleyPattern.build(enraged ? 5 : 3, 0.16)) {
            _shoot(
              motion.x + math.cos(out.aimAngle) * style.length * 0.45,
              motion.y + math.sin(out.aimAngle) * style.length * 0.45,
              out.aimAngle + off,
            );
          }
          game.playSfxAt(Sfx.cannonHeavy, motion.x, motion.y, volume: 0.6);
        }
      case 1: // Radial ring.
        if (_patternShot <= 0) {
          _patternShot = 2.3 * rate;
          final n = enraged ? 16 : 12;
          final spin = _patternTime;
          for (var i = 0; i < n; i++) {
            final a = spin + i / n * math.pi * 2;
            _shoot(
              motion.x + math.cos(a) * radius,
              motion.y + math.sin(a) * radius,
              a,
            );
          }
          game.playSfxAt(Sfx.explosion, motion.x, motion.y, volume: 0.5);
        }
      default: // Double broadside.
        if (_patternShot <= 0) {
          flashGuns(Mount.left);
          flashGuns(Mount.right);
          _patternShot = 1.6 * rate;
          for (final side in [-1.0, 1.0]) {
            final perp = motion.heading + side * math.pi / 2;
            for (var k = 0; k < 4; k++) {
              final along = (k - 1.5) * style.length * 0.22;
              _shoot(
                motion.x +
                    math.cos(motion.heading) * along +
                    math.cos(perp) * style.beam * 0.5,
                motion.y +
                    math.sin(motion.heading) * along +
                    math.sin(perp) * style.beam * 0.5,
                perp + _jitter(0.05),
              );
            }
          }
          // Keep one shot aimed so standing still is never safe.
          _shoot(motion.x, motion.y, toTarget);
          game.playSfxAt(Sfx.cannonHeavy, motion.x, motion.y, volume: 0.6);
        }
    }
  }

  @override
  void onKilled() {
    ai.markDestroyed();
    game.onShipSunk(this);
  }

  /// Rough fighting strength shown on the ship's tag.
  late final int level =
      switch (def.type) {
        EnemyType.scout => 1,
        EnemyType.raider => 2,
        EnemyType.guard => 3,
        EnemyType.heavy => 4,
        EnemyType.elite => 5,
        EnemyType.titan => 9,
        EnemyType.monster => 6,
        EnemyType.shark => 3,
        EnemyType.dragon => 14,
        EnemyType.fortress => 8,
        EnemyType.captain => 6,
        EnemyType.boss => 10,
      } +
      game.region.index * 2;

  late final TextPainter _name = TextPainter(
    text: TextSpan(
      text: def.name,
      style: const TextStyle(
        fontFamily: 'Lilita',
        fontSize: 11,
        color: Color(0xFFF5F8FC),
        shadows: [Shadow(color: Color(0xFF000000), blurRadius: 3)],
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  late final TextPainter _lvl = TextPainter(
    text: TextSpan(
      text: '$level',
      style: const TextStyle(
        fontFamily: 'Lilita',
        fontSize: 11,
        color: Color(0xFFFFFFFF),
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  final Paint _tag = Paint();

  /// Name tag above the masts: level badge in the flag's colour, the ship's
  /// name and a health bar (red for foes, blue for allies).
  @override
  void renderOverlay(Canvas canvas) {
    if (!alive || isBoss) return;
    final friendly = isAlly;
    final barW = math.max(54.0, _name.width + 6);
    final top = -style.length * 0.62 - 10;
    const badgeR = 9.0;
    final left = -(barW + badgeR * 2 + 4) / 2;
    // Badge.
    final bc = Offset(left + badgeR, top + 6);
    _tag.color = const Color(0xCC071827);
    canvas.drawCircle(bc, badgeR + 1.5, _tag);
    _tag.color = factionDef(faction).color;
    canvas.drawCircle(bc, badgeR, _tag);
    _lvl.paint(canvas, bc - Offset(_lvl.width / 2, _lvl.height / 2));
    // Name.
    final x0 = left + badgeR * 2 + 4;
    _name.paint(canvas, Offset(x0, top - 5));
    // Health bar.
    final by = top + 9;
    _tag.color = const Color(0xCC071827);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x0 - 1, by - 1, barW + 2, 6),
        const Radius.circular(3),
      ),
      _tag,
    );
    final f = health.fraction;
    _tag.color = friendly
        ? const Color(0xFF42A5F5)
        : f > 0.5
        ? const Color(0xFFFF5A4E)
        : const Color(0xFFD50000);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x0, by, barW * f, 4),
        const Radius.circular(2),
      ),
      _tag,
    );
  }
}
