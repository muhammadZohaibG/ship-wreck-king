import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../art/ship_25d_painter.dart' show SceneLight;
import '../models/region_definition.dart';
import 'game_hud_state.dart';
import 'ship_wreck_game.dart';

/// What the sky is doing over the whole sea.
enum Sky { clear, cloudy, rain }

/// A part of the sea where storms like to form. Storms come there, rage for
/// a while and go; the area then rests before the next one.
class StormArea {
  StormArea(this.x, this.y, this.cooldown);

  final double x, y;

  /// Seconds of calm left before the next storm may form here.
  double cooldown;
  bool busy = false;
}

/// A storm out at sea. It drifts across the ocean, grows in, rages for a
/// while and fades away. Every ship inside is slowed, shoved about and
/// turned off course; the heart of it is worst.
class StormCell {
  StormCell({
    required this.x,
    required this.y,
    required this.radius,
    required this.vx,
    required this.vy,
    required this.life,
    this.age = 0,
    this.area,
  });

  /// The stormy part of the sea it formed over, if any.
  final StormArea? area;

  double x, y;
  final double radius;

  /// Drift, in world units per second.
  final double vx, vy;
  final double life;
  double age;

  static const double _ramp = 20;

  bool get over => age >= life;

  /// 0..1: grows in over the first seconds and fades over the last.
  double get strength =>
      math.min(age / _ramp, (life - age) / _ramp).clamp(0.0, 1.0);

  /// Storm strength at (px, py): full in the inner part, easing to nothing
  /// at the edge.
  double at(double px, double py) {
    final dx = px - x, dy = py - y;
    final d = math.sqrt(dx * dx + dy * dy);
    if (d >= radius) return 0;
    final t = d / radius;
    final f = t < 0.5 ? 1.0 : 1 - (t - 0.5) / 0.5;
    return strength * f * f * (3 - 2 * f);
  }
}

/// The weather at sea: a sky that changes every minute or two (clear,
/// cloudy, rain) and storm cells that wander the ocean. Part of the sea
/// plane, so it can darken the water under a storm.
class WeatherSystem extends Component with HasGameReference<ShipWreckGame> {
  WeatherSystem(this.region, {math.Random? random})
    : _rnd = random ?? math.Random(),
      super(priority: 2) {
    sky = pickSky(region, _rnd);
    overcast = _overcastOf(sky);
    rain = sky == Sky.rain ? 1.0 : 0.0;
    _timer = _lasts(sky);
  }

  final RegionDefinition region;
  final math.Random _rnd;
  final List<StormCell> storms = [];

  /// Tests turn storms off so ships go where they are told.
  bool stormsEnabled = true;

  late Sky sky;

  /// 0 clear sky .. 1 heavy grey cloud. Eases toward the sky's target.
  late double overcast;

  /// 0 dry .. 1 steady rain. Eases toward the sky's target.
  late double rain;

  /// Lightning brightness; counts down after each flash.
  double flash = 0;

  double _timer = 0;
  double _t = 0;
  double _flashTimer = 3;
  double _warnCooldown = 0;
  bool _started = false;

  /// How fast a storm slows a ship in its heart.
  static const double maxSlow = 0.42;

  /// Storms in a sea: more in the stormy ones and the biggest seas.
  static int stormCount(RegionDefinition r) =>
      1 + (r.stormy ? 1 : 0) + (r.worldSize >= 17000 ? 1 : 0);

  /// The sky to start under (and to change to): the calm seas are mostly
  /// clear, the stormy ones mostly wet.
  static Sky pickSky(
    RegionDefinition r,
    math.Random rnd, {
    Sky? not,
    double night = 0,
  }) {
    final base = r.stormy
        ? const {Sky.clear: 0.42, Sky.cloudy: 0.33, Sky.rain: 0.25}
        : const {Sky.clear: 0.68, Sky.cloudy: 0.24, Sky.rain: 0.08};
    // Nights are mostly clear, with the moon and stars out.
    final w = {
      Sky.clear: base[Sky.clear]! * (1 + 1.2 * night),
      Sky.cloudy: base[Sky.cloudy]!,
      Sky.rain: base[Sky.rain]! * (1 - 0.7 * night),
    };
    final options = {...w}..remove(not);
    var roll = rnd.nextDouble() * options.values.fold(0.0, (a, b) => a + b);
    for (final e in options.entries) {
      roll -= e.value;
      if (roll <= 0) return e.key;
    }
    return options.keys.first;
  }

  static double _overcastOf(Sky s) => switch (s) {
    Sky.clear => 0.0,
    Sky.cloudy => 0.55,
    Sky.rain => 1.0,
  };

  /// How long a sky lasts: fair weather for a good while, rain only a
  /// short spell.
  double _lasts(Sky s) => switch (s) {
    Sky.clear => 100 + _rnd.nextDouble() * 100,
    Sky.cloudy => 45 + _rnd.nextDouble() * 45,
    Sky.rain => 25 + _rnd.nextDouble() * 30,
  };

  /// Storm strength (0..1) at a point, from the strongest storm over it.
  double stormAt(double x, double y) {
    var best = 0.0;
    for (final s in storms) {
      final v = s.at(x, y);
      if (v > best) best = v;
    }
    return best;
  }

  /// Top-speed multiplier for a ship at (x, y).
  double speedFactorAt(double x, double y) => 1 - maxSlow * stormAt(x, y);

  /// How hard it rains where the player is.
  double rainHere(double x, double y) =>
      math.max(rain * 0.8, math.min(1.0, stormAt(x, y) * 1.1));

  /// How overcast it is where the player is.
  double overcastHere(double x, double y) =>
      math.max(overcast, math.min(1.0, stormAt(x, y) * 1.2));

  /// The sky changes to [next] (and eases there over several seconds).
  void setSky(Sky next, {bool announce = true}) {
    if (next == sky) return;
    sky = next;
    _timer = _lasts(next);
    if (!announce || !_started) return;
    game.hud.banner.value = BannerInfo(switch (next) {
      Sky.clear => 'The sky is clearing',
      Sky.cloudy => 'Clouds are rolling in',
      Sky.rain => 'Rain sets in',
    });
  }

  /// The stormy parts of this sea, fixed for the region.
  final List<StormArea> areas = [];

  /// How many storms may rage at once.
  int get maxStorms => stormCount(region);

  /// Picks the stormy areas: out at sea, clear of the harbours, the start
  /// and each other.
  void _pickAreas() {
    final map = game.map;
    final rnd = math.Random(region.seed * 13 + 5);
    final want = maxStorms + 1;
    for (var tries = 0; tries < 200 && areas.length < want; tries++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final d = map.size * (0.18 + rnd.nextDouble() * 0.26);
      final x = map.portX + math.cos(a) * d, y = map.portY + math.sin(a) * d;
      if (!map.inBounds(x, y, 900)) continue;
      var ok = true;
      for (final h in map.harbors) {
        if ((h.x - x).abs() + (h.y - y).abs() < 2600) ok = false;
      }
      if ((map.spawnX - x).abs() + (map.spawnY - y).abs() < 3200) ok = false;
      for (final other in areas) {
        if ((other.x - x).abs() + (other.y - y).abs() < 4200) ok = false;
      }
      if (ok) areas.add(StormArea(x, y, 0));
    }
  }

  /// A storm forms over [area].
  StormCell _stormOver(StormArea area, {double age = 0}) {
    final dir = _rnd.nextDouble() * math.pi * 2;
    final speed = 4 + _rnd.nextDouble() * 6;
    area.busy = true;
    return StormCell(
      x: area.x + (_rnd.nextDouble() - 0.5) * 400,
      y: area.y + (_rnd.nextDouble() - 0.5) * 400,
      radius: 750 + _rnd.nextDouble() * 400,
      vx: math.cos(dir) * speed,
      vy: math.sin(dir) * speed,
      life: 100 + _rnd.nextDouble() * 50,
      age: age,
      area: area,
    );
  }

  /// A storm set by a mission, which stays well past its end.
  void addStorm(double x, double y, double radius, {double life = 900}) {
    storms.add(
      StormCell(x: x, y: y, radius: radius, vx: 0, vy: 0, life: life, age: 30),
    );
  }

  @override
  void onMount() {
    super.onMount();
    // The sky starts to suit the time of day: nights are clear.
    sky = pickSky(region, _rnd, night: SceneLight.night);
    overcast = _overcastOf(sky);
    rain = sky == Sky.rain ? 1.0 : 0.0;
    _timer = _lasts(sky);
    if (!stormsEnabled) return;
    _pickAreas();
    // The first area already has a storm under way; the others wait their
    // turn, so the sea is not stormy everywhere at once.
    for (var k = 0; k < areas.length; k++) {
      final area = areas[k];
      if (k == 0) {
        storms.add(_stormOver(area, age: 30 + _rnd.nextDouble() * 40));
      } else {
        area.cooldown = 40 + _rnd.nextDouble() * 220;
      }
    }
    _started = true;
  }

  @override
  void update(double dt) {
    _t += dt;
    if (_warnCooldown > 0) _warnCooldown -= dt;

    // The sky changes now and then.
    _timer -= dt;
    if (_timer <= 0) {
      setSky(pickSky(region, _rnd, not: sky, night: SceneLight.night));
    }
    final goalCloud = _overcastOf(sky);
    final goalRain = sky == Sky.rain ? 1.0 : 0.0;
    final k = math.min(1.0, dt * 0.12);
    overcast += (goalCloud - overcast) * k;
    rain += (goalRain - rain) * k;

    // Storms drift, fade and are replaced by new ones elsewhere.
    for (final s in storms) {
      s
        ..x += s.vx * dt
        ..y += s.vy * dt
        ..age += dt;
    }
    storms.removeWhere((s) {
      final gone = s.over || !game.map.inBounds(s.x, s.y, -400);
      if (gone && s.area != null) {
        // The area is quiet for a good while before the next storm.
        s.area!
          ..busy = false
          ..cooldown = 120 + _rnd.nextDouble() * 160;
      }
      return gone;
    });
    if (stormsEnabled) {
      var raging = storms.length;
      for (final area in areas) {
        if (area.busy) continue;
        area.cooldown -= dt;
        if (area.cooldown <= 0 && raging < maxStorms) {
          storms.add(_stormOver(area));
          raging++;
        }
      }
    }

    if (!game.isReady) return;
    final p = game.player.motion;
    final here = stormAt(p.x, p.y);
    SceneLight.overcast = overcastHere(p.x, p.y);

    // Lightning in the heart of a storm, and now and then in heavy rain.
    _flashTimer -= dt;
    if (flash > 0) flash -= dt;
    if (_flashTimer <= 0) {
      final wild = math.max(here, rain * 0.35);
      _flashTimer = 3 + _rnd.nextDouble() * 6 - wild * 2;
      if (wild > 0.35) flash = 0.35;
    }

    if (here > 0.3 && _warnCooldown <= 0) {
      _warnCooldown = 30;
      game.hud.banner.value = BannerInfo(
        'Storm! Strong winds slow and push your ship.',
        danger: true,
      );
    }
    if (here > 0.05) game.addShake(0.12 * here);

    // Wind and waves on every ship caught in a storm.
    for (final ship in game.allShips) {
      if (!ship.alive) continue;
      final m = ship.motion;
      StormCell? cell;
      var i = 0.0;
      for (final s in storms) {
        final v = s.at(m.x, m.y);
        if (v > i) {
          i = v;
          cell = s;
        }
      }
      if (cell == null || i < 0.02) continue;
      // The wind drives with the storm and swirls round its eye.
      final dx = m.x - cell.x, dy = m.y - cell.y;
      final d = math.max(1.0, math.sqrt(dx * dx + dy * dy));
      final drift = math.atan2(cell.vy, cell.vx);
      final tx = -dy / d, ty = dx / d;
      final wx = math.cos(drift) * 0.6 + tx * 0.8;
      final wy = math.sin(drift) * 0.6 + ty * 0.8;
      m
        ..pushX += wx * 150 * i * dt
        ..pushY += wy * 150 * i * dt
        // Gusts knock the bow about: the ship is turned off its course.
        ..heading += math.sin(_t * 0.9 + ship.uid * 1.7) * 0.55 * i * dt;
    }
  }

  final Paint _p = Paint();
  final Paint _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  /// Draws each storm on the water: a dark pool of sea with the wind's
  /// swirl running round it, so it can be seen coming.
  @override
  void render(Canvas canvas) {
    for (final s in storms) {
      final a = s.strength;
      if (a <= 0.01) continue;
      if (!game.seaView.inflate(s.radius).contains(Offset(s.x, s.y))) {
        continue;
      }
      final c = Offset(s.x, s.y);
      _p.shader = Gradient.radial(
        c,
        s.radius,
        [
          Color.fromRGBO(8, 22, 32, 0.52 * a),
          Color.fromRGBO(8, 22, 32, 0.34 * a),
          const Color(0x00081620),
        ],
        [0, 0.55, 1],
      );
      canvas.drawCircle(c, s.radius, _p);
      _p.shader = null;
      // Whitecaps streaming round the storm.
      for (var k = 0; k < 18; k++) {
        final ring = 0.25 + 0.65 * ((k * 7) % 11) / 10;
        final ang = k / 18 * math.pi * 2 + _t * 0.25 * (1.3 - ring);
        final r = s.radius * ring;
        _line
          ..strokeWidth = 2.2
          ..color = Color.fromRGBO(225, 242, 250, 0.34 * a * (1 - ring * 0.5));
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: r),
          ang,
          0.22,
          false,
          _line,
        );
      }
    }
  }
}
