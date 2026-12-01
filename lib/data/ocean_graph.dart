import 'dart:math' as math;

/// The four edges of a sea. North is up the map (negative y).
enum Compass {
  north,
  east,
  south,
  west;

  Compass get opposite => switch (this) {
    Compass.north => Compass.south,
    Compass.south => Compass.north,
    Compass.east => Compass.west,
    Compass.west => Compass.east,
  };

  String get label => switch (this) {
    Compass.north => 'North',
    Compass.east => 'East',
    Compass.south => 'South',
    Compass.west => 'West',
  };

  /// Heading (radians, 0 = +x) of a ship sailing out through this edge.
  double get outwardHeading => switch (this) {
    Compass.north => -math.pi / 2,
    Compass.south => math.pi / 2,
    Compass.east => 0,
    Compass.west => math.pi,
  };

  /// Heading of a ship that has just come in through this edge.
  double get inwardHeading => outwardHeading + math.pi;
}

/// Where each ocean lies on the great chart. Neighbouring oceans are joined
/// by a cloud gate on the edge they share, so a captain sails from one sea to
/// the next instead of picking it from a list. The path of the story winds
/// through the grid, so every next sea is always next door.
///
///     Volcano Isles   King's Ocean
///     Smuggler's      Coral Reefs    Forbidden Isles
///     Beginner's Bay  Pirate Coast   Stormy Waters
const Map<String, (int col, int row)> kOceanGrid = {
  'volcano_isles': (0, 0),
  'kings_ocean': (1, 0),
  'smugglers_strait': (0, 1),
  'coral_reefs': (1, 1),
  'forbidden_islands': (2, 1),
  'beginners_bay': (0, 2),
  'pirate_coast': (1, 2),
  'stormy_waters': (2, 2),
};

/// The ocean through the [side] gate of [regionId], or null at the edge of
/// the known world.
String? oceanBeyond(String regionId, Compass side) {
  final at = kOceanGrid[regionId];
  if (at == null) return null;
  final (c, r) = at;
  final want = switch (side) {
    Compass.north => (c, r - 1),
    Compass.south => (c, r + 1),
    Compass.east => (c + 1, r),
    Compass.west => (c - 1, r),
  };
  for (final e in kOceanGrid.entries) {
    if (e.value == want) return e.key;
  }
  return null;
}

/// The next ocean to sail into on the way from [from] to [to], going
/// through the fewest gates; null if they are the same sea or not joined.
/// Only seas for which [canEnter] is true are passed through (a sealed sea
/// cannot be a stepping stone); every sea may be passed when it is null.
String? nextOceanToward(
  String from,
  String to, {
  bool Function(String id)? canEnter,
}) {
  if (from == to) return null;
  final prev = <String, String>{};
  final queue = [from];
  final seen = {from};
  while (queue.isNotEmpty) {
    final at = queue.removeAt(0);
    for (final side in Compass.values) {
      final n = oceanBeyond(at, side);
      if (n == null || !seen.add(n)) continue;
      if (canEnter != null && !canEnter(n)) continue;
      prev[n] = at;
      if (n == to) {
        // Walk back to the first step.
        var step = n;
        while (prev[step] != from) {
          step = prev[step]!;
        }
        return step;
      }
      queue.add(n);
    }
  }
  return null;
}
