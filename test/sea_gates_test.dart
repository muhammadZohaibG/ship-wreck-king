import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/data/ocean_graph.dart';
import 'package:ship_wreck_king/data/regions_data.dart';
import 'package:ship_wreck_king/game/world/world_map.dart';

void main() {
  test('every gate has a matching gate back, on the opposite edge', () {
    for (final r in kRegions) {
      for (final side in Compass.values) {
        final to = oceanBeyond(r.id, side);
        if (to == null) continue;
        expect(oceanBeyond(to, side.opposite), r.id, reason: '${r.id} $side');
      }
    }
  });

  test('every ocean is reachable from the first through gates', () {
    final seen = {kRegions.first.id};
    final todo = [kRegions.first.id];
    while (todo.isNotEmpty) {
      final id = todo.removeLast();
      for (final side in Compass.values) {
        final to = oceanBeyond(id, side);
        if (to != null && seen.add(to)) todo.add(to);
      }
    }
    expect(seen.length, kRegions.length);
  });

  test('the story path is always next door', () {
    for (var i = 0; i + 1 < kRegions.length; i++) {
      final a = kRegions[i].id, b = kRegions[i + 1].id;
      expect(
        Compass.values.any((s) => oceanBeyond(a, s) == b),
        isTrue,
        reason: '$a -> $b',
      );
    }
  });

  test('coral reefs lies north of the pirate coast', () {
    expect(oceanBeyond('pirate_coast', Compass.north), 'coral_reefs');
  });

  test('gates sit mid-edge, keep a clear lane, and pass only inside', () {
    for (final r in kRegions) {
      final map = WorldMap.generate(r);
      for (final g in map.gates) {
        final g2 = map.gateTo(g.toRegionId)!;
        expect(identical(g, g2), isTrue);
        // No island blocks the lane.
        for (final o in map.obstacles) {
          final (along, depth) = g.frame(o.x, o.y, map.size);
          final blocks =
              along.abs() < SeaGate.halfWidth + o.radius && depth < 900;
          expect(blocks, isFalse, reason: '${r.id} ${g.side}');
        }
        final (x, y) = g.inside(SeaGate.arrivalDepth);
        expect(map.isBlocked(x, y, 60), isFalse);
        expect(g.passes(x, y, map.size), isFalse);
        final (nx, ny) = g.inside(100);
        expect(g.passes(nx, ny, map.size), isTrue);
        // Beside the opening is wall, not a gate.
        final wall = g.side == Compass.north || g.side == Compass.south
            ? (nx + SeaGate.halfWidth + 50, ny)
            : (nx, ny + SeaGate.halfWidth + 50);
        expect(g.passes(wall.$1, wall.$2, map.size), isFalse);
      }
    }
  });

  test('the route to any sea goes through neighbouring gates', () {
    // Sealed seas are not stepping stones: with only the first five open
    // the way from the bay to the reefs is east, through the coast.
    const open = {
      'beginners_bay',
      'pirate_coast',
      'stormy_waters',
      'forbidden_islands',
      'coral_reefs',
    };
    expect(
      nextOceanToward('beginners_bay', 'coral_reefs', canEnter: open.contains),
      'pirate_coast',
    );
    expect(nextOceanToward('pirate_coast', 'coral_reefs'), 'coral_reefs');
    expect(nextOceanToward('beginners_bay', 'kings_ocean'), isNotNull);
    expect(nextOceanToward('coral_reefs', 'coral_reefs'), isNull);
    for (final a in kRegions) {
      for (final b in kRegions) {
        if (a.id == b.id) continue;
        final step = nextOceanToward(a.id, b.id)!;
        expect(
          Compass.values.any((c) => oceanBeyond(a.id, c) == step),
          isTrue,
          reason: '${a.id} -> ${b.id}',
        );
      }
    }
  });
}
