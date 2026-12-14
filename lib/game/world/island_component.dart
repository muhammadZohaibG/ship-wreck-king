import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../art/island_art.dart';
import '../../art/ship_25d_painter.dart';
import '../camera3d.dart';
import '../../models/region_definition.dart';
import '../ship_wreck_game.dart';
import 'world_map.dart';

/// One island, built in 3D: the beach and hills are stacks of contour
/// slices lifted off the sea plane, shaded from the sun side, with palm
/// trees and pines standing upright on top. Recorded once into a picture
/// (the lifts and billboards are fixed in sea-plane space, so the camera's
/// perspective still applies when it is replayed).
class IslandComponent extends Component with HasGameReference<ShipWreckGame> {
  IslandComponent(this.obstacle, this.region, {this.isHarbor = false})
    : super(priority: 1);

  final Obstacle obstacle;
  final RegionDefinition region;
  final bool isHarbor;
  late final Picture _picture;
  late final Picture _shallows;
  late final Path _foot;
  late final Rect _bounds;
  double _peak = 0;
  List<(Offset, double, Picture)> _props = const [];
  double _t = 0;

  @override
  Future<void> onLoad() async {
    final r = obstacle.artRadius;
    final reef = obstacle.kind == IslandKind.reef;
    _foot = IslandArt.blob(
      r * (reef ? 0.8 : 1.04),
      obstacle.seed,
      rough: reef ? 0.2 : 0.14,
    );
    if (isHarbor) {
      _shallows = IslandArt.build(
        radius: r,
        seed: 999,
        kind: IslandKind.palm,
        region: region,
        land: false,
      );
      final rec = PictureRecorder();
      final island = Island3D(
        Canvas(rec),
        r,
        999,
        IslandKind.palm,
        region,
        harbor: true,
      );
      _peak = island.draw();
      _props = island.props;
      _picture = rec.endRecording();
    } else {
      _shallows = IslandArt.build(
        radius: r,
        seed: obstacle.seed,
        kind: obstacle.kind,
        region: region,
        land: false,
      );
      final rec = PictureRecorder();
      final island = Island3D(
        Canvas(rec),
        r,
        obstacle.seed,
        obstacle.kind,
        region,
      );
      _peak = island.draw();
      _props = island.props;
      _picture = rec.endRecording();
    }
    _bounds = Rect.fromCircle(
      center: Offset(obstacle.x, obstacle.y),
      radius: r * (isHarbor ? 2.6 : 1.7) + _peak * 2,
    );
  }

  @override
  void update(double dt) => _t += dt;

  final Paint _p = Paint();
  final Paint _foam = Paint()..style = PaintingStyle.stroke;

  @override
  void render(Canvas canvas) {
    if (!game.seaView.overlaps(_bounds)) return;
    canvas.save();
    canvas.translate(obstacle.x, obstacle.y);
    canvas.drawPicture(_shallows);
    if (!isHarbor) {
      // Shadow cast on the water, away from the sun.
      final sh = SceneLight.shadow * (_peak * 0.9);
      _p.color = Color.fromRGBO(2, 16, 24, SceneLight.shadowAlpha * 0.8);
      canvas.drawPath(_foot.shift(sh), _p);
    }
    // Surf breaking around the shore.
    final k = (_t * 0.35) % 1.0;
    for (final (scale, a, w) in [
      (1.0, 0.75, 3.0),
      (1.0 + 0.14 * k, 0.55 * (1 - k), 2.0),
    ]) {
      canvas.save();
      canvas.scale(scale);
      _foam
        ..color = Color.fromRGBO(255, 255, 255, a)
        ..strokeWidth = w;
      canvas.drawPath(_foot, _foam);
      canvas.restore();
    }
    canvas.drawPicture(_picture);
    // Trees and flags stand up facing the camera, far ones first.
    final props = [..._props]
      ..sort(
        (a, b) => Camera3D.toView(
          a.$1.dx,
          a.$1.dy,
        ).dy.compareTo(Camera3D.toView(b.$1.dx, b.$1.dy).dy),
      );
    for (final (o, z, pic) in props) {
      canvas.save();
      canvas.translate(o.dx, o.dy);
      canvas.transform(Camera3D.lift(z));
      Camera3D.standUp(canvas);
      canvas.drawPicture(pic);
      canvas.restore();
    }
    canvas.restore();
  }
}

/// Builds a 3D island on [c] (centred on the origin, in sea-plane units)
/// and returns its peak height.
class Island3D {
  Island3D(
    this.c,
    this.r,
    this.seed,
    this.kind,
    this.region, {
    this.harbor = false,
  }) : rnd = math.Random(seed * 31 + 7);

  /// Where drawing goes: the terrain picture, or a prop's own picture
  /// while one is being recorded.
  Canvas c;
  final double r;

  /// Upright things (trees, flags) recorded flat-facing; the island stands
  /// them up each frame so they always face the camera.
  final List<(Offset, double, Picture)> props = [];
  final int seed;
  final IslandKind kind;
  final RegionDefinition region;

  /// The friendly harbour: a pier, a walled fort and a green flag.
  final bool harbor;
  final math.Random rnd;
  final Paint _p = Paint();

  /// Height between slices.
  static const double dz = 2.4;

  Color get _sand => Color.lerp(region.sand, const Color(0xFFC9B48C), 0.45)!;
  Color get _grass => Color.lerp(region.foliage, const Color(0xFF3F7A33), 0.5)!;

  void _slice(Path path, double z, Color base, {double light = 1}) {
    final b = path.getBounds();
    // Light comes from the far left; the right/near flanks are in shade.
    _p.shader = Gradient.linear(
      Offset(b.left, b.top + b.height * 0.2),
      Offset(b.right, b.bottom),
      [
        Color.lerp(base, const Color(0xFFFFF4D6), 0.16 * light)!,
        base,
        Color.lerp(base, const Color(0xFF06121A), 0.38 * light)!,
      ],
      const [0, 0.45, 1],
    );
    c.save();
    c.transform(Camera3D.lift(z));
    c.drawPath(path, _p);
    c.restore();
    _p.shader = null;
  }

  double draw() => switch (kind) {
    IslandKind.reef => _reef(),
    IslandKind.rocky => _rocky(),
    IslandKind.palm => _palmIsland(),
    IslandKind.castle => _castleIsland(),
  };

  // Dome profile: slice scale at height fraction u.
  static double _dome(double u) =>
      math.pow(math.cos(u * math.pi / 2), 0.7).toDouble();

  /// A wide, flat island with a green meadow, made to carry a castle at its
  /// centre. Palms and rocks ring the shore; the middle is left clear.
  double _castleIsland() {
    final beachH = r * 0.05, lawnH = r * 0.04;
    final beachN = math.max(2, (beachH / dz).ceil());
    for (var i = 0; i <= beachN; i++) {
      final u = i / beachN;
      _slice(
        IslandArt.blob(r * (1.04 - 0.05 * u), seed),
        beachH * u,
        Color.lerp(
          Color.lerp(_sand, const Color(0xFF4A3D2A), 0.55)!,
          _sand,
          u,
        )!,
        light: 0.6,
      );
    }
    // The meadow: two flat grass steps.
    final dark = Color.lerp(_grass, const Color(0xFF0B2A12), 0.35)!;
    final light = Color.lerp(_grass, const Color(0xFFDDF08A), 0.18)!;
    for (var i = 0; i < 3; i++) {
      _slice(
        IslandArt.blob(r * (0.84 - 0.06 * i), seed + 1, rough: 0.1),
        beachH + lawnH * (i + 1) / 3,
        Color.lerp(dark, light, i / 2)!,
      );
    }
    final items = <(Offset, bool, double)>[];
    for (var i = 0; i < 9; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      items.add((
        Offset(math.cos(a), math.sin(a)) * r * (0.7 + rnd.nextDouble() * 0.2),
        true,
        26 + rnd.nextDouble() * 14,
      ));
    }
    for (var i = 0; i < 5; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      items.add((
        Offset(math.cos(a), math.sin(a)) * r * (0.88 + rnd.nextDouble() * 0.06),
        false,
        r * (0.04 + rnd.nextDouble() * 0.03),
      ));
    }
    items.sort((a, b) => a.$1.dy.compareTo(b.$1.dy));
    for (final (o, tree, size) in items) {
      if (tree) {
        _palm(o, beachH + lawnH, size, rnd.nextDouble() * 2 - 1);
      } else {
        _boulder(o, beachH, size);
      }
    }
    return beachH + lawnH + 40;
  }

  double _palmIsland() {
    final beachH = r * 0.07, hillH = r * 0.42;
    // Beach: wet dark sand at the water rising to dry sand.
    final beachN = math.max(2, (beachH / dz).ceil());
    for (var i = 0; i <= beachN; i++) {
      final u = i / beachN;
      _slice(
        IslandArt.blob(r * (1.04 - 0.05 * u), seed),
        beachH * u,
        Color.lerp(
          Color.lerp(_sand, const Color(0xFF4A3D2A), 0.55)!,
          _sand,
          u,
        )!,
        light: 0.6,
      );
    }
    // A few rocks on the sand.
    for (var i = 0; i < 3; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      _boulder(
        Offset(math.cos(a), math.sin(a)) * r * 0.86,
        beachH,
        r * (0.05 + rnd.nextDouble() * 0.04),
      );
    }
    // Grassy hill.
    final n = (hillH / dz).ceil();
    final dark = Color.lerp(_grass, const Color(0xFF0B2A12), 0.45)!;
    final light = Color.lerp(_grass, const Color(0xFFDDF08A), 0.25)!;
    for (var i = 0; i <= n; i++) {
      final u = i / n;
      final s = 0.8 * _dome(u);
      if (s < 0.1) break;
      // Low-poly terraces: colour steps every few slices.
      final band = (u * 6).floor() / 6;
      _slice(
        IslandArt.blob(r * s, seed + 1, rough: 0.18),
        beachH + hillH * u,
        Color.lerp(dark, light, band)!,
      );
    }
    // Trees standing on the slopes, far to near.
    final trees = <(Offset, double, double)>[];
    final count = 3 + (r / 35).floor() + rnd.nextInt(2);
    for (var i = 0; i < count; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final d = math.sqrt(rnd.nextDouble()) * r * 0.62;
      trees.add((
        Offset(math.cos(a) * d, math.sin(a) * d),
        _hillZ(d, beachH, hillH),
        26 + rnd.nextDouble() * 16,
      ));
    }
    if (harbor) {
      // Keep the hilltop clear for the fort.
      trees.removeWhere((t) => t.$1.distance < r * 0.42);
      _pier(beachH);
    }
    trees.sort((a, b) => a.$1.dy.compareTo(b.$1.dy));
    final fortZ = _hillZ(r * 0.3, beachH, hillH);
    var fortDrawn = !harbor;
    for (final (o, z, h) in trees) {
      if (!fortDrawn && o.dy > 0) {
        _fort(fortZ);
        fortDrawn = true;
      }
      _palm(o, z, h, rnd.nextDouble() * 2 - 1);
    }
    if (!fortDrawn) _fort(fortZ);
    return beachH + hillH + 40;
  }

  /// Wooden pier on stilts running out into the water.
  void _pier(double beachH) {
    const deckZ = 5.0;
    const wood = Color(0xFF9B6A3A), dark = Color(0xFF5E3A1C);
    for (final rect in [
      Rect.fromLTWH(r * 0.55, r * 0.3, r * 0.95, 16),
      Rect.fromLTWH(r * 1.2, r * 0.3, 16, r * 0.75),
    ]) {
      // Stilts.
      for (final p in [
        rect.topLeft,
        rect.topRight,
        rect.bottomLeft,
        rect.bottomRight,
        rect.center,
      ]) {
        for (var z = 0.0; z < deckZ; z += 1.5) {
          c.save();
          c.transform(Camera3D.lift(z));
          _p.color = dark;
          c.drawCircle(p, 2.4, _p);
          c.restore();
        }
      }
      // Deck with planks, slightly thick.
      for (final z in [deckZ - 1.5, deckZ]) {
        c.save();
        c.transform(Camera3D.lift(z));
        _p.color = z < deckZ ? dark : wood;
        c.drawRect(rect, _p);
        if (z == deckZ) {
          _p
            ..color = const Color(0xFF6E4524)
            ..strokeWidth = 1;
          if (rect.width > rect.height) {
            for (var x = rect.left; x < rect.right; x += 5) {
              c.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), _p);
            }
          } else {
            for (var y = rect.top; y < rect.bottom; y += 5) {
              c.drawLine(Offset(rect.left, y), Offset(rect.right, y), _p);
            }
          }
        }
        c.restore();
      }
    }
    // Crates on the pier.
    for (var i = 0; i < 3; i++) {
      final o = Offset(r * 0.7 + i * 14, r * 0.3 + 3);
      for (var z = 0.0; z <= 8; z += 1.5) {
        c.save();
        c.transform(Camera3D.lift(deckZ + z));
        _p.color = z >= 7.5 ? const Color(0xFFD9AE6B) : const Color(0xFF8A5E30);
        c.drawRect(Rect.fromLTWH(o.dx, o.dy, 9, 9), _p);
        c.restore();
      }
    }
  }

  /// A walled stone fort on the hilltop with red roofs and a flag.
  void _fort(double z0) {
    final fort = Rect.fromCenter(
      center: Offset(-r * 0.05, -r * 0.05),
      width: r * 0.7,
      height: r * 0.55,
    );
    const wallH = 18.0;
    for (var z = 0.0; z <= wallH; z += dz) {
      final u = z / wallH;
      final col = Color.lerp(
        const Color(0xFF6E6250),
        const Color(0xFFCDBD9E),
        u,
      )!;
      _slice(Path()..addRect(fort), z0 + z, col);
      for (final k in [
        fort.topLeft,
        fort.topRight,
        fort.bottomLeft,
        fort.bottomRight,
      ]) {
        _slice(
          Path()..addOval(Rect.fromCircle(center: k, radius: 9)),
          z0 + z * 1.2,
          col,
        );
      }
    }
    // Courtyard and battlements.
    c.save();
    c.transform(Camera3D.lift(z0 + wallH));
    _p.color = const Color(0xFF8E7E64);
    c.drawRect(fort.deflate(6), _p);
    c.restore();
    // Houses with red roofs inside the walls.
    for (var i = 0; i < 3; i++) {
      final h = Rect.fromLTWH(
        fort.left + 8 + i * fort.width * 0.28,
        fort.top + 10,
        fort.width * 0.22,
        fort.height * 0.4,
      );
      for (var z = 0.0; z <= 12; z += dz) {
        _slice(
          Path()..addRect(h.deflate(z * 0.25)),
          z0 + wallH + z,
          z < 7 ? const Color(0xFFE8DCC0) : const Color(0xFFC0503A),
        );
      }
    }
    // Flag on the corner tower.
    _standing(fort.topRight, z0 + wallH * 1.2, () {
      _p.color = const Color(0xFF5E3A1C);
      c.drawRect(const Rect.fromLTWH(-1, -30, 2, 30), _p);
      _p.color = const Color(0xFF1F8F4E);
      c.drawRect(const Rect.fromLTWH(1, -30, 18, 11), _p);
      _p.color = const Color(0xFFFFFFFF);
      c.drawCircle(const Offset(10, -24.5), 3, _p);
    });
  }

  /// Ground height at distance [d] from the centre of a palm island.
  double _hillZ(double d, double beachH, double hillH) {
    final rho = (d / (r * 0.8)).clamp(0.0, 1.0);
    if (rho >= 1) return beachH;
    // Invert the dome: cos(u·π/2)^0.7 = rho.
    final u = math.acos(math.pow(rho, 1 / 0.7).toDouble()) * 2 / math.pi;
    return beachH + hillH * u * 0.92;
  }

  double _rocky() {
    final beachH = r * 0.04, cragH = r * 0.85;
    for (var i = 0; i <= 2; i++) {
      _slice(
        IslandArt.blob(r * (1.04 - 0.03 * i), seed),
        beachH * i / 2,
        Color.lerp(_sand, const Color(0xFF4A3D2A), 0.5 - 0.2 * i)!,
        light: 0.6,
      );
    }
    final n = (cragH / dz).ceil();
    const rockDark = Color(0xFF4C4A46), rockLight = Color(0xFFA9A49A);
    final moss = Color.lerp(_grass, rockDark, 0.35)!;
    for (var i = 0; i <= n; i++) {
      final u = i / n;
      final s = 0.86 * math.pow(1 - u, 0.55).toDouble();
      if (s < 0.08) break;
      // Ledges: the outline changes every few slices, like rock strata.
      final strata = (u * 7).floor();
      final base = u < 0.22
          ? Color.lerp(moss, rockDark, u / 0.22)!
          : Color.lerp(rockDark, rockLight, ((strata / 7) + 0.1).clamp(0, 1))!;
      _slice(
        IslandArt.blob(r * s, seed + 3 + strata, rough: 0.22, points: 14),
        beachH + cragH * u,
        base,
      );
    }
    // Pines around the foot of the crag.
    final trees = <(Offset, double)>[];
    for (var i = 0; i < 2 + (r / 50).floor(); i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      trees.add((
        Offset(math.cos(a), math.sin(a)) * r * 0.78,
        18 + rnd.nextDouble() * 10,
      ));
    }
    trees.sort((a, b) => a.$1.dy.compareTo(b.$1.dy));
    for (final (o, h) in trees) {
      _pine(o, beachH + r * 0.05, h);
    }
    return beachH + cragH;
  }

  double _reef() {
    final rocks = <(Offset, double)>[];
    for (var i = 0; i < 5; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final d = rnd.nextDouble() * r * 0.55;
      rocks.add((
        Offset(math.cos(a) * d, math.sin(a) * d),
        r * (0.2 + rnd.nextDouble() * 0.25),
      ));
    }
    rocks.sort((a, b) => a.$1.dy.compareTo(b.$1.dy));
    var peak = 0.0;
    for (final (o, rr) in rocks) {
      peak = math.max(peak, _boulder(o, 0, rr, tall: 0.9));
    }
    return peak;
  }

  /// A rounded rock standing on height [z0]; returns its top height.
  double _boulder(Offset o, double z0, double rr, {double tall = 0.7}) {
    final h = rr * tall;
    final n = math.max(3, (h / dz).ceil());
    final s0 = seed + o.dx.round();
    for (var i = 0; i <= n; i++) {
      final u = i / n;
      final s = math.sqrt(1 - u * u * 0.85);
      _slice(
        IslandArt.blob(rr * s, s0, points: 10, rough: 0.2).shift(o),
        z0 + h * u,
        Color.lerp(const Color(0xFF55595A), const Color(0xFFB0B5B3), u)!,
      );
    }
    return z0 + h;
  }

  void _standing(Offset o, double z, void Function() draw) {
    // Contact shadow on the ground, cast away from the sun.
    c.save();
    c.translate(o.dx, o.dy);
    c.transform(Camera3D.lift(z));
    _p.color = const Color(0x40061008);
    c.drawOval(
      Rect.fromCenter(center: const Offset(6, 3), width: 22, height: 10),
      _p,
    );
    c.restore();
    final terrain = c;
    final rec = PictureRecorder();
    c = Canvas(rec);
    draw();
    c = terrain;
    props.add((o, z, rec.endRecording()));
  }

  /// A palm tree standing upright: curved ringed trunk and drooping fronds.
  void _palm(Offset o, double z, double h, double lean) {
    _standing(o, z, () {
      final top = Offset(lean * h * 0.35, -h);
      final trunk = Path()
        ..moveTo(-2.4, 0)
        ..quadraticBezierTo(
          lean * h * 0.05 - 1.6,
          -h * 0.55,
          top.dx - 1.2,
          top.dy,
        )
        ..lineTo(top.dx + 1.2, top.dy)
        ..quadraticBezierTo(lean * h * 0.05 + 1.6, -h * 0.55, 2.4, 0)
        ..close();
      _p.color = const Color(0xFF7A5230);
      c.drawPath(trunk, _p);
      _p.color = const Color(0xFF5A3A20);
      for (var k = 1; k < 7; k++) {
        final f = k / 7;
        final x = lean * h * 0.35 * f * f, y = -h * f;
        c.drawLine(
          Offset(x - 2, y),
          Offset(x + 2, y + 0.6),
          _p..strokeWidth = 0.8,
        );
      }
      // Fronds: back ones dark, front ones light.
      for (var pass = 0; pass < 2; pass++) {
        for (var k = 0; k < 6; k++) {
          final a = k / 6 * math.pi * 2 + lean;
          final dx = math.cos(a), back = math.sin(a) < 0;
          if (back != (pass == 0)) continue;
          final len = h * 0.55;
          final end = top + Offset(dx * len, len * 0.32 + (back ? -2 : 3));
          final mid = top + Offset(dx * len * 0.5, -len * 0.22);
          final frond = Path()
            ..moveTo(top.dx, top.dy)
            ..quadraticBezierTo(mid.dx, mid.dy - 3, end.dx, end.dy)
            ..quadraticBezierTo(mid.dx, mid.dy + 3, top.dx, top.dy + 1.5)
            ..close();
          _p.color = back
              ? const Color(0xFF1F6B2E)
              : (k.isEven ? const Color(0xFF3E9A40) : const Color(0xFF5CB84F));
          c.drawPath(frond, _p);
        }
      }
      _p.color = const Color(0xFF6D4C1E);
      c.drawCircle(top + const Offset(-1.5, 2), 2.2, _p);
      c.drawCircle(top + const Offset(1.8, 2.4), 2.0, _p);
    });
  }

  /// A dark pine: stacked triangles on a short trunk.
  void _pine(Offset o, double z, double h) {
    _standing(o, z, () {
      _p.color = const Color(0xFF5A3A20);
      c.drawRect(Rect.fromLTWH(-1.5, -h * 0.25, 3, h * 0.25), _p);
      for (var k = 0; k < 3; k++) {
        final y0 = -h * (0.2 + k * 0.25), w = h * (0.32 - k * 0.07);
        final tri = Path()
          ..moveTo(-w, y0)
          ..lineTo(0, y0 - h * 0.42)
          ..lineTo(w, y0)
          ..close();
        _p.color = const Color(0xFF1E4A2A);
        c.drawPath(tri, _p);
        _p.color = const Color(0xFF2F6B3A);
        c.drawPath(
          Path()
            ..moveTo(-w, y0)
            ..lineTo(0, y0 - h * 0.42)
            ..lineTo(0, y0)
            ..close(),
          _p,
        );
      }
    });
  }
}

class SeagullFlock extends Component with HasGameReference<ShipWreckGame> {
  SeagullFlock(this.count, this.cx, this.cy) : super(priority: 520);

  final int count;
  final double cx, cy;
  double _t = 0;
  final Paint _wing = Paint()
    ..color = const Color(0xFFFFFFFF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.4
    ..strokeCap = StrokeCap.round;
  final Paint _shadow = Paint()
    ..color = const Color(0x33000000)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.2
    ..strokeCap = StrokeCap.round;

  @override
  void update(double dt) => _t += dt;

  @override
  void render(Canvas canvas) {
    final p = game.player;
    final ox = p.motion.x * 0.6 + cx * 0.4, oy = p.motion.y * 0.6 + cy * 0.4;
    for (var i = 0; i < count; i++) {
      final a = _t * (0.25 + i * 0.04) + i * 2.1;
      final r = 180.0 + i * 45;
      final x = ox + math.cos(a) * r, y = oy + math.sin(a) * r * 0.7;
      final flap = math.sin(_t * 8 + i) * 4;
      final heading = a + math.pi / 2;
      for (final (paint, off) in [(_shadow, 26.0), (_wing, 0.0)]) {
        canvas.save();
        canvas.translate(x + off * 0.6, y + off);
        canvas.rotate(heading);
        final path = Path()
          ..moveTo(-7, -7 - flap * 0.4)
          ..quadraticBezierTo(-3, -2, 0, 0)
          ..quadraticBezierTo(-3, 2, -7, 7 + flap * 0.4);
        canvas.drawPath(path, paint);
        canvas.restore();
      }
    }
  }
}
