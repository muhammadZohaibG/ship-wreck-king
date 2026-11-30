import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../models/ship_definition.dart';

/// Three-quarter (2.5D) view of a ship standing on the sea.
///
/// The sea plane is seen tilted: a ground point (x, y) at height z appears
/// at (x, y * [View25.tilt] - z). The ship is built from its hull outline
/// extruded to deck height, upright masts and square sails that face across
/// the hull, so it turns convincingly in every direction.
/// A cannon on deck, in ship space (bow toward +x): where it sits, which
/// way it points, and how bright its muzzle flash is (0..1).
class CannonSpot {
  const CannonSpot(this.x, this.y, this.dir, {this.flash = 0});

  final double x, y;

  /// Direction the barrel points, relative to the bow.
  final double dir;
  final double flash;
}

/// Time-of-day lighting shared by everything at sea.
abstract final class SceneLight {
  /// 0 = midnight, 0.25 = sunrise, 0.5 = noon, 0.75 = sunset.
  static double phase = 0.45;

  /// 0 clear sky .. 1 heavy cloud, where the player is (set by the weather).
  static double overcast = 0;

  /// Sun height: -1 midnight .. 1 noon.
  static double get elevation => -math.cos(phase * 2 * math.pi);

  /// 1 in full daylight, 0 at night, smooth through dawn and dusk.
  static double get day => ((elevation + 0.15) / 0.4).clamp(0.0, 1.0);
  static double get night => 1 - day;

  /// Golden-hour warmth around sunrise and sunset.
  static double get warm =>
      (1 - (elevation.abs() / 0.35)).clamp(0.0, 1.0) * 0.9;

  /// Direction and length of shadows on the water (screen units per unit
  /// of height). Long at dawn and dusk, short at noon, faint moonlit at
  /// night.
  static Offset get shadow {
    final a = (phase - 0.25) * 2 * math.pi; // sun azimuth east..west
    final len = (0.35 / elevation.clamp(0.18, 1.0)).clamp(0.3, 1.6);
    return Offset(-math.cos(a), 0.45) * len;
  }

  static double get shadowAlpha => 0.16 + 0.34 * day;
}

class View25 {
  View25._();

  /// Vertical squash of the sea plane (cosine of the camera tilt).
  static const double tilt = 0.57;

  /// Freeboard: deck height above the water.
  static double hullHeight(ShipStyle s) => s.beam * 0.55;

  /// Mast height above the deck.
  static double mastHeight(ShipStyle s) =>
      math.min(s.length * 0.8, s.beam * 2.6);

  /// Height of the highest point (mast top) above the water.
  static double topHeight(ShipStyle s) => hullHeight(s) + mastHeight(s);
}

class Ship25DPainter {
  Ship25DPainter._();

  static const int _samples = 12;
  static final Map<ShipStyle, List<Offset>> _outlineCache = {};

  /// Hull outline in ship space (bow toward +x), port side then starboard.
  static List<Offset> _outline(ShipStyle s) => _outlineCache.putIfAbsent(s, () {
    final h = s.length / 2;
    final pts = <Offset>[];
    for (var i = 0; i <= _samples; i++) {
      final x = -h + i / _samples * 2 * h;
      pts.add(Offset(x, -_halfBeam(x, s)));
    }
    // Down to i = 0 so the transom closes square across the stern.
    for (var i = _samples - 1; i >= 0; i--) {
      final x = -h + i / _samples * 2 * h;
      pts.add(Offset(x, _halfBeam(x, s)));
    }
    return pts;
  });

  static double _halfBeam(double x, ShipStyle s) {
    final h = s.length / 2;
    final t = ((x + h) / s.length).clamp(0.0, 1.0);
    final shape = t < 0.3
        ? 0.78 + 0.22 * (t / 0.3)
        : math.cos((t - 0.3) / 0.7 * math.pi / 2);
    return s.beam / 2 * shape.clamp(0.0, 1.0);
  }

  static List<double> _masts(ShipStyle s) {
    final h = s.length / 2;
    return switch (s.masts) {
      1 => [h * 0.05],
      2 => [h * 0.32, -h * 0.3],
      _ => [h * 0.45, -h * 0.02, -h * 0.48],
    };
  }

  static final Paint _p = Paint()..isAntiAlias = true;
  static final Paint _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  static Color _shade(Color c, double f) => f >= 0
      ? Color.lerp(c, const Color(0xFFFFFFFF), f)!
      : Color.lerp(c, const Color(0xFF000000), -f)!;

  /// Paints the ship centred on its waterline point (the canvas origin, in
  /// unsquashed screen units). [heading] is the sailing direction on the sea
  /// plane, [billow] 0..1 fills the sails, [flash] whitens the hull when hit
  /// and [glow] tints it orange while burning.
  static void paint(
    Canvas c,
    ShipStyle s, {
    required double heading,
    double billow = 0.5,
    double time = 0,
    double flash = 0,
    double glow = 0,
    bool shadow = true,
    List<CannonSpot> cannons = const [],
    Color? captain,
  }) {
    const k = View25.tilt;
    final ch = math.cos(heading), sh = math.sin(heading);
    final hullH = View25.hullHeight(s);
    final h = s.length / 2;
    // Ship space -> screen, at height z.
    Offset proj(double x, double y, double z) =>
        Offset(x * ch - y * sh, (x * sh + y * ch) * k - z);
    // How much a ship-space direction faces the viewer (> 0 = visible).
    double facingOf(double nx, double ny) => nx * sh + ny * ch;

    final outline = _outline(s);
    final n = outline.length;
    final trim = s.goldTrim ? _gold : s.hullDark;

    // Recoil and flash of the broadside guns, per side.
    var portFlash = 0.0, starFlash = 0.0;
    for (final g in cannons) {
      final sy = math.sin(g.dir);
      if (sy < -0.7) portFlash = math.max(portFlash, g.flash);
      if (sy > 0.7) starFlash = math.max(starFlash, g.flash);
    }

    // Visible hull sides: each outline edge whose outward normal faces the
    // viewer becomes a shaded quad.
    final sides = <(Offset, Offset, Offset, Offset, double)>[];
    for (var i = 0; i < n; i++) {
      final a = outline[i], b = outline[(i + 1) % n];
      final ex = b.dx - a.dx, ey = b.dy - a.dy;
      var nx = ey, ny = -ex;
      final len = math.sqrt(nx * nx + ny * ny);
      if (len < 1e-6) continue;
      nx /= len;
      ny /= len;
      final wy = facingOf(nx, ny);
      if (wy <= 0.02) continue;
      final wx = nx * ch - ny * sh;
      // Light from the upper left.
      final light = (-wx * 0.55 + wy * 0.45).clamp(-1.0, 1.0);
      sides.add((
        proj(a.dx * 0.94, a.dy * 0.9, 0),
        proj(b.dx * 0.94, b.dy * 0.9, 0),
        proj(a.dx, a.dy, hullH),
        proj(b.dx, b.dy, hullH),
        light,
      ));
    }

    if (shadow) {
      final sun = SceneLight.shadow;
      final mastH = View25.mastHeight(s);
      // Legendary ships sit in a soft golden glow.
      if (s.glow) {
        final pulse = 0.75 + 0.25 * math.sin(time * 2.2);
        final r = s.length * 0.95;
        _p.shader = RadialGradient(
          colors: [
            Color.fromRGBO(255, 200, 80, 0.32 * pulse),
            const Color(0x00FFC850),
          ],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: r));
        c.drawOval(
          Rect.fromCenter(center: Offset.zero, width: r * 2, height: r * k * 2),
          _p,
        );
        _p.shader = null;
      }
      // Soft shadow of the rigging thrown across the water.
      _p.color = Color.fromRGBO(2, 14, 24, SceneLight.shadowAlpha * 0.45);
      c.drawOval(
        Rect.fromCenter(
          center: sun * (hullH + mastH * 0.55),
          width: s.beam * 1.6 + sun.dx.abs() * mastH * 0.6,
          height: s.beam * 0.9,
        ),
        _p,
      );
      final sp = Path();
      for (var i = 0; i < n; i++) {
        final o = outline[i];
        final q = proj(o.dx * 1.04, o.dy * 1.12, 0) + sun * hullH;
        i == 0 ? sp.moveTo(q.dx, q.dy) : sp.lineTo(q.dx, q.dy);
      }
      sp.close();
      _p.color = Color.fromRGBO(2, 14, 24, SceneLight.shadowAlpha);
      c.drawPath(sp, _p);
      // The hull mirrored faintly in the water below it.
      final refl = Path();
      for (final (a0, b0, a1, b1, _) in sides) {
        refl
          ..moveTo(a0.dx, a0.dy)
          ..lineTo(b0.dx, b0.dy)
          ..lineTo(b0.dx, b0.dy + (b0.dy - b1.dy) * 0.55)
          ..lineTo(a0.dx, a0.dy + (a0.dy - a1.dy) * 0.55)
          ..close();
      }
      _p.color = _shade(
        s.hullDark,
        -0.2,
      ).withValues(alpha: 0.18 + 0.12 * SceneLight.day);
      c.drawPath(refl, _p);
      // Foam hugging the waterline, breathing with the swell.
      final foam = Path();
      for (var i = 0; i < n; i++) {
        final o = outline[i];
        final wob = 1.16 + 0.04 * math.sin(time * 3.1 + o.dx / h * 2.5);
        final q = proj(o.dx * 1.07, o.dy * wob, 0);
        i == 0 ? foam.moveTo(q.dx, q.dy) : foam.lineTo(q.dx, q.dy);
      }
      foam.close();
      _p.color = const Color(0x26FFFFFF);
      c.drawPath(foam, _p);
      _stroke
        ..strokeWidth = math.max(1.2, s.beam * 0.06)
        ..color = const Color(0x8CFFFFFF);
      c.drawPath(foam, _stroke);
      // Bow wave peeling away when under way.
      if (billow > 0.15) {
        final bow = proj(h * 1.02, 0, 0);
        _stroke
          ..strokeWidth = math.max(1.2, s.beam * 0.07)
          ..color = Color.fromRGBO(255, 255, 255, 0.7 * billow);
        for (final side in const [-1.0, 1.0]) {
          final end = proj(h * 0.2, side * s.beam * 0.95, 0);
          final mid = proj(h * 0.7, side * s.beam * 0.62, 0);
          c.drawPath(
            Path()
              ..moveTo(bow.dx, bow.dy)
              ..quadraticBezierTo(mid.dx, mid.dy, end.dx, end.dy),
            _stroke,
          );
        }
      }
    }

    // Hull sides: shaded planking, a dark wale, the rail trim and (on
    // legendary ships) gold armour plates.
    for (final (a0, b0, a1, b1, light) in sides) {
      Offset at(Offset p0, Offset p1, double f) => Offset.lerp(p0, p1, f)!;
      Path band(double f0, double f1) => Path()
        ..moveTo(at(a0, a1, f0).dx, at(a0, a1, f0).dy)
        ..lineTo(at(b0, b1, f0).dx, at(b0, b1, f0).dy)
        ..lineTo(at(b0, b1, f1).dx, at(b0, b1, f1).dy)
        ..lineTo(at(a0, a1, f1).dx, at(a0, a1, f1).dy)
        ..close();
      _p.color = _shade(s.hull, light * 0.35 - 0.05);
      c.drawPath(band(0, 1), _p);
      // Darker, weed-stained planks near the water.
      _p.color = _shade(s.hullDark, light * 0.2 - 0.1);
      c.drawPath(band(0, 0.28), _p);
      if (s.goldArmor) {
        _p.color = _shade(_gold, light * 0.4 - 0.12);
        c.drawPath(band(0.3, 0.52), _p);
        _p.color = const Color(0xFFFFF1B8);
        final m = at(at(a0, a1, 0.41), at(b0, b1, 0.41), 0.5);
        c.drawCircle(m, math.max(0.7, hullH * 0.035), _p);
      }
      // Plank seams.
      _stroke
        ..strokeWidth = 0.6
        ..color = _shade(s.hull, -0.34);
      for (final f in const [0.16, 0.36, 0.72, 0.9]) {
        c.drawLine(at(a0, a1, f), at(b0, b1, f), _stroke);
      }
      // Heavy wale and the rail trim.
      _stroke
        ..strokeWidth = math.max(1.4, hullH * 0.11)
        ..color = _shade(s.hullDark, -0.15);
      c.drawLine(at(a0, a1, 0.62), at(b0, b1, 0.62), _stroke);
      _stroke
        ..strokeWidth = math.max(1.2, hullH * 0.09)
        ..color = trim;
      c.drawLine(at(a0, a1, 0.86), at(b0, b1, 0.86), _stroke);
      // Waterline darkening.
      _stroke
        ..strokeWidth = math.max(1.5, hullH * 0.16)
        ..color = _shade(s.hullDark, -0.3);
      c.drawLine(a0, b0, _stroke);
    }

    // Gun ports with their lids up and barrels run out; they kick back and
    // flash when that side fires.
    final ports = math.max(1, s.cannonsPerSide);
    for (final side in const [-1.0, 1.0]) {
      if (side * ch <= 0.15) continue;
      final f = side < 0 ? portFlash : starFlash;
      for (var i = 0; i < ports; i++) {
        final t = ports == 1 ? 0.5 : i / (ports - 1);
        final x = -h * 0.42 + t * h * 0.84;
        final y = side * _halfBeam(x, s) * 1.01;
        final z = hullH * 0.44;
        final p = proj(x, y, z);
        final w = math.max(3.0, hullH * 0.3), ph = math.max(2.5, hullH * 0.24);
        final hole = Rect.fromCenter(center: p, width: w, height: ph);
        // Lid hinged open above the port.
        _p.color = _shade(s.hull, -0.22);
        c.drawRect(hole.shift(Offset(0, -ph * 0.95)).inflate(0.4), _p);
        _p.color = const Color(0xFF120E0A);
        c.drawRect(hole, _p);
        if (s.goldTrim) {
          _stroke
            ..strokeWidth = 0.7
            ..color = _gold;
          c.drawRect(hole, _stroke);
        }
        // Barrel run out through the port.
        final out = proj(x, y + side * s.beam * 0.3, z) - p;
        final d = out.distance < 1e-6 ? Offset.zero : out / out.distance;
        final len = hullH * 0.42 * (1 - 0.6 * f);
        final tip = p + d * len;
        _stroke
          ..strokeWidth = math.max(1.6, hullH * 0.17)
          ..color = const Color(0xFF1B1916);
        c.drawLine(p, tip, _stroke);
        _p.color = const Color(0xFF080706);
        c.drawCircle(tip, math.max(1.0, hullH * 0.1), _p);
        if (f > 0) {
          final fc = tip + d * hullH * 0.35 * f;
          _p.shader = RadialGradient(
            colors: [
              Color.fromRGBO(255, 243, 176, f),
              Color.fromRGBO(255, 138, 42, 0.8 * f),
              const Color(0x00FF5A1F),
            ],
            stops: const [0, 0.4, 1],
          ).createShader(Rect.fromCircle(center: fc, radius: hullH * 0.7));
          c.drawCircle(fc, hullH * 0.7, _p);
          _p.shader = null;
          _p.color = Color.fromRGBO(225, 225, 220, 0.5 * (1 - f));
          c.drawCircle(
            fc + d * hullH * 0.4,
            hullH * (0.3 + 0.35 * (1 - f)),
            _p,
          );
        }
      }
      // Anchor hanging at the bow on this side.
      final ax = h * 0.66;
      final ap = proj(ax, side * _halfBeam(ax, s) * 1.03, hullH * 0.8);
      final al = hullH * 0.55;
      _stroke
        ..strokeWidth = math.max(1.0, hullH * 0.07)
        ..color = const Color(0xFF2A2724);
      c.drawLine(ap, ap.translate(0, al), _stroke);
      c.drawLine(
        ap.translate(-al * 0.25, al * 0.12),
        ap.translate(al * 0.25, al * 0.12),
        _stroke,
      );
      c.drawArc(
        Rect.fromCenter(
          center: ap.translate(0, al * 0.72),
          width: al * 0.7,
          height: al * 0.55,
        ),
        0.2,
        math.pi - 0.4,
        false,
        _stroke,
      );
      _stroke.strokeWidth = math.max(0.6, hullH * 0.04);
      c.drawCircle(ap.translate(0, -al * 0.08), al * 0.09, _stroke);
    }

    // Deck.
    final deck = Path();
    for (var i = 0; i < n; i++) {
      final o = outline[i];
      final q = proj(o.dx, o.dy, hullH);
      i == 0 ? deck.moveTo(q.dx, q.dy) : deck.lineTo(q.dx, q.dy);
    }
    deck.close();
    _p.color = s.deck;
    c.drawPath(deck, _p);
    // Planks.
    _stroke
      ..strokeWidth = 0.7
      ..color = _shade(s.deck, -0.2);
    for (final yy in const [-0.3, -0.15, 0.0, 0.15, 0.3]) {
      final y = yy * s.beam;
      c.drawLine(proj(-h * 0.85, y, hullH), proj(h * 0.6, y, hullH), _stroke);
    }
    // Cargo hatch with its grating.
    final hatch = [
      proj(h * 0.05, -s.beam * 0.13, hullH),
      proj(h * 0.3, -s.beam * 0.13, hullH),
      proj(h * 0.3, s.beam * 0.13, hullH),
      proj(h * 0.05, s.beam * 0.13, hullH),
    ];
    _p.color = _shade(s.deck, -0.45);
    c.drawPath(Path()..addPolygon(hatch, true), _p);
    _stroke
      ..strokeWidth = 0.5
      ..color = _shade(s.deck, -0.1);
    for (final f in const [0.33, 0.66]) {
      c.drawLine(
        Offset.lerp(hatch[0], hatch[1], f)!,
        Offset.lerp(hatch[3], hatch[2], f)!,
        _stroke,
      );
      c.drawLine(
        Offset.lerp(hatch[0], hatch[3], f)!,
        Offset.lerp(hatch[1], hatch[2], f)!,
        _stroke,
      );
    }
    _stroke
      ..strokeWidth = math.max(1.4, s.beam * 0.07)
      ..color = trim;
    c.drawPath(deck, _stroke);

    // Raised decks: the forecastle at the bow and the tall stern castle.
    final cz = hullH + s.beam * 0.24;
    _raised(
      c,
      s,
      proj,
      facingOf,
      h * 0.52,
      h * 0.86,
      0.36,
      0.26,
      hullH,
      hullH + s.beam * 0.1,
      trim,
    );
    _raised(
      c,
      s,
      proj,
      facingOf,
      -h * 0.98,
      -h * 0.58,
      0.33,
      0.42,
      hullH,
      cz,
      trim,
    );
    // Stern windows, glowing warm after dark.
    if (facingOf(-1, 0) > 0.05) {
      final night = SceneLight.night;
      for (final f in const [0.25, 0.5, 0.75]) {
        final wp = proj(
          -h * 0.985,
          (f - 0.5) * 0.66 * s.beam,
          hullH + s.beam * 0.12,
        );
        final r = Rect.fromCenter(
          center: wp,
          width: s.beam * 0.13 * facingOf(-1, 0).clamp(0.3, 1.0),
          height: s.beam * 0.1,
        );
        _p.color = Color.lerp(
          const Color(0xFF1A2430),
          const Color(0xFFFFC86A),
          night,
        )!;
        c.drawRect(r, _p);
        _stroke
          ..strokeWidth = 0.6
          ..color = trim;
        c.drawRect(r, _stroke);
      }
    }
    // Bowsprit with its jib stay, and a carved figurehead.
    final spritBase = proj(h * 0.9, 0, hullH * 1.05);
    final spritTip = proj(h * 1.34, 0, hullH * 1.5);
    _stroke
      ..strokeWidth = math.max(1.4, s.beam * 0.06)
      ..color = const Color(0xFF5A3A1E);
    c.drawLine(spritBase, spritTip, _stroke);
    _p.color = s.goldTrim ? _gold : _shade(s.hull, 0.15);
    c.drawCircle(
      proj(h * 1.0, 0, hullH * 0.85),
      math.max(1.2, s.beam * 0.07),
      _p,
    );

    if (flash > 0) {
      _p.color = Color.fromRGBO(255, 255, 255, flash * 0.55);
      c.drawPath(deck, _p);
    }
    if (glow > 0) {
      _p.color = Color.fromRGBO(255, 112, 0, glow);
      c.drawPath(deck, _p);
    }

    // Everything standing on deck (masts with their sails, cannons, the
    // gun crews and the captain) is drawn back to front, so nearer things
    // overlap farther ones like real 3D.
    final mastH = View25.mastHeight(s);
    final masts = _masts(s);
    final mainMast = masts.reduce((a, b) => a.abs() < b.abs() ? a : b);
    final aft = masts.reduce(math.min);
    final across = Offset(-sh, ch * k); // sail span direction on screen
    final fwd = Offset(ch, sh * k); // bulge direction (downwind, forward)
    final back = Offset(-ch, -sh * k);
    // Sails face the viewer more or less depending on heading.
    final facing = (0.55 + 0.45 * ch.abs()).clamp(0.0, 1.0);
    final barrelLen = s.beam * 0.42;
    double depth(double x, double y) => x * sh + y * ch;
    // The skull goes on the sail nearest the viewer so it always shows.
    final skullMast = masts.reduce((a, b) => depth(a, 0) > depth(b, 0) ? a : b);
    final dark = s.sail.computeLuminance() < 0.2;
    final canvasCol = dark
        ? s.sail
        : Color.lerp(s.sail, const Color(0xFFCFC6B0), 0.3)!;

    void drawMast(double mx) {
      final base = proj(mx, 0, hullH);
      final top = base.translate(0, -mastH);
      // Shrouds: rope ladders from the rails up to the masthead.
      _stroke
        ..strokeWidth = 0.6
        ..color = const Color(0x99302010);
      for (final side in const [-1.0, 1.0]) {
        for (final dx in [-s.beam * 0.12, s.beam * 0.12]) {
          final foot = proj(mx + dx, side * _halfBeam(mx, s) * 0.96, hullH);
          c.drawLine(foot, base.translate(0, -mastH * 0.86), _stroke);
        }
      }
      if (mx == masts.reduce(math.max)) {
        // Forestay down to the bowsprit.
        c.drawLine(top.translate(0, mastH * 0.04), spritTip, _stroke);
      }
      _stroke
        ..strokeWidth = math.max(1.6, s.beam * 0.08)
        ..color = const Color(0xFF4E321A);
      c.drawLine(base, top, _stroke);
      _stroke
        ..strokeWidth = math.max(0.5, s.beam * 0.025)
        ..color = const Color(0x55FFE0B0);
      c.drawLine(base.translate(-s.beam * 0.02, 0), top, _stroke);
      final main = mx == mainMast;
      final span = s.beam * (main ? 0.95 : 0.8) * (s.masts == 1 ? 1.1 : 1);
      final ripple = 1 + 0.08 * math.sin(time * 4 + mx);
      // Lower (course) and upper (topsail) sails.
      var lower = true;
      for (final (z0, z1, w) in const [(0.22, 0.6, 1.0), (0.64, 0.9, 0.78)]) {
        final bl = base.translate(0, -mastH * z0) - across * (span * w);
        final br = base.translate(0, -mastH * z0) + across * (span * w);
        final tl = base.translate(0, -mastH * z1) - across * (span * w * 0.9);
        final tr = base.translate(0, -mastH * z1) + across * (span * w * 0.9);
        // Full sails bulge forward: they read well even when the ship is
        // seen side-on.
        final bulge = fwd * (s.beam * (0.35 + 0.55 * billow) * ripple);
        final midB = Offset.lerp(bl, br, 0.5)! + bulge * 1.4;
        final midT = Offset.lerp(tl, tr, 0.5)! + bulge * 0.6;
        final sail = Path()
          ..moveTo(tl.dx, tl.dy)
          ..quadraticBezierTo(midT.dx, midT.dy, tr.dx, tr.dy)
          ..lineTo(br.dx, br.dy)
          ..quadraticBezierTo(midB.dx, midB.dy, bl.dx, bl.dy)
          ..close();
        _p.color = _shade(canvasCol, (facing - 0.8) * 0.6);
        c.drawPath(sail, _p);
        // Soft shading on the lee half.
        final lee = Path()
          ..moveTo(Offset.lerp(tl, tr, 0.5)!.dx, Offset.lerp(tl, tr, 0.5)!.dy)
          ..lineTo(tr.dx, tr.dy)
          ..lineTo(br.dx, br.dy)
          ..quadraticBezierTo(
            Offset.lerp(midB, br, 0.5)!.dx,
            Offset.lerp(midB, br, 0.5)!.dy,
            midB.dx,
            midB.dy,
          )
          ..close();
        _p.color = const Color(0x22000000);
        c.drawPath(lee, _p);
        // Canvas panels stitched top to bottom.
        _stroke
          ..strokeWidth = 0.5
          ..color = _shade(
            canvasCol,
            dark ? 0.12 : -0.18,
          ).withValues(alpha: 0.7);
        for (final f in const [0.25, 0.5, 0.75]) {
          final top = Offset.lerp(tl, tr, f)!;
          final bot =
              Offset.lerp(bl, br, f)! +
              bulge * (1.4 * (1 - (f - 0.5).abs() * 2));
          c.drawLine(top, bot, _stroke);
        }
        _stroke
          ..strokeWidth = 1.1
          ..color = s.sailTrim;
        c.drawPath(sail, _stroke);
        if (s.skullSails && mx == skullMast && lower && sh.abs() > 0.4) {
          final centre = (tl + tr + bl + br) / 4 + bulge * 0.85;
          _skull(
            c,
            centre,
            span * w * 0.32,
            // As wide as the sail looks from here.
            sh.abs(),
            dark ? const Color(0xFFEDE6D6) : const Color(0xFF1B1B1B),
            canvasCol,
          );
        }
        // Yard.
        _stroke
          ..strokeWidth = math.max(1.4, s.beam * 0.06)
          ..color = const Color(0xFF4E321A);
        c.drawLine(
          tl - across * (span * 0.08),
          tr + across * (span * 0.08),
          _stroke,
        );
        lower = false;
      }
      // Crow's nest.
      _p.color = const Color(0xFF5A3A1E);
      c.drawOval(
        Rect.fromCenter(
          center: base.translate(0, -mastH * 0.93),
          width: s.beam * 0.32,
          height: s.beam * 0.14,
        ),
        _p,
      );
      // A long pennant streams from every mast but the flag mast.
      if (mx != aft) {
        final wave = math.sin(time * 8 + mx) * (1 + 2 * billow);
        final pl = s.beam * 0.7;
        final pt = top;
        _p.color = s.sailTrim;
        c.drawPath(
          Path()
            ..moveTo(pt.dx, pt.dy)
            ..quadraticBezierTo(
              pt.dx + back.dx * pl * 0.5,
              pt.dy + back.dy * pl * 0.5 - wave,
              pt.dx + back.dx * pl,
              pt.dy + back.dy * pl + s.beam * 0.08 + wave,
            )
            ..lineTo(pt.dx, pt.dy + s.beam * 0.16)
            ..close(),
          _p,
        );
      }
    }

    final items = <(double, void Function())>[];
    for (final mx in masts) {
      items.add((depth(mx, 0), () => drawMast(mx)));
    }
    for (var n = 0; n < cannons.length; n++) {
      final g = cannons[n];
      items.add((
        depth(g.x, g.y),
        () => _cannon(c, proj, g, hullH, barrelLen, s.beam),
      ));
      if (captain != null) {
        // A gunner stands just behind each cannon.
        final gx = g.x - math.cos(g.dir) * s.beam * 0.26;
        final gy = g.y - math.sin(g.dir) * s.beam * 0.26;
        items.add((
          depth(gx, gy) + 0.01,
          () => _figure(
            c,
            proj(gx, gy, hullH),
            s.beam,
            _crewShirts[n % _crewShirts.length],
            time + n * 1.7,
            captain: false,
          ),
        ));
      }
    }
    if (captain != null) {
      // The captain commands from the stern castle.
      final capX = -h * 0.75;
      items.add((
        depth(capX, 0) + 0.02,
        () => _figure(c, proj(capX, 0, cz), s.beam, captain, time),
      ));
    }
    items.sort((a, b) => a.$1.compareTo(b.$1));
    for (final it in items) {
      it.$2();
    }
    // Stern lantern on its post; it glows after dark.
    final lp = proj(-h * 0.95, 0, cz + s.beam * 0.25);
    _stroke
      ..strokeWidth = math.max(0.8, s.beam * 0.03)
      ..color = const Color(0xFF3A2414);
    c.drawLine(proj(-h * 0.95, 0, cz), lp, _stroke);
    _p.color = s.goldTrim ? _gold : const Color(0xFF6A5A40);
    c.drawRect(
      Rect.fromCenter(center: lp, width: s.beam * 0.12, height: s.beam * 0.16),
      _p,
    );
    final night = SceneLight.night;
    if (night > 0.05) {
      for (final lx in [-h * 0.95, h * 0.8]) {
        final at = lx < 0 ? lp : proj(lx, 0, cz + s.beam * 0.25);
        final flick = 0.85 + 0.15 * math.sin(time * 11 + lx);
        _p.shader = RadialGradient(
          colors: [
            Color.fromRGBO(255, 190, 90, 0.55 * night * flick),
            const Color(0x00FFB050),
          ],
        ).createShader(Rect.fromCircle(center: at, radius: s.beam * 1.4));
        c.drawCircle(at, s.beam * 1.4, _p);
        _p.shader = null;
        _p.color = Color.fromRGBO(255, 225, 150, night);
        c.drawCircle(at, math.max(1.5, s.beam * 0.07), _p);
      }
    }
    // Skull-and-crossbones flag on the aft mast, streaming behind and
    // snapping harder the faster the ship sails.
    final ftop = proj(aft, 0, hullH).translate(0, -mastH);
    final amp = 0.8 + 2.2 * billow;
    final wave = math.sin(time * (6 + 6 * billow)) * amp;
    final wave2 = math.sin(time * (6 + 6 * billow) + 1.8) * amp;
    final fl = s.beam * (s.glow ? 0.95 : 0.62);
    final fh = fl * 0.6;
    final flag = Path()
      ..moveTo(ftop.dx, ftop.dy)
      ..cubicTo(
        ftop.dx + back.dx * fl * 0.33,
        ftop.dy + back.dy * fl * 0.33 - wave,
        ftop.dx + back.dx * fl * 0.66,
        ftop.dy + back.dy * fl * 0.66 + wave2,
        ftop.dx + back.dx * fl,
        ftop.dy + back.dy * fl + wave,
      )
      ..lineTo(ftop.dx + back.dx * fl, ftop.dy + back.dy * fl + fh + wave)
      ..cubicTo(
        ftop.dx + back.dx * fl * 0.66,
        ftop.dy + back.dy * fl * 0.66 + fh + wave2,
        ftop.dx + back.dx * fl * 0.33,
        ftop.dy + back.dy * fl * 0.33 + fh - wave,
        ftop.dx,
        ftop.dy + fh,
      )
      ..close();
    _p.color = s.flag;
    c.drawPath(flag, _p);
    if (s.goldTrim) {
      _stroke
        ..strokeWidth = 0.7
        ..color = _gold;
      c.drawPath(flag, _stroke);
    }
    final flagMid = ftop + back * fl * 0.5 + Offset(0, fh * 0.5 + wave2 * 0.5);
    final flagLight = s.flag.computeLuminance() < 0.3;
    _skull(
      c,
      flagMid,
      fh * 0.32,
      back.dx.abs().clamp(0.35, 1.0),
      flagLight ? const Color(0xFFF2EEE4) : const Color(0xFF151515),
      s.flag,
    );
    // Glints running along the gold work of a legendary ship.
    if (s.glow) {
      for (var i = 0; i < 6; i++) {
        final tw = math.sin(time * 2.6 + i * 2.1);
        if (tw < 0.55) continue;
        final o = outline[(i * n ~/ 6 + (time * 2).floor()) % n];
        final p = proj(o.dx, o.dy, hullH * 0.86);
        final r = s.beam * 0.16 * (tw - 0.55) / 0.45;
        _stroke
          ..strokeWidth = math.max(0.6, r * 0.25)
          ..color = const Color(0xFFFFF6D0);
        c.drawLine(p.translate(-r, 0), p.translate(r, 0), _stroke);
        c.drawLine(p.translate(0, -r), p.translate(0, r), _stroke);
      }
    }
  }

  static const Color _gold = Color(0xFFE8B730);

  /// A raised deck (forecastle or stern castle) between [x0] and [x1],
  /// [w0]/[w1] beams wide at each end, from deck height [z0] up to [z1].
  static void _raised(
    Canvas c,
    ShipStyle s,
    Offset Function(double, double, double) proj,
    double Function(double, double) facingOf,
    double x0,
    double x1,
    double w0,
    double w1,
    double z0,
    double z1,
    Color trim,
  ) {
    final pts = [
      Offset(x0, -w0 * s.beam),
      Offset(x1, -w1 * s.beam),
      Offset(x1, w1 * s.beam),
      Offset(x0, w0 * s.beam),
    ];
    for (var i = 0; i < 4; i++) {
      final a = pts[i], b = pts[(i + 1) % 4];
      var nx = b.dy - a.dy, ny = -(b.dx - a.dx);
      final len = math.sqrt(nx * nx + ny * ny);
      nx /= len;
      ny /= len;
      final f = facingOf(nx, ny);
      if (f <= 0.02) continue;
      final q = [
        proj(a.dx, a.dy, z0),
        proj(b.dx, b.dy, z0),
        proj(b.dx, b.dy, z1),
        proj(a.dx, a.dy, z1),
      ];
      _p.color = _shade(s.hull, f * 0.25 - 0.1);
      c.drawPath(Path()..addPolygon(q, true), _p);
      _stroke
        ..strokeWidth = math.max(0.8, s.beam * 0.04)
        ..color = trim;
      c.drawLine(q[3], q[2], _stroke);
    }
    final top = [for (final p in pts) proj(p.dx, p.dy, z1)];
    _p.color = _shade(s.deck, 0.06);
    c.drawPath(Path()..addPolygon(top, true), _p);
    _stroke
      ..strokeWidth = math.max(0.8, s.beam * 0.04)
      ..color = trim;
    c.drawPath(Path()..addPolygon(top, true), _stroke);
  }

  /// A skull over crossed bones, [r] wide, squashed sideways by [squash].
  static void _skull(
    Canvas c,
    Offset at,
    double r,
    double squash,
    Color bone,
    Color behind,
  ) {
    if (r < 1.2) return;
    c.save();
    c.translate(at.dx, at.dy);
    c.scale(squash, 1);
    _stroke
      ..strokeWidth = r * 0.28
      ..color = bone;
    c.drawLine(Offset(-r, r * 0.2), Offset(r, r * 1.3), _stroke);
    c.drawLine(Offset(r, r * 0.2), Offset(-r, r * 1.3), _stroke);
    _p.color = bone;
    c.drawCircle(Offset.zero, r * 0.62, _p);
    c.drawRect(Rect.fromLTWH(-r * 0.36, r * 0.3, r * 0.72, r * 0.42), _p);
    _p.color = behind;
    c.drawCircle(Offset(-r * 0.24, -r * 0.02), r * 0.17, _p);
    c.drawCircle(Offset(r * 0.24, -r * 0.02), r * 0.17, _p);
    c.restore();
  }

  /// A black iron barrel on a wooden carriage, pointing along [g.dir].
  static void _cannon(
    Canvas c,
    Offset Function(double, double, double) proj,
    CannonSpot g,
    double hullH,
    double len,
    double beam,
  ) {
    final dx = math.cos(g.dir), dy = math.sin(g.dir);
    // The gun kicks back along its carriage when it fires.
    final kick = beam * 0.14 * g.flash;
    final gx = g.x - dx * kick, gy = g.y - dy * kick;
    final base = proj(gx, gy, hullH + beam * 0.08);
    final tip = proj(gx + dx * len, gy + dy * len, hullH + beam * 0.12);
    // Carriage.
    _p.color = const Color(0xFF5A3A1E);
    c.drawCircle(base.translate(0, beam * 0.06), beam * 0.13, _p);
    // Barrel.
    _stroke
      ..strokeWidth = math.max(2.2, beam * 0.17)
      ..color = const Color(0xFF1C1A18);
    c.drawLine(base, tip, _stroke);
    _stroke
      ..strokeWidth = math.max(1.0, beam * 0.06)
      ..color = const Color(0xFF6A6460);
    c.drawLine(
      Offset.lerp(base, tip, 0.15)!.translate(0, -beam * 0.03),
      Offset.lerp(base, tip, 0.85)!.translate(0, -beam * 0.03),
      _stroke,
    );
    // Muzzle ring.
    _p.color = const Color(0xFF0B0A09);
    c.drawCircle(tip, math.max(1.6, beam * 0.1), _p);
    // Muzzle flash and smoke puff right after a shot.
    if (g.flash > 0) {
      final f = g.flash;
      final out = Offset(tip.dx - base.dx, tip.dy - base.dy);
      final d = out.distance == 0 ? const Offset(1, 0) : out / out.distance;
      final fc = tip + d * beam * 0.25 * f;
      _p.shader = RadialGradient(
        colors: [
          const Color(0xFFFFF3B0).withValues(alpha: f),
          const Color(0xFFFF8A2A).withValues(alpha: 0.8 * f),
          const Color(0x00FF5A1F),
        ],
        stops: const [0, 0.4, 1],
      ).createShader(Rect.fromCircle(center: fc, radius: beam * 0.55));
      c.drawCircle(fc, beam * 0.55, _p);
      _p.shader = null;
      _p.color = Color.fromRGBO(220, 220, 215, 0.55 * (1 - f));
      c.drawCircle(fc + d * beam * 0.3, beam * (0.25 + 0.3 * (1 - f)), _p);
    }
  }

  static const _crewShirts = [
    Color(0xFFE8E2D2),
    Color(0xFF9C2A22),
    Color(0xFF3A5E8C),
    Color(0xFF6B7A3A),
  ];

  /// A small pirate standing on deck: the captain (tricorn hat, coat,
  /// raised sword) or a gunner (bandana, shirt). About half a beam tall.
  static void _figure(
    Canvas c,
    Offset feet,
    double beam,
    Color coat,
    double time, {
    bool captain = true,
  }) {
    final u = beam * (captain ? 0.03 : 0.026); // figure is ~20u tall
    final bob = math.sin(time * 2) * 0.3 * u;
    c.save();
    c.translate(feet.dx, feet.dy + bob);
    // Contact shadow on the deck.
    _p.color = const Color(0x40000000);
    c.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 7 * u, height: 2.4 * u),
      _p,
    );
    // Legs.
    _p.color = const Color(0xFF2A1E14);
    c.drawRect(Rect.fromLTWH(-2.4 * u, -6 * u, 2 * u, 6 * u), _p);
    c.drawRect(Rect.fromLTWH(0.4 * u, -6 * u, 2 * u, 6 * u), _p);
    // Body.
    _p.color = coat;
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-3.4 * u, -14 * u, 6.8 * u, 8.6 * u),
        Radius.circular(2 * u),
      ),
      _p,
    );
    // Light from the upper left.
    _p.color = const Color(0x22FFFFFF);
    c.drawRect(Rect.fromLTWH(-3.4 * u, -14 * u, 2.4 * u, 8 * u), _p);
    _p.color = captain ? const Color(0xFFE8B730) : const Color(0xFF3A2414);
    c.drawRect(Rect.fromLTWH(-3.4 * u, -8.6 * u, 6.8 * u, 1.1 * u), _p);
    if (captain) {
      // Sword arm raised now and then.
      c.save();
      c.translate(3 * u, -12.5 * u);
      c.rotate(-0.9 + math.sin(time * 1.3) * 0.4);
      _p.color = coat;
      c.drawRect(Rect.fromLTWH(0, -0.9 * u, 4.6 * u, 1.8 * u), _p);
      _stroke
        ..strokeWidth = 0.8 * u
        ..color = const Color(0xFFDCE3EA);
      c.drawLine(Offset(4.6 * u, 0), Offset(10 * u, 0), _stroke);
      c.restore();
    } else {
      // Arms working the gun.
      final pull = math.sin(time * 3) * 0.8 * u;
      _p.color = const Color(0xFFD9A07A);
      c.drawRect(Rect.fromLTWH(-4.4 * u, -12 * u + pull, 1.4 * u, 4 * u), _p);
      c.drawRect(Rect.fromLTWH(3 * u, -12 * u - pull, 1.4 * u, 4 * u), _p);
    }
    // Head.
    _p.color = const Color(0xFFD9A07A);
    c.drawCircle(Offset(0, -16 * u), 2.4 * u, _p);
    if (captain) {
      _p.color = const Color(0xFF1F1612);
      c.drawOval(Rect.fromLTWH(-2 * u, -15.4 * u, 4 * u, 2.8 * u), _p);
      c.drawPath(
        Path()
          ..moveTo(-4.2 * u, -17.4 * u)
          ..quadraticBezierTo(0, -16.2 * u, 4.2 * u, -17.4 * u)
          ..lineTo(2.2 * u, -20.8 * u)
          ..lineTo(-2.2 * u, -20.8 * u)
          ..close(),
        _p,
      );
      _p.color = const Color(0xFFE8B730);
      c.drawRect(Rect.fromLTWH(-4.2 * u, -17.7 * u, 8.4 * u, 0.6 * u), _p);
    } else {
      // Red bandana.
      _p.color = const Color(0xFFC62828);
      c.drawArc(
        Rect.fromCircle(center: Offset(0, -16.3 * u), radius: 2.5 * u),
        math.pi,
        math.pi,
        true,
        _p,
      );
    }
    c.restore();
  }
}
