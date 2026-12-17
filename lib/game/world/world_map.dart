import 'dart:math' as math;

import '../../art/island_art.dart';
import '../../data/ocean_graph.dart';
import '../../models/faction.dart';
import '../../models/region_definition.dart';
import '../ships/ship_controller.dart';

class Obstacle {
  const Obstacle(
    this.x,
    this.y,
    this.radius,
    this.artRadius,
    this.kind,
    this.seed,
  );

  final double x;
  final double y;

  /// Solid collision radius.
  final double radius;

  /// Radius used to draw the island (sand edge).
  final double artRadius;
  final IslandKind kind;
  final int seed;
}

/// A stretch of sea a faction claims. Its ships patrol it and attack
/// intruders.
class Territory {
  const Territory(this.faction, this.x, this.y, this.radius);

  final Faction faction;
  final double x;
  final double y;
  final double radius;

  bool contains(double px, double py, [double scale = 1]) {
    final dx = px - x, dy = py - y, r = radius * scale;
    return dx * dx + dy * dy <= r * r;
  }
}

/// The waters a sea monster guards. It stays inside them and attacks every
/// ship that comes in.
class Lair {
  const Lair(this.x, this.y, this.radius);

  final double x;
  final double y;
  final double radius;

  bool contains(double px, double py, [double scale = 1]) {
    final dx = px - x, dy = py - y, r = radius * scale;
    return dx * dx + dy * dy <= r * r;
  }
}

/// A coastal castle site: a fort on the shore of an island, whose cannons
/// shell every ship that comes in range.
class Fort {
  const Fort(
    this.x,
    this.y,
    this.islandX,
    this.islandY,
    this.islandRadius,
    this.facing,
  );

  /// Where the castle stands, near the shore of its island.
  final double x;
  final double y;
  final double islandX;
  final double islandY;
  final double islandRadius;

  /// The way the castle looks out over the sea.
  final double facing;
}

/// A place to dock: the home port or one of the outposts further out.
class Harbor {
  const Harbor(this.x, this.y, {this.home = false});

  final double x;
  final double y;

  /// The captain's own port, where the voyage starts.
  final bool home;
}

/// A gap in the cloud wall at the middle of one edge of the sea. Sailing
/// through it leads to the neighbouring ocean.
class SeaGate {
  const SeaGate(this.side, this.toRegionId, this.x, this.y);

  final Compass side;
  final String toRegionId;

  /// Centre of the opening, on the map edge.
  final double x;
  final double y;

  /// Half the width of the opening.
  static const double halfWidth = 340;

  /// A ship this close to the edge, inside the opening, sails through.
  static const double passDepth = 230;

  /// Distance from the edge where a captain arriving through the matching
  /// gate of the next sea first appears.
  static const double arrivalDepth = 520;

  /// How far a ship is along the edge from the centre, and how far in from
  /// the edge, as (along, depth).
  (double, double) frame(double px, double py, double size) => switch (side) {
    Compass.north => (px - x, py),
    Compass.south => (px - x, size - py),
    Compass.west => (py - y, px),
    Compass.east => (py - y, size - px),
  };

  /// True when (px, py) is in the opening and close enough to the edge to
  /// sail through.
  bool passes(double px, double py, double size) {
    final (along, depth) = frame(px, py, size);
    return along.abs() < halfWidth && depth < passDepth;
  }

  /// A point [depth] in from the edge, in the middle of the opening.
  (double, double) inside(double depth) => switch (side) {
    Compass.north => (x, y + depth),
    Compass.south => (x, y - depth),
    Compass.west => (x + depth, y),
    Compass.east => (x - depth, y),
  };
}

/// Static layout of a region: islands, harbour and bounds. Pure Dart so the
/// AI and collision rules can be unit tested.
class WorldMap {
  WorldMap({
    required this.size,
    required this.obstacles,
    required this.portX,
    required this.portY,
    this.portRadius = 95,
    this.territories = const [],
    this.outposts = const [],
    this.volcano,
    this.gates = const [],
    this.lairs = const [],
    this.forts = const [],
  });

  final double size;
  final List<Obstacle> obstacles;
  final double portX;
  final double portY;
  final double portRadius;

  /// Extra harbours with a dockyard, spread out over the sea.
  final List<Harbor> outposts;

  /// The smoking volcano of the Volcano Isles, if this sea has one.
  final Obstacle? volcano;

  /// Cloud gates to the neighbouring oceans.
  final List<SeaGate> gates;

  /// Lairs of sea monsters, in the deeper seas.
  final List<Lair> lairs;

  /// Coastal castles on the shores of islands.
  final List<Fort> forts;

  /// The lair whose waters contain (x, y), if any.
  Lair? lairAt(double x, double y, [double scale = 1]) {
    for (final l in lairs) {
      if (l.contains(x, y, scale)) return l;
    }
    return null;
  }

  /// The gate on [side], if the sea has one.
  SeaGate? gateOn(Compass side) {
    for (final g in gates) {
      if (g.side == side) return g;
    }
    return null;
  }

  /// The gate that leads to [regionId], if any.
  SeaGate? gateTo(String regionId) {
    for (final g in gates) {
      if (g.toRegionId == regionId) return g;
    }
    return null;
  }

  /// Every harbour, the home port first.
  List<Harbor> get harbors => [Harbor(portX, portY, home: true), ...outposts];

  /// Marks an island drawn as a harbour (fort, dock and flag).
  static const int harborSeed = 999;

  /// Marks the volcano island.
  static const int volcanoSeed = 777;

  /// Islands that carry a castle have seeds from here up.
  static const int castleSeed = 5000;

  /// The harbour closest to (x, y).
  Harbor nearestHarbor(double x, double y) {
    var best = harbors.first;
    var bestD = double.infinity;
    for (final h in harbors) {
      final d = (h.x - x) * (h.x - x) + (h.y - y) * (h.y - y);
      if (d < bestD) {
        bestD = d;
        best = h;
      }
    }
    return best;
  }

  double distanceToNearestHarbor(double x, double y) {
    final h = nearestHarbor(x, y);
    return math.sqrt((h.x - x) * (h.x - x) + (h.y - y) * (h.y - y));
  }

  /// Faction home waters: the Harbour Guard around the port, two pirate
  /// gangs and a dreadnought lair further out.
  final List<Territory> territories;

  /// Distance from the harbour centre within which the player may dock.
  static const double dockRange = 330;

  /// Kills within this distance of the harbour count as defending it.
  static const double harborDefenseRange = 1100;

  double get spawnX => portX + 330;
  double get spawnY => portY + 370;

  static WorldMap generate(RegionDefinition region) {
    final size = region.worldSize;
    final rnd = math.Random(region.seed);
    final px = size / 2, py = size / 2;
    // The compass is fixed first: gang waters, outposts and the volcano are
    // all laid out around it.
    final a0 = rnd.nextDouble() * math.pi * 2;
    final obstacles = <Obstacle>[
      Obstacle(px, py, 95, 95, IslandKind.palm, harborSeed),
    ];
    // Three more harbours in the gaps between the gangs' waters, so a
    // captain far from home still has a dockyard to run to.
    final outposts = [
      for (final turn in const [0.75, 1.25, 1.75])
        Harbor(
          px + math.cos(a0 + math.pi * turn) * size * 0.36,
          py + math.sin(a0 + math.pi * turn) * size * 0.36,
        ),
    ];
    for (final h in outposts) {
      obstacles.add(Obstacle(h.x, h.y, 95, 95, IslandKind.palm, harborSeed));
    }
    Obstacle? volcano;
    if (region.id == 'volcano_isles') {
      volcano = Obstacle(
        px + math.cos(a0 + 1.18) * size * 0.27,
        py + math.sin(a0 + 1.18) * size * 0.27,
        150,
        150,
        IslandKind.rocky,
        volcanoSeed,
      );
      obstacles.add(volcano);
    }
    final reserved = obstacles.length;
    var attempts = 0;
    while (obstacles.length < region.islandCount + reserved &&
        attempts < 30000) {
      attempts++;
      final roll = rnd.nextDouble();
      // Share of palm and rocky islands; the rest are reefs.
      final (palm, rocky) = switch (region.id) {
        'coral_reefs' => (0.45, 0.6),
        'volcano_isles' => (0.25, 0.85),
        _ => (0.6, 0.85),
      };
      final kind = roll < palm
          ? IslandKind.palm
          : roll < rocky
          ? IslandKind.rocky
          : IslandKind.reef;
      final art = kind == IslandKind.reef
          ? 35 + rnd.nextDouble() * 35
          : 50 + rnd.nextDouble() * 85;
      final x = 220 + rnd.nextDouble() * (size - 440);
      final y = 220 + rnd.nextDouble() * (size - 440);
      if (math.sqrt((x - px) * (x - px) + (y - py) * (y - py)) < 700) continue;
      var ok = true;
      for (final h in outposts) {
        if (math.sqrt((x - h.x) * (x - h.x) + (y - h.y) * (y - h.y)) < 700) {
          ok = false;
          break;
        }
      }
      if (!ok) continue;
      for (final o in obstacles) {
        final d = math.sqrt((x - o.x) * (x - o.x) + (y - o.y) * (y - o.y));
        if (d < art + o.artRadius + 230) {
          ok = false;
          break;
        }
      }
      if (!ok) continue;
      final solid = kind == IslandKind.reef ? art * 0.85 : art * 1.02;
      obstacles.add(Obstacle(x, y, solid, art, kind, rnd.nextInt(1 << 20)));
    }
    // Cloud gates to the neighbouring oceans, in the middle of each edge.
    final gates = <SeaGate>[
      for (final side in Compass.values)
        if (oceanBeyond(region.id, side) case final to?)
          SeaGate(
            side,
            to,
            switch (side) {
              Compass.west => 0,
              Compass.east => size,
              _ => px,
            },
            switch (side) {
              Compass.north => 0,
              Compass.south => size,
              _ => py,
            },
          ),
    ];
    // Keep the way to each gate open water: no island within a ship's
    // length of the approach lane. Harbours and the volcano stay put.
    obstacles.removeWhere((o) {
      if (o.seed == harborSeed || o.seed == volcanoSeed) return false;
      for (final g in gates) {
        final (along, depth) = g.frame(o.x, o.y, size);
        if (along.abs() < SeaGate.halfWidth + o.artRadius + 140 &&
            depth < 900 + o.artRadius) {
          return true;
        }
      }
      return false;
    });
    // Monster lairs in the deep: far from every harbour and gate, with open
    // water at the heart. A separate random stream keeps the islands as
    // they were.
    final lairs = <Lair>[];
    final lairCount = switch (region.index) {
      3 => 1,
      4 || 5 => 2,
      6 || 7 => 3,
      _ => 0,
    };
    final lr = math.Random(region.seed * 31 + 5);
    const lairRadius = 640.0;
    for (var tries = 0; lairs.length < lairCount && tries < 600; tries++) {
      final a = lr.nextDouble() * math.pi * 2;
      final d = size * (0.2 + 0.22 * lr.nextDouble());
      final x = px + math.cos(a) * d, y = py + math.sin(a) * d;
      if (x < 1200 || y < 1200 || x > size - 1200 || y > size - 1200) continue;
      var ok = true;
      for (final h in [Harbor(px, py), ...outposts]) {
        if (math.sqrt((h.x - x) * (h.x - x) + (h.y - y) * (h.y - y)) <
            lairRadius + 900) {
          ok = false;
        }
      }
      for (final l in lairs) {
        if (math.sqrt((l.x - x) * (l.x - x) + (l.y - y) * (l.y - y)) <
            lairRadius * 2 + 700) {
          ok = false;
        }
      }
      for (final g in gates) {
        final (along, depth) = g.frame(x, y, size);
        if (along.abs() < 1700 && depth < 2200) ok = false;
      }
      for (final o in obstacles) {
        if (math.sqrt((o.x - x) * (o.x - x) + (o.y - y) * (o.y - y)) <
            o.artRadius + 330) {
          ok = false;
        }
      }
      if (ok) lairs.add(Lair(x, y, lairRadius));
    }
    // Castles, each on a big island of its own, with the castle standing at
    // the shore facing the open sea. Away from every harbour, gate and lair.
    final forts = <Fort>[];
    final fr = math.Random(region.seed * 37 + 11);
    final fortCount = const [0, 1, 2, 2, 3, 3, 4, 4][region.index.clamp(0, 7)];
    for (var tries = 0; forts.length < fortCount && tries < 1500; tries++) {
      final art = 400 + fr.nextDouble() * 60;
      final x = 1000 + fr.nextDouble() * (size - 2000);
      final y = 1000 + fr.nextDouble() * (size - 2000);
      var ok = true;
      for (final o in obstacles) {
        final d = math.sqrt((o.x - x) * (o.x - x) + (o.y - y) * (o.y - y));
        if (d < art + o.artRadius + 300) ok = false;
      }
      for (final h in [Harbor(px, py), ...outposts]) {
        if (math.sqrt((h.x - x) * (h.x - x) + (h.y - y) * (h.y - y)) <
            art + 1300) {
          ok = false;
        }
      }
      for (final l in lairs) {
        if (math.sqrt((l.x - x) * (l.x - x) + (l.y - y) * (l.y - y)) <
            l.radius + art + 400) {
          ok = false;
        }
      }
      for (final g in gates) {
        final (along, depth) = g.frame(x, y, size);
        if (along.abs() < 1200 + art && depth < 1800 + art) ok = false;
      }
      for (final f in forts) {
        if (math.sqrt(
              (f.islandX - x) * (f.islandX - x) +
                  (f.islandY - y) * (f.islandY - y),
            ) <
            2400) {
          ok = false;
        }
      }
      // Not on the player's first anchorage.
      if (math.sqrt(
            math.pow(x - (px + 330), 2) + math.pow(y - (py + 370), 2),
          ) <
          1800) {
        ok = false;
      }
      if (!ok) continue;
      // Ships may sail up into the shallows round the beach, so a cannon can
      // reach the castle in the middle.
      final solid = art * 0.8;
      obstacles.add(
        Obstacle(
          x,
          y,
          solid,
          art,
          IslandKind.castle,
          castleSeed + forts.length,
        ),
      );
      // The castle stands at the centre of its island, which faces the
      // player's harbour.
      forts.add(
        Fort(x, y, x, y, solid, math.atan2(py - y, px - x)),
      );
    }
    // Gang waters on opposite sides of the port, well out from home, and
    // the dreadnought's lair out near the edge: the further a captain sails
    // from the harbour, the bigger the ships. Big seas get an outpost of
    // each gang further out still.
    final zone = math.min(size * 0.1, 1000.0);
    Territory at(Faction f, double a, [double far = 0.33]) => Territory(
      f,
      px + math.cos(a) * size * far,
      py + math.sin(a) * size * far,
      zone,
    );
    final territories = [
      Territory(Faction.guard, px, py, 650),
      // Each outpost keeps a small guard of its own.
      for (final h in outposts) Territory(Faction.guard, h.x, h.y, 520),
      at(Faction.crimson, a0, 0.3),
      at(Faction.blackTide, a0 + math.pi, 0.3),
      at(Faction.titan, a0 + math.pi / 2, 0.42),
      if (size >= 6000) ...[
        at(Faction.crimson, a0 + math.pi * 1.5, 0.38),
        at(Faction.blackTide, a0 + math.pi * 0.25, 0.4),
      ],
    ];
    return WorldMap(
      size: size,
      obstacles: obstacles,
      portX: px,
      portY: py,
      territories: territories,
      outposts: outposts,
      volcano: volcano,
      gates: gates,
      lairs: lairs,
      forts: forts,
    );
  }

  Territory? territoryOf(Faction f) {
    for (final t in territories) {
      if (t.faction == f) return t;
    }
    return null;
  }

  /// The territory containing (x, y), the port's first.
  Territory? territoryAt(double x, double y) {
    for (final t in territories) {
      if (t.contains(x, y)) return t;
    }
    return null;
  }

  bool inBounds(double x, double y, [double margin = 0]) =>
      x >= margin && y >= margin && x <= size - margin && y <= size - margin;

  /// The obstacle overlapping a circle at (x, y) of radius [pad], if any.
  Obstacle? obstacleAt(double x, double y, double pad) {
    for (final o in obstacles) {
      final dx = x - o.x, dy = y - o.y;
      final r = o.radius + pad;
      if (dx * dx + dy * dy < r * r) return o;
    }
    return null;
  }

  bool isBlocked(double x, double y, double pad) =>
      obstacleAt(x, y, pad) != null || !inBounds(x, y, pad);

  /// True when the straight segment does not cross any island.
  bool lineOfSight(double x1, double y1, double x2, double y2) {
    final dx = x2 - x1, dy = y2 - y1;
    final len2 = dx * dx + dy * dy;
    for (final o in obstacles) {
      var t = len2 == 0 ? 0.0 : ((o.x - x1) * dx + (o.y - y1) * dy) / len2;
      t = t.clamp(0.0, 1.0);
      final cx = x1 + dx * t - o.x, cy = y1 + dy * t - o.y;
      // A castle's island is open ground: you can see the castle across it.
      if (o.kind == IslandKind.castle) continue;
      final r = o.radius * 0.9;
      if (cx * cx + cy * cy < r * r) return false;
    }
    return true;
  }

  /// Pushes a ship of [radius] out of islands and back inside the map.
  /// Returns true if a collision happened.
  bool resolve(ShipMotion m, double radius) {
    var hit = false;
    for (final o in obstacles) {
      final dx = m.x - o.x, dy = m.y - o.y;
      final r = o.radius + radius;
      final d2 = dx * dx + dy * dy;
      if (d2 >= r * r) continue;
      final d = math.sqrt(d2);
      final nx = d < 1e-6 ? 1.0 : dx / d, ny = d < 1e-6 ? 0.0 : dy / d;
      m.x = o.x + nx * r;
      m.y = o.y + ny * r;
      // Bounce off a little and lose speed.
      m.pushX += nx * 40;
      m.pushY += ny * 40;
      m.speed *= 0.55;
      hit = true;
    }
    final min = radius, max = size - radius;
    if (m.x < min || m.x > max || m.y < min || m.y > max) {
      m.x = m.x.clamp(min, max);
      m.y = m.y.clamp(min, max);
      m.speed *= 0.7;
      hit = true;
    }
    return hit;
  }

  /// A random open-water point between [minD] and [maxD] from (cx, cy).
  (double, double)? randomOpenPoint(
    math.Random rnd,
    double cx,
    double cy,
    double minD,
    double maxD, {
    double pad = 70,
    int tries = 30,
  }) {
    for (var i = 0; i < tries; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final d = minD + rnd.nextDouble() * (maxD - minD);
      final x = cx + math.cos(a) * d, y = cy + math.sin(a) * d;
      if (!isBlocked(x, y, pad) && inBounds(x, y, 160)) return (x, y);
    }
    return null;
  }

  double distanceToPort(double x, double y) =>
      math.sqrt((x - portX) * (x - portX) + (y - portY) * (y - portY));
}
