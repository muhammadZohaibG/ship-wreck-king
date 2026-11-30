import 'dart:math' as math;
import 'dart:ui';

import '../data/upgrades_data.dart';
import '../models/ship_definition.dart';

/// How the player's ship looks at sea, from its hull class and the upgrades
/// actually bought for it. Upgrading never changes stats here, only looks:
///
/// 1. Basic pirate ship: one mast, plain sails, a few guns.
/// 2. Advanced: two masts, more gun ports, a bigger hull.
/// 3. Elite warship: three masts, black skull sails, gold trim.
/// 4. Legendary: dark hull, gold armour, a big skull flag and a glow.
abstract final class ShipLook {
  /// Visual level 1..4.
  static int tier(ShipDefinition ship, Map<String, int> upgrades) {
    final base = switch (ship.tier) {
      0 => 1,
      1 || 2 => 2,
      3 || 4 => 3,
      _ => 4,
    };
    var bought = 0, max = 0;
    for (final t in kShipTracks) {
      bought += math.min(t.maxLevel, math.max(0, upgrades[t.id] ?? 0));
      max += t.maxLevel;
    }
    final f = max == 0 ? 0.0 : bought / max;
    final boost = (f >= 0.4 ? 1 : 0) + (f >= 0.85 ? 1 : 0);
    return (base + boost).clamp(1, 4);
  }

  /// The ship's style dressed for its visual level.
  static ShipStyle style(ShipDefinition ship, Map<String, int> upgrades) {
    final s = ship.style;
    final t = tier(ship, upgrades);
    final base = tier(ship, const {});
    // Each level earned beyond the hull's own adds a little size.
    final grow = 1 + 0.05 * (t - base);
    final darkSails = s.sail.computeLuminance() < 0.2;
    Color sail = s.sail, trim = s.sailTrim, flag = s.flag;
    Color hull = s.hull, hullDark = s.hullDark;
    if (t == 3 && !darkSails) {
      sail = const Color(0xFF2B2826);
      trim = const Color(0xFFB08A3A);
      flag = const Color(0xFF141414);
    }
    if (t >= 4) {
      if (!darkSails) sail = const Color(0xFF231C1C);
      trim = const Color(0xFFE8B730);
      flag = const Color(0xFF111111);
      hull = Color.lerp(s.hull, const Color(0xFF2E1D14), 0.6)!;
      hullDark = Color.lerp(s.hullDark, const Color(0xFF140C08), 0.6)!;
    }
    return ShipStyle(
      length: s.length * grow,
      beam: s.beam * grow,
      hull: hull,
      hullDark: hullDark,
      deck: s.deck,
      sail: sail,
      sailTrim: trim,
      flag: flag,
      masts: math.max(s.masts, const [1, 2, 3, 3][t - 1]),
      cannonsPerSide: math.max(s.cannonsPerSide, const [2, 2, 3, 4][t - 1]),
      ironPlating: s.ironPlating,
      goldTrim: s.goldTrim || t >= 3,
      skullSails: t >= 3,
      goldArmor: t >= 4,
      glow: t >= 4,
    );
  }
}
