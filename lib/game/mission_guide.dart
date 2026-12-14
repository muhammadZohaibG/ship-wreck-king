import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/material.dart' show Icons, IconData;
import 'package:flutter/painting.dart';

import '../art/ship_25d_painter.dart';
import '../data/ocean_graph.dart';
import '../data/regions_data.dart';
import '../services/localization.dart';
import '../models/enemy_definition.dart';
import '../models/mission_definition.dart';
import 'camera3d.dart';
import 'combat/weapon_system.dart';
import 'game_hud_state.dart';
import 'ship_wreck_game.dart';
import 'ships/ship_component.dart';
import 'world/sea_life.dart' show Whale;
import 'world/treasure_component.dart';
import 'world/world_map.dart';

/// What the mission toast says and shows.
class GuideToast {
  const GuideToast(this.title, this.text, this.kind);

  final String title;
  final String text;
  final GuideKind kind;
}

/// Works out where the current mission wants the captain to go. Nothing is
/// shown on its own: tapping the mission card points the golden arrow, pops
/// a toast with the hint and direction, and reads it aloud.
class MissionGuide {
  MissionGuide(this.game);

  final ShipWreckGame game;
  final math.Random _rnd = math.Random();

  /// The point to steer for; null when there is nothing to point at.
  Offset? target;
  GuideKind kind = GuideKind.sail;

  /// The ship being pointed at, so the marker rides along with it.
  ShipComponent? ship;

  /// Seconds the arrow and toast stay up after the mission is tapped.
  static const double showSeconds = 7;

  /// Seconds left before the arrow and marker disappear again.
  double focus = 0;

  /// 1 while showing, easing to 0 over the last second.
  double get visibility => (focus / 1.0).clamp(0.0, 1.0);

  double _timer = 0;
  Offset? _waypoint;
  String _where = '';
  String? _missionId;

  /// Points the way for a few seconds, with the hint and direction spoken.
  void show() {
    final m = game.services.profile.missions.currentMission;
    if (m == null) return;
    _timer = 0.4;
    _pick();
    focus = showSeconds;
    final text = _message(m);
    game.hud.guideToast.value = GuideToast(m.title, text, kind);
    _speak(text);
  }

  void _speak(String text) {
    final s = game.services;
    s.dialogue.clear();
    if (!s.audio.voiceAudible || !s.voice.canSpeak('en')) return;
    s.voice.speak(text, 'en', s.audio.voiceVolume);
  }

  void update(double dt) {
    final id = game.services.profile.missions.currentMission?.id;
    if (id != _missionId) {
      // A new mission: whatever was shown belongs to the old one.
      _missionId = id;
      _waypoint = null;
      focus = 0;
      game.hud.guideToast.value = null;
    }
    if (focus <= 0) return;
    focus -= dt;
    if (focus <= 0) {
      game.hud.guideToast.value = null;
      return;
    }
    final s = ship;
    if (s != null && s.alive) target = Offset(s.motion.x, s.motion.y);
    _timer -= dt;
    if (_timer > 0) return;
    _timer = 0.4;
    _pick();
  }

  /// Hint, then the way to go, in plain words.
  String _message(MissionDefinition m) {
    final p = game.services.profile.missions.progressOf(m);
    final progress = m.target >= 100 ? '' : ' ($p/${m.target})';
    final hint = m.hint.isEmpty ? '' : '\n${m.hint}';
    return '${m.description}$progress $_where$hint';
  }

  void _pick() {
    final m = game.services.profile.missions.currentMission;
    ship = null;
    if (m == null) {
      target = null;
      return;
    }
    final here = m.regionId == game.region.id;
    final sea = L.t(regionById(m.regionId).name);
    switch (m.objective) {
      case MissionObjective.sailDistance:
        _sail('Follow the golden arrow across open water.');
      case MissionObjective.collectTreasure:
        _treasure() ||
            _orGate(
              here,
              sea,
              'No chest in sight. Explore and watch the gold dots.',
            );
      case MissionObjective.purchaseUpgrade:
      case MissionObjective.upgradeShip:
      case MissionObjective.upgradeCannon:
        _harbor('Sail back to your harbour and open the Dockyard.');
      case MissionObjective.destroyAny:
        _enemy() ||
            _orGate(
              here,
              sea,
              'No enemy in sight. Sail on and watch the radar.',
            );
      case MissionObjective.destroyType:
        // Kills count in any sea, so hunt the nearest one of its kind.
        _enemy(type: m.enemyType) ||
            _orGate(
              here,
              sea,
              'None in sight yet. Sail on and watch the radar.',
            );
      case MissionObjective.defendHarbor:
        if (!here) {
          _elsewhere('This defence is in $sea.');
        } else {
          _enemy(nearHarbor: true) ||
              _harbor('Stay near the harbour. Raiders will come.');
        }
      case MissionObjective.defeatBoss:
        if (!here) {
          _elsewhere('The boss is in $sea.');
        } else {
          _enemy(boss: true) ||
              _enemy() ||
              _sail('Sink ships here to bring the boss out.');
        }
      case MissionObjective.discover:
        if (!here) {
          _elsewhere('This search is in $sea.');
        } else {
          switch (m.landmark) {
            case LandmarkKind.volcano:
              final v = game.map.volcano;
              v == null
                  ? _sail('Explore the isles.')
                  : _vague(
                      Offset(v.x, v.y),
                      'The smoking volcano',
                      GuideKind.sail,
                      radius: 1700,
                    );
            case LandmarkKind.whales:
              _whale() || _sail('No whales in sight. Explore the open water.');
            case LandmarkKind.rareTreasure:
              _treasure(rare: true) ||
                  _sail('The rare chest is far out. Keep exploring.');
            case null:
              _sail('Explore the sea.');
          }
        }
      case MissionObjective.reachLevel:
        _enemy() || _sail('Sink enemy ships: they earn experience.');
      case MissionObjective.ownShip:
        _harbor(
          'Sail to a harbour and open the Dockyard to buy a bigger ship.',
        );
      case MissionObjective.meetAlly:
        if (!here) {
          _elsewhere('Your ally is in $sea.');
        } else {
          final a = game.sites.allyPoint;
          a == null
              ? _sail('Your ally is far out. Keep sailing and watch the radar.')
              : _point(a, 'Your ally is', GuideKind.treasure);
        }
      case MissionObjective.captureCaptain:
        if (!here) {
          _elsewhere('The enemy captains sail in $sea.');
        } else {
          _enemy(type: EnemyType.captain) ||
              _sail('No captain in sight. Sail on and watch the radar.');
        }
      case MissionObjective.rescueCaptain:
        if (!here) {
          _elsewhere('The prison ship is in $sea.');
        } else {
          final a = game.sites.allyPoint;
          a == null
              ? _sail(
                  'The prison ship is far out. Keep sailing and watch the radar.',
                )
              : _point(a, 'The captured ship is', GuideKind.treasure);
        }
      case MissionObjective.deliverCargo:
        if (!here) {
          _elsewhere('The delivery is in $sea.');
        } else {
          final t = game.sites.cargoTarget;
          t == null
              ? _sail('The cargo crate will be set out soon. Keep sailing.')
              : _point(
                  t,
                  game.sites.carrying
                      ? (game.sites.checksLeft > 0
                            ? 'The next orange buoy is'
                            : 'The green drop ring is')
                      : 'The cargo crate is',
                  GuideKind.treasure,
                );
        }
      case MissionObjective.lootWrecks:
        _treasure(wrecks: true) ||
            _enemy() ||
            _orGate(
              here,
              sea,
              'Sink enemy ships, then sail over their wrecks.',
            );
      case MissionObjective.race:
        if (!here) {
          _elsewhere('The race is in $sea.');
        } else {
          final goal = game.race.goal;
          goal == null
              ? _sail('The race will begin soon. Keep sailing.')
              : _point(
                  Offset(goal.x, goal.y),
                  'The finish flag is',
                  GuideKind.treasure,
                );
        }
    }
    game.hud.missionGuide.value = kind;
  }

  /// Where [x], [y] lies relative to the bow, in words.
  String _bearing(double x, double y) {
    final p = game.player.motion;
    final dx = x - p.x, dy = y - p.y;
    final rel = Angles.diff(p.heading, math.atan2(dy, dx));
    final a = rel.abs();
    final dist = math.sqrt(dx * dx + dy * dy);
    final side = rel > 0 ? 'right' : 'left';
    final dir = a < 0.35
        ? 'straight ahead'
        : a < 1.2
        ? 'ahead to the $side'
        : a < 1.95
        ? 'to your $side'
        : a < 2.8
        ? 'behind you to the $side'
        : 'right behind you';
    final far = dist < 300
        ? 'very close'
        : dist < 900
        ? 'nearby'
        : 'far away';
    return '$dir, $far';
  }

  /// Nothing to aim at: in the mission's own sea explore it, in another sea
  /// head for the gate that leads there (the hunt is richest there).
  bool _orGate(bool here, String sea, String say) {
    if (here) return _sail(say);
    _elsewhere('Nothing to aim at here. This hunt is best in $sea.');
    return true;
  }

  /// The goal is in another sea: the way there is through the cloud gates.
  /// The arrow points at the gate that leads toward it, and the words say
  /// which edge of the sea to sail to.
  void _elsewhere(String say) {
    kind = GuideKind.sail;
    target = null;
    final m = game.services.profile.missions.currentMission;
    if (m == null) {
      _where = say;
      return;
    }
    final open = game.services.profile.progression.isRegionUnlocked(m.regionId);
    if (!open) {
      _where =
          '$say That sea is still locked: finish the earlier missions first.';
      return;
    }
    final next = nextOceanToward(
      game.region.id,
      m.regionId,
      canEnter: game.services.profile.progression.isRegionUnlocked,
    );
    final gate = next == null ? null : game.map.gateTo(next);
    if (gate == null) {
      _where = '$say Sail through the cloud gates at the edges of the sea.';
      return;
    }
    target = Offset(gate.x, gate.y);
    final sea = L.t(regionById(m.regionId).name);
    final via = next == m.regionId ? '' : ' and on toward $sea';
    _where =
        '$say Sail to the ${gate.side.label.toLowerCase()} edge of the sea, '
        'where the cloud gate to ${L.t(regionById(next!).name)} opens$via. '
        'The gate is ${_bearing(gate.x, gate.y)}.';
    // A sealed gate says so.
    if (!game.isGateOpen(gate)) {
      _where =
          '$say The ${gate.side.label.toLowerCase()} gate is still sealed.';
    }
  }

  bool _harbor(String say) {
    kind = GuideKind.harbor;
    final p = game.player.motion;
    final h = game.map.nearestHarbor(p.x, p.y);
    target = Offset(h.x, h.y);
    _where = '$say The harbour is ${_bearing(target!.dx, target!.dy)}.';
    return true;
  }

  /// Open water a good way off, picked again once reached.
  bool _sail(String say) {
    kind = GuideKind.sail;
    final p = game.player.motion;
    final w = _waypoint;
    if (w == null || (w - Offset(p.x, p.y)).distance < 300) {
      final at = game.map.randomOpenPoint(_rnd, p.x, p.y, 1100, 1600);
      if (at != null) _waypoint = Offset(at.$1, at.$2);
    }
    target = _waypoint;
    _where = target == null
        ? say
        : '$say Open water is ${_bearing(target!.dx, target!.dy)}.';
    return true;
  }

  /// Points at a fixed place and says where it is.
  bool _point(Offset at, String say, GuideKind k) {
    kind = k;
    target = at;
    _where = '$say ${_bearing(at.dx, at.dy)}.';
    return true;
  }

  /// The nearest whale not yet sighted.
  bool _whale() {
    final p = game.player.motion;
    Whale? best;
    var bestD = double.infinity;
    for (final w in game.whales) {
      if (w.spotted) continue;
      final d = (w.x - p.x).abs() + (w.y - p.y).abs();
      if (d < bestD) {
        bestD = d;
        best = w;
      }
    }
    if (best == null) return false;
    return _vague(
      Offset(best.x, best.y),
      'The nearest whale',
      GuideKind.sail,
      radius: 1000,
    );
  }

  /// Hidden things are not pointed at exactly: the arrow shows the middle
  /// of a wide search area that holds them, and the words give only a
  /// compass direction. Once the ship is inside the area, it must look.
  bool _vague(
    Offset real,
    String subject,
    GuideKind k, {
    double radius = 1100,
  }) {
    kind = k;
    final seed =
        (_missionId ?? '').hashCode ^
        (real.dx / 600).floor() * 7919 ^
        (real.dy / 600).floor() * 104729;
    final r = math.Random(seed);
    final ang = r.nextDouble() * math.pi * 2;
    final off = radius * (0.3 + 0.5 * r.nextDouble());
    final centre = real + Offset(math.cos(ang) * off, math.sin(ang) * off);
    final p = game.player.motion;
    final toReal = (real - Offset(p.x, p.y)).distance;
    if (toReal < radius * 0.8) {
      target = null;
      _where =
          '$subject is very close now, but well hidden. Look carefully all around you.';
      return true;
    }
    target = centre;
    final dir = _compass(centre.dx - p.x, centre.dy - p.y);
    _where =
        '$subject is hidden somewhere in the waters to the $dir. Search a wide area.';
    return true;
  }

  /// Compass word for a direction on the chart (north is up the map).
  static String _compass(double dx, double dy) {
    const names = [
      'east',
      'south-east',
      'south',
      'south-west',
      'west',
      'north-west',
      'north',
      'north-east',
    ];
    final i = ((math.atan2(dy, dx) / (math.pi / 4)).round() % 8 + 8) % 8;
    return names[i];
  }

  bool _treasure({bool rare = false, bool wrecks = false}) {
    final p = game.player.motion;
    PickupComponent? best;
    var bestD = double.infinity;
    for (final c in game.pickups) {
      if (c.collected || c.kind == PickupKind.barrel) continue;
      if (rare && !c.rare) continue;
      if (wrecks && c.kind != PickupKind.wreck) continue;
      final d = (c.position.x - p.x).abs() + (c.position.y - p.y).abs();
      if (d < bestD) {
        bestD = d;
        best = c;
      }
    }
    if (best == null) return false;
    final at = Offset(best.position.x, best.position.y);
    // Floating wreck loot is easy to see; chests are hidden.
    if (wrecks) {
      kind = GuideKind.treasure;
      target = at;
      _where = 'The nearest wreck is ${_bearing(at.dx, at.dy)}.';
      return true;
    }
    return _vague(
      at,
      rare ? 'The rare chest' : 'The nearest chest',
      GuideKind.treasure,
      radius: rare ? 1500 : 1000,
    );
  }

  /// The nearest enemy to hunt (of [type], near the harbour, or the boss).
  bool _enemy({EnemyType? type, bool nearHarbor = false, bool boss = false}) {
    final p = game.player.motion;
    ShipComponent? best;
    var bestD = double.infinity;
    for (final e in game.npcs) {
      if (!e.alive || e.isAlly) continue;
      if (boss && !e.isBoss) continue;
      if (type != null && e.def.type != type) continue;
      if (nearHarbor &&
          game.map.distanceToPort(e.motion.x, e.motion.y) >
              WorldMap.harborDefenseRange) {
        continue;
      }
      final dx = e.motion.x - p.x, dy = e.motion.y - p.y;
      final d = dx * dx + dy * dy;
      if (d < bestD) {
        bestD = d;
        best = e;
      }
    }
    if (best == null) return false;
    kind = boss ? GuideKind.boss : GuideKind.enemy;
    ship = best;
    target = Offset(best.motion.x, best.motion.y);
    final what = boss ? 'The boss' : 'The nearest target';
    _where = '$what is ${_bearing(target!.dx, target!.dy)}.';
    return true;
  }
}

/// Golden chevrons on the water around the player's ship, flowing toward
/// the mission target.
class GuideArrow extends Component with HasGameReference<ShipWreckGame> {
  GuideArrow() : super(priority: 4);

  double _t = 0;
  final Paint _fill = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void update(double dt) => _t += dt;

  @override
  void render(Canvas canvas) {
    final g = game.guide;
    final t = g.target;
    final vis = g.visibility;
    if (t == null || vis <= 0 || !game.player.alive) return;
    final p = game.player.motion;
    final dx = t.dx - p.x, dy = t.dy - p.y;
    final dist = math.sqrt(dx * dx + dy * dy);
    // Close enough: the marker over the target takes over.
    if (dist < 260) return;
    const big = 1.3;
    final r0 = game.player.radius * 1.5 + 34;
    // A goal behind the ship would be drawn under the controls: point out
    // to the side instead, which reads as "turn this way".
    final ahead = math.atan2(Camera3D.upY, Camera3D.upX);
    var rel = math.atan2(dy, dx) - ahead;
    rel = math.atan2(math.sin(rel), math.cos(rel));
    if (rel.abs() > 1.7) rel = 1.7 * rel.sign;
    canvas.save();
    canvas.translate(p.x, p.y);
    canvas.rotate(ahead + rel);
    for (var i = 0; i < 3; i++) {
      final ph = (_t * 0.9 + i / 3) % 1.0;
      final x = r0 + ph * 110 * big;
      final a = math.sin(ph * math.pi) * vis;
      final w = 20.0 * big, h = 24.0 * big;
      final path = Path()
        ..moveTo(x - w, -h)
        ..lineTo(x, 0)
        ..lineTo(x - w, h);
      _fill
        ..strokeWidth = 13 * big
        ..color = Color.fromRGBO(40, 22, 0, 0.45 * a);
      canvas.drawPath(path.shift(const Offset(2, 3)), _fill);
      _fill
        ..strokeWidth = 9 * big
        ..color = Color.fromRGBO(255, 205, 60, 0.95 * a);
      canvas.drawPath(path, _fill);
    }
    canvas.restore();
  }
}

/// A bouncing golden pin standing over the mission target, with a picture
/// of what to do there.
class GuideMarker extends Component with HasGameReference<ShipWreckGame> {
  GuideMarker() : super(priority: 515);

  double _t = 0;
  final Paint _p = Paint()..isAntiAlias = true;
  final Map<GuideKind, TextPainter> _icons = {};

  static IconData _icon(GuideKind k) => switch (k) {
    GuideKind.sail => Icons.sailing_rounded,
    GuideKind.enemy => Icons.gps_fixed_rounded,
    GuideKind.treasure => Icons.diamond_rounded,
    GuideKind.harbor => Icons.anchor_rounded,
    GuideKind.boss => Icons.whatshot_rounded,
  };

  TextPainter _painter(GuideKind k) => _icons.putIfAbsent(k, () {
    final icon = _icon(k);
    return TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: 30,
          color: const Color(0xFF3A2400),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  });

  @override
  void update(double dt) => _t += dt;

  @override
  void render(Canvas canvas) {
    final g = game.guide;
    final t = g.target;
    final vis = g.visibility;
    if (t == null || vis <= 0 || !game.player.alive) return;
    if (!game.isOnScreen(t.dx, t.dy, 120)) return;
    // Far things shrink with perspective; keep the pin readable.
    final v = Camera3D.toView(t.dx - game.focus.x, t.dy - game.focus.y);
    final grow = Camera3D.w(v.dy).clamp(1.0, 1.7);
    final s = g.ship;
    final lift = s != null ? View25.topHeight(s.style) * s.drawScale + 30 : 40;
    final bob = math.sin(_t * 4) * 8;
    canvas.save();
    canvas.translate(t.dx, t.dy);
    Camera3D.standUp(canvas);
    canvas.scale(grow * 0.85 * vis);
    canvas.translate(0, -lift / grow - bob);
    // Glow, pin point and badge.
    _p.color = const Color(0x55FFD54F);
    canvas.drawCircle(const Offset(0, -34), 34, _p);
    final pin = Path()
      ..moveTo(-14, -20)
      ..lineTo(0, 4)
      ..lineTo(14, -20)
      ..close();
    _p.color = const Color(0xFFFFC233);
    canvas.drawPath(pin, _p);
    _p.color = const Color(0xFF6B4300);
    canvas.drawCircle(const Offset(0, -36), 25, _p);
    _p.color = const Color(0xFFFFD54F);
    canvas.drawCircle(const Offset(0, -36), 22, _p);
    final ip = _painter(g.kind);
    ip.paint(canvas, Offset(-ip.width / 2, -36 - ip.height / 2));
    canvas.restore();
  }
}
