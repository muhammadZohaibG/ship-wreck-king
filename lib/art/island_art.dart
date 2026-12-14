import 'dart:math' as math;
import 'dart:ui';

import '../models/region_definition.dart';

enum IslandKind { palm, rocky, reef, castle }

/// Procedurally drawn islands. Each island is recorded into a [Picture]
/// once, centred on the origin.
/// Muted, natural colours: real sand, real foliage, real shallows.
Color _natural(Color c, {double desat = 0.3, double dark = 0.1}) {
  final g = (c.r * 0.3 + c.g * 0.59 + c.b * 0.11);
  final gray = Color.from(alpha: c.a, red: g, green: g, blue: g);
  return Color.lerp(
    Color.lerp(c, gray, desat)!,
    const Color(0xFF000000),
    dark,
  )!;
}

Color _shallow(RegionDefinition r) =>
    _natural(r.shallowWater, desat: 0.4, dark: 0.22);
Color _sand(RegionDefinition r) =>
    _natural(Color.lerp(r.sand, const Color(0xFFC9B48C), 0.4)!, desat: 0.2);
Color _foliage(RegionDefinition r) => _natural(
  Color.lerp(r.foliage, const Color(0xFF2F5A2A), 0.45)!,
  desat: 0.25,
);

class IslandArt {
  IslandArt._();

  static Path blob(double r, int seed, {int points = 26, double rough = 0.14}) {
    final rnd = math.Random(seed);
    final p1 = rnd.nextDouble() * 6, p2 = rnd.nextDouble() * 6;
    final k1 = 2 + rnd.nextInt(2), k2 = 4 + rnd.nextInt(3);
    final path = Path();
    for (var i = 0; i <= points; i++) {
      final a = i / points * math.pi * 2;
      final rr =
          r *
          (1 +
              rough * math.sin(a * k1 + p1) +
              rough * 0.5 * math.sin(a * k2 + p2));
      final pt = Offset(math.cos(a) * rr, math.sin(a) * rr);
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    return path..close();
  }

  static Picture build({
    required double radius,
    required int seed,
    required IslandKind kind,
    required RegionDefinition region,
    bool shallows = true,
    bool land = true,
  }) {
    final rec = PictureRecorder();
    final c = Canvas(rec);
    final rnd = math.Random(seed * 31 + 7);
    final shallow = _shallow(region);
    if (shallows) {
      // Shallow-water halo.
      c.drawPath(
        blob(radius * 1.45, seed, rough: 0.1),
        Paint()..color = shallow.withValues(alpha: 0.45),
      );
      c.drawPath(
        blob(radius * 1.22, seed, rough: 0.12),
        Paint()..color = shallow.withValues(alpha: 0.75),
      );
      // Surf line.
      c.drawPath(
        blob(radius * 1.08, seed),
        Paint()
          ..color = const Color(0xCCFFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
    }
    if (!land) return rec.endRecording();

    if (kind == IslandKind.reef) {
      final rock = Paint()..color = const Color(0xFF7D8A8F);
      final rockHi = Paint()..color = const Color(0xFFA7B4B8);
      for (var i = 0; i < 5; i++) {
        final a = rnd.nextDouble() * math.pi * 2;
        final d = rnd.nextDouble() * radius * 0.55;
        final rr = radius * (0.25 + rnd.nextDouble() * 0.3);
        final o = Offset(math.cos(a) * d, math.sin(a) * d);
        c.drawPath(
          blob(
            rr,
            seed + i,
            points: 9,
            rough: 0.2,
          ).shift(o + const Offset(3, 4)),
          Paint()..color = const Color(0x55000000),
        );
        c.drawPath(blob(rr, seed + i, points: 9, rough: 0.2).shift(o), rock);
        c.drawPath(
          blob(
            rr * 0.55,
            seed + i,
            points: 7,
            rough: 0.2,
          ).shift(o - Offset(rr * 0.2, rr * 0.25)),
          rockHi,
        );
      }
      return rec.endRecording();
    }

    // Wet sand then dry sand.
    c.drawPath(
      blob(radius * 1.04, seed),
      Paint()..color = Color.lerp(_sand(region), const Color(0xFF6B5532), 0.3)!,
    );
    c.drawPath(blob(radius, seed), Paint()..color = _sand(region));
    // Sand speckles.
    final speck = Paint()
      ..color = Color.lerp(_sand(region), const Color(0xFFFFFFFF), 0.35)!;
    for (var i = 0; i < 18; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final d = radius * (0.75 + rnd.nextDouble() * 0.2);
      c.drawCircle(Offset(math.cos(a) * d, math.sin(a) * d), 1.3, speck);
    }

    if (kind == IslandKind.rocky) {
      final rock = Paint()..color = const Color(0xFF8C8A84);
      final dark = Paint()..color = const Color(0xFF5E5C57);
      c.drawPath(blob(radius * 0.7, seed + 3, rough: 0.2), dark);
      c.drawPath(
        blob(radius * 0.6, seed + 3, rough: 0.2).shift(const Offset(-3, -4)),
        rock,
      );
      c.drawPath(
        blob(
          radius * 0.3,
          seed + 5,
          rough: 0.2,
        ).shift(Offset(-radius * 0.15, -radius * 0.2)),
        Paint()..color = const Color(0xFFB5B2AA),
      );
      // A few shrubs.
      for (var i = 0; i < 3; i++) {
        final a = rnd.nextDouble() * math.pi * 2;
        final o = Offset(math.cos(a), math.sin(a)) * radius * 0.65;
        c.drawCircle(o, radius * 0.1, Paint()..color = _foliage(region));
      }
      return rec.endRecording();
    }

    // Grass with darker rim.
    final darkFoliage = Color.lerp(
      _foliage(region),
      const Color(0xFF0B2A12),
      0.35,
    )!;
    c.drawPath(
      blob(radius * 0.74, seed + 1, rough: 0.18),
      Paint()..color = darkFoliage,
    );
    c.drawPath(
      blob(radius * 0.68, seed + 1, rough: 0.18),
      Paint()..color = _foliage(region),
    );
    c.drawPath(
      blob(
        radius * 0.4,
        seed + 2,
        rough: 0.2,
      ).shift(Offset(-radius * 0.12, -radius * 0.14)),
      Paint()
        ..color = Color.lerp(_foliage(region), const Color(0xFFFFFF88), 0.18)!,
    );
    // Rocks on the beach.
    for (var i = 0; i < 3; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final o = Offset(math.cos(a), math.sin(a)) * radius * 0.86;
      final rr = radius * (0.06 + rnd.nextDouble() * 0.05);
      c.drawCircle(
        o + const Offset(1.5, 2),
        rr,
        Paint()..color = const Color(0x44000000),
      );
      c.drawCircle(o, rr, Paint()..color = const Color(0xFF8E8C86));
    }
    // Palm trees.
    final palms = 2 + (radius / 40).floor() + rnd.nextInt(2);
    for (var i = 0; i < palms; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final d = rnd.nextDouble() * radius * 0.5;
      palm(
        c,
        Offset(math.cos(a) * d, math.sin(a) * d),
        15 + rnd.nextDouble() * 9,
        rnd.nextDouble() * 6,
      );
    }
    return rec.endRecording();
  }

  /// A palm tree seen from above (trunk leans, fronds radiate).
  static void palm(Canvas c, Offset at, double size, double rot) {
    final lean = Offset(math.cos(rot), math.sin(rot)) * size * 0.35;
    c.drawLine(
      at,
      at + lean,
      Paint()
        ..color = const Color(0xFF7A5230)
        ..strokeWidth = size * 0.18
        ..strokeCap = StrokeCap.round,
    );
    final top = at + lean;
    final shadow = Paint()..color = const Color(0x33000000);
    final leaf = Paint()..color = const Color(0xFF2E8B3A);
    final leafHi = Paint()..color = const Color(0xFF5CC25E);
    for (var pass = 0; pass < 2; pass++) {
      for (var k = 0; k < 7; k++) {
        final a = rot + k / 7 * math.pi * 2;
        c.save();
        c.translate(top.dx + (pass == 0 ? 5 : 0), top.dy + (pass == 0 ? 7 : 0));
        c.rotate(a);
        final frond = Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(size * 0.5, -size * 0.28, size, 0)
          ..quadraticBezierTo(size * 0.5, size * 0.12, 0, 0)
          ..close();
        c.drawPath(frond, pass == 0 ? shadow : (k.isEven ? leaf : leafHi));
        c.restore();
      }
    }
    c.drawCircle(top, size * 0.12, Paint()..color = const Color(0xFF6D4C1E));
    c.drawCircle(
      top + const Offset(2, 1),
      size * 0.07,
      Paint()..color = const Color(0xFF8D6E2E),
    );
  }

  /// The friendly harbour: an island with a wooden pier, a fort and a flag.
  static Picture harbor(RegionDefinition region, double radius) {
    final rec = PictureRecorder();
    final c = Canvas(rec);
    c.drawPicture(
      build(radius: radius, seed: 999, kind: IslandKind.palm, region: region),
    );
    final wood = Paint()..color = const Color(0xFF9B6A3A);
    final woodDark = Paint()..color = const Color(0xFF5E3A1C);
    // Pier extending south-east into the water.
    for (final (dx, dy, w, h) in [
      (radius * 0.55, radius * 0.3, radius * 0.95, 16.0),
      (radius * 1.2, radius * 0.3, 16.0, radius * 0.75),
    ]) {
      final r = Rect.fromLTWH(dx, dy, w, h);
      c.drawRect(
        r.shift(const Offset(3, 4)),
        Paint()..color = const Color(0x44000000),
      );
      c.drawRect(r, wood);
      final plank = Paint()
        ..color = const Color(0xFF6E4524)
        ..strokeWidth = 1;
      if (w > h) {
        for (var x = r.left; x < r.right; x += 5) {
          c.drawLine(Offset(x, r.top), Offset(x, r.bottom), plank);
        }
      } else {
        for (var y = r.top; y < r.bottom; y += 5) {
          c.drawLine(Offset(r.left, y), Offset(r.right, y), plank);
        }
      }
      for (final p in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) {
        c.drawCircle(p, 3, woodDark);
      }
    }
    // Fort.
    final fort = Rect.fromCenter(
      center: Offset(-radius * 0.05, -radius * 0.05),
      width: radius * 0.7,
      height: radius * 0.55,
    );
    c.drawRect(
      fort.shift(const Offset(5, 6)),
      Paint()..color = const Color(0x55000000),
    );
    c.drawRect(fort, Paint()..color = const Color(0xFFB9A88A));
    c.drawRect(fort.deflate(6), Paint()..color = const Color(0xFF8E7E64));
    for (final corner in [
      fort.topLeft,
      fort.topRight,
      fort.bottomLeft,
      fort.bottomRight,
    ]) {
      c.drawCircle(corner, 9, Paint()..color = const Color(0xFFCDBD9E));
      c.drawCircle(corner, 5, Paint()..color = const Color(0xFF7A6B53));
    }
    // Roofs of houses.
    for (var i = 0; i < 3; i++) {
      final r = Rect.fromLTWH(
        fort.left + 8 + i * fort.width * 0.28,
        fort.top + 10,
        fort.width * 0.22,
        fort.height * 0.4,
      );
      c.drawRect(r, Paint()..color = const Color(0xFFC0503A));
      c.drawLine(
        Offset(r.left, r.center.dy),
        Offset(r.right, r.center.dy),
        Paint()
          ..color = const Color(0xFF8A3020)
          ..strokeWidth = 1.5,
      );
    }
    // Friendly flag (green with white anchor).
    final pole = fort.topRight + const Offset(-4, 4);
    c.drawCircle(pole, 2.5, woodDark);
    final flag = Rect.fromLTWH(pole.dx, pole.dy - 1, 20, 13);
    c.drawRect(flag, Paint()..color = const Color(0xFF1F8F4E));
    c.drawCircle(flag.center, 3.5, Paint()..color = const Color(0xFFFFFFFF));
    // Crates & barrels on the pier.
    for (var i = 0; i < 3; i++) {
      final o = Offset(radius * 0.7 + i * 14, radius * 0.3 + 3);
      c.drawRect(
        Rect.fromLTWH(o.dx, o.dy, 9, 9),
        Paint()..color = const Color(0xFFC79A5B),
      );
      c.drawRect(
        Rect.fromLTWH(o.dx, o.dy, 9, 9),
        Paint()
          ..color = const Color(0xFF6E4524)
          ..style = PaintingStyle.stroke,
      );
    }
    return rec.endRecording();
  }
}
