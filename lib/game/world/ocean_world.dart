import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/components.dart';

import '../../art/ship_25d_painter.dart';
import '../../data/ocean_graph.dart';
import '../camera3d.dart';
import '../components/sky_backdrop.dart';

import '../../models/region_definition.dart';
import '../ship_wreck_game.dart';
import 'world_map.dart';

/// Procedural sea: base colour, drifting light patches, animated wave
/// glints, and darker rough water beyond the map edge. Only the visible
/// area is drawn.
class WaterComponent extends Component with HasGameReference<ShipWreckGame> {
  WaterComponent(this.region, this.map) : super(priority: 0);

  final RegionDefinition region;
  final WorldMap map;
  double _t = 0;
  final Paint _base = Paint();

  @override
  void update(double dt) => _t += dt;

  @override
  void render(Canvas canvas) {
    final view = game.seaView.inflate(40);
    // Deep ocean: darker and richer than the region tint.
    _base.color = Color.lerp(region.deepWater, const Color(0xFF07203A), 0.7)!;
    canvas.drawRect(view, _base);
    // Faceted low-poly swell, lit by the sun.
    _lowPoly(canvas, view);
    _whitecaps(canvas, view);
    if (game.quality > 0) _glitter(canvas, view);

    // The edge of the map disappears into a bank of cloud and sea fog.
    final s = map.size;
    if (view.left < _fogIn ||
        view.top < _fogIn ||
        view.right > s - _fogIn ||
        view.bottom > s - _fogIn) {
      _cloudBank(canvas, view, s);
    }
  }

  /// Fog starts this far inside the map edge.
  static const double _fogIn = 320;
  static const double _fogOut = 260;
  static const double _puffGap = 150;

  final Paint _fog = Paint();
  final List<Picture> _puffs = [];
  int _puffKey = -1;
  Color _fogColor = const Color(0xFFDDE8EE);

  /// Fog thickening over the last stretch of sea, then billowing clouds
  /// standing along the boundary so nothing beyond it shows.
  void _cloudBank(Canvas canvas, Rect view, double s) {
    _refreshPuffs();
    final fog = _fogColor, clear = fog.withValues(alpha: 0);
    final colors = [clear, fog.withValues(alpha: 0.85), fog];
    const stops = [0.0, 0.62, 1.0];
    final v = view.inflate(200);
    // One band per side, fading from the open sea out into the fog. A side
    // with a gate has a gap in its band.
    for (final (side, r, from, to) in [
      (
        Compass.west,
        Rect.fromLTRB(v.left, v.top, _fogIn, v.bottom),
        const Offset(_fogIn, 0),
        const Offset(-_fogOut, 0),
      ),
      (
        Compass.east,
        Rect.fromLTRB(s - _fogIn, v.top, v.right, v.bottom),
        Offset(s - _fogIn, 0),
        Offset(s + _fogOut, 0),
      ),
      (
        Compass.north,
        Rect.fromLTRB(v.left, v.top, v.right, _fogIn),
        const Offset(0, _fogIn),
        const Offset(0, -_fogOut),
      ),
      (
        Compass.south,
        Rect.fromLTRB(v.left, s - _fogIn, v.right, v.bottom),
        Offset(0, s - _fogIn),
        Offset(0, s + _fogOut),
      ),
    ]) {
      if (r.width <= 0 || r.height <= 0) continue;
      _fog.shader = Gradient.linear(from, to, colors, stops, TileMode.clamp);
      final gate = map.gateOn(side);
      if (gate == null) {
        canvas.drawRect(r, _fog);
        continue;
      }
      // Leave the opening clear.
      final vertical = side == Compass.west || side == Compass.east;
      final c = vertical ? gate.y : gate.x;
      final lo = c - SeaGate.halfWidth, hi = c + SeaGate.halfWidth;
      if (vertical) {
        canvas.drawRect(Rect.fromLTRB(r.left, r.top, r.right, lo), _fog);
        canvas.drawRect(Rect.fromLTRB(r.left, hi, r.right, r.bottom), _fog);
      } else {
        canvas.drawRect(Rect.fromLTRB(r.left, r.top, lo, r.bottom), _fog);
        canvas.drawRect(Rect.fromLTRB(hi, r.top, r.right, r.bottom), _fog);
      }
    }
    _fog.shader = null;

    // Two staggered rows of cloud puffs just outside the boundary,
    // far ones first.
    final spots = <(double, double, int)>[];
    void edge(bool vertical, double at, double out, Compass side) {
      final gate = map.gateOn(side);
      final lo = vertical ? v.top : v.left, hi = vertical ? v.bottom : v.right;
      for (var row = 0; row < 2; row++) {
        final d = out * (70 + row * 170);
        final shift = row * _puffGap / 2;
        for (
          var i = ((lo - shift) / _puffGap).floor();
          i <= ((hi - shift) / _puffGap).ceil();
          i++
        ) {
          final h = (i * 92837111 ^ (at.toInt() + row) * 689287499) & 0xffff;
          final along = i * _puffGap + shift + (h % 60) - 30;
          if (gate != null) {
            final c = vertical ? gate.y : gate.x;
            if ((along - c).abs() < SeaGate.halfWidth + 30) continue;
          }
          final x = vertical ? at + d : along, y = vertical ? along : at + d;
          if (v.contains(Offset(x, y))) spots.add((x, y, h));
        }
      }
    }

    if (v.left < 0) edge(true, 0, -1, Compass.west);
    if (v.right > s) edge(true, s, 1, Compass.east);
    if (v.top < 0) edge(false, 0, -1, Compass.north);
    if (v.bottom > s) edge(false, s, 1, Compass.south);
    final f = game.focus;
    spots.sort(
      (a, b) => Camera3D.toView(
        a.$1 - f.x,
        a.$2 - f.y,
      ).dy.compareTo(Camera3D.toView(b.$1 - f.x, b.$2 - f.y).dy),
    );
    for (final (x, y, h) in spots) {
      final breathe = 1 + 0.04 * math.sin(_t * 0.4 + h % 628 / 100);
      canvas.save();
      canvas.translate(x, y);
      Camera3D.standUp(canvas);
      canvas.scale((1.1 + (h % 50) / 60) * breathe);
      canvas.drawPicture(_puffs[h % _puffs.length]);
      canvas.restore();
    }
  }

  /// Re-records the cloud puffs when the light changes enough to notice.
  void _refreshPuffs() {
    final day = SceneLight.day, warm = SceneLight.warm;
    final key = (day * 12).round() * 10 + (warm * 6).round();
    if (key == _puffKey && _puffs.isNotEmpty) return;
    _puffKey = key;
    for (final p in _puffs) {
      p.dispose();
    }
    _puffs.clear();
    final storm = region.stormy;
    final lit = Color.lerp(
      const Color(0xFF4A5A78),
      Color.lerp(
        storm ? const Color(0xFFC9D2DA) : const Color(0xFFFFFFFF),
        const Color(0xFFFFD9B0),
        warm * 0.6,
      )!,
      day,
    )!;
    final shade = Color.lerp(
      const Color(0xFF1E2A44),
      storm ? const Color(0xFF7D8C99) : const Color(0xFFB4C6D6),
      day,
    )!;
    _fogColor = Color.lerp(SkyBackdrop.haze, shade, 0.35)!;
    final rnd = math.Random(7);
    final paint = Paint();
    for (var v = 0; v < 4; v++) {
      final rec = PictureRecorder();
      final c = Canvas(rec);
      // Lumps of a cumulus: a wide base and smaller domes on top.
      final lumps = <(double, double, double)>[
        (0, -45, 95),
        for (var i = 0; i < 6; i++)
          (
            (rnd.nextDouble() - 0.5) * 190,
            -60 - rnd.nextDouble() * 90,
            40 + rnd.nextDouble() * 45,
          ),
      ]..sort((a, b) => a.$2.compareTo(b.$2));
      // Flat grey underside sitting on the sea.
      paint.shader = null;
      paint.color = shade;
      c.drawOval(const Rect.fromLTRB(-140, -60, 140, 25), paint);
      for (final (x, y, r) in lumps) {
        paint.shader = Gradient.radial(
          Offset(x - r * 0.25, y - r * 0.45),
          r * 1.35,
          [lit, Color.lerp(lit, shade, 0.55)!, shade],
          const [0.0, 0.6, 1.0],
        );
        c.drawCircle(Offset(x, y), r, paint);
      }
      _puffs.add(rec.endRecording());
    }
  }

  final Paint _spark = Paint();

  /// Sun glitter: tiny bright specks that twinkle on wave faces.
  void _glitter(Canvas canvas, Rect view) {
    const cell = 70.0;
    final storm = region.stormy;
    for (
      var gx = (view.left / cell).floor();
      gx <= (view.right / cell).ceil();
      gx++
    ) {
      for (
        var gy = (view.top / cell).floor();
        gy <= (view.bottom / cell).ceil();
        gy++
      ) {
        var h = (gx * 73856093) ^ (gy * 19349663);
        for (var k = 0; k < 3; k++) {
          h = (h * 1103515245 + 12345) & 0x7fffffff;
          final phase = (h % 628) / 100.0;
          final tw = math.sin(_t * 2.6 + phase);
          if (tw < 0.55) continue;
          final f = (tw - 0.55) / 0.45;
          final x = (gx + (h % 1000) / 1000) * cell;
          final y = (gy + ((h ~/ 1000) % 1000) / 1000) * cell;
          _spark.color = Color.fromRGBO(
            255,
            250,
            235,
            (storm ? 0.35 : 0.7) * f * (0.25 + 0.75 * SceneLight.day),
          );
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset(x, y),
              width: 2 + 3 * f,
              height: 1.2,
            ),
            _spark,
          );
        }
      }
    }
  }

  static const double _cell = 34;

  /// Small fixed jitter so the mesh never looks like a grid.
  static double _jit(int gx, int gy, int k) {
    final h = ((gx * 73856093) ^ (gy * 19349663) ^ (k * 83492791)) & 0xffff;
    return (h / 0xffff - 0.5) * _cell * 0.35;
  }

  /// Swell height: a long rolling swell plus two cross-seas.
  double _height(double x, double y) =>
      math.sin(x * 0.012 + y * 0.018 - _t * 0.8) * 1.2 +
      math.sin(x * 0.031 - y * 0.012 + _t * 1.1) * 0.55 +
      math.sin((x + y) * 0.047 - _t * 1.6) * 0.25;

  /// Ocean surface: a fine mesh heaving with the swell, lit smoothly per
  /// vertex (deep troughs, bright sun-facing slopes), with a sun-glint path
  /// and distance fog into the horizon haze.
  void _lowPoly(Canvas canvas, Rect view) {
    final x0 = (view.left / _cell).floor() - 1;
    final x1 = (view.right / _cell).ceil() + 1;
    final y0 = (view.top / _cell).floor() - 1;
    final y1 = (view.bottom / _cell).ceil() + 1;
    final cols = x1 - x0 + 1, rows = y1 - y0 + 1;
    final day = SceneLight.day, warm = SceneLight.warm;
    final deep = Color.lerp(
      const Color(0xFF041226),
      Color.lerp(region.deepWater, const Color(0xFF0B3D63), 0.55)!,
      day,
    )!;
    final lit = Color.lerp(
      const Color(0xFF1E4A78),
      Color.lerp(region.shallowWater, const Color(0xFF2FA3C8), 0.5)!,
      day,
    )!;
    final glint = Color.lerp(
      const Color(0xFFB8C8E8),
      Color.lerp(const Color(0xFFEAF8FF), const Color(0xFFFFC98A), warm)!,
      day,
    )!;
    final haze = SkyBackdrop.haze;
    final fy = game.focus.y, fx = game.focus.x;
    final yc = math.cos(Camera3D.yaw), ys = math.sin(Camera3D.yaw);
    // Sun (or moon) direction for lighting and the glint path.
    const lx = -0.35, ly = -0.75, lz = 0.56;
    final vx = Float32List(cols * rows), vy = Float32List(cols * rows);
    final vc = Int32List(cols * rows);
    for (var j = 0; j < rows; j++) {
      for (var i = 0; i < cols; i++) {
        final gx = x0 + i, gy = y0 + j;
        final x = gx * _cell + _jit(gx, gy, 1);
        final y = gy * _cell + _jit(gx, gy, 2);
        final h = _height(x, y);
        // Slope from finite differences -> normal.
        final dx = (_height(x + 4, y) - h) * 4;
        final dy = (_height(x, y + 4) - h) * 4;
        final inv = 1 / math.sqrt(dx * dx + dy * dy + 1);
        final nx = -dx * inv, ny = -dy * inv, nz = inv;
        final diff = (nx * lx + ny * ly + nz * lz).clamp(0.0, 1.0);
        final crest = ((h + 2) / 4).clamp(0.0, 1.0);
        var col = Color.lerp(
          deep,
          lit,
          (diff * 0.75 + crest * 0.45).clamp(0.0, 1.0),
        )!;
        // Sun-glint path: a bright streak toward the sun, ahead of the ship.
        // Distance ahead and across, as the camera looks.
        final ahead = -((x - fx) * ys + (y - fy) * yc);
        final across =
            ((x - fx) * yc - (y - fy) * ys).abs() / (60 + ahead.abs() * 0.35);
        final path =
            (1 - across).clamp(0.0, 1.0) *
            ((ahead + 100) / 700).clamp(0.0, 1.0);
        final spec = math.pow(diff, 10).toDouble() * (0.25 + 0.75 * path);
        col = Color.lerp(
          col,
          glint,
          (spec * (0.4 + 0.6 * day)).clamp(0.0, 0.85),
        )!;
        // Distance fog.
        final fog = ((ahead - 250) / (Camera3D.farDy - 250)).clamp(0.0, 1.0);
        col = Color.lerp(col, haze, math.pow(fog, 0.75).toDouble())!;
        final n = j * cols + i;
        vx[n] = x;
        vy[n] = y - h * 4;
        vc[n] = col.toARGB32();
      }
    }
    final tris = (cols - 1) * (rows - 1) * 2;
    final pos = Float32List(tris * 6);
    final colors = Int32List(tris * 3);
    var t = 0;
    void put(int v) {
      pos[t * 2] = vx[v];
      pos[t * 2 + 1] = vy[v];
      colors[t] = vc[v];
      t++;
    }

    for (var j = 0; j < rows - 1; j++) {
      for (var i = 0; i < cols - 1; i++) {
        final a = j * cols + i, b = a + 1, c = a + cols, d = c + 1;
        if ((i + j).isEven) {
          put(a);
          put(b);
          put(d);
          put(a);
          put(d);
          put(c);
        } else {
          put(a);
          put(b);
          put(c);
          put(b);
          put(d);
          put(c);
        }
      }
    }
    final mesh = Vertices.raw(VertexMode.triangles, pos, colors: colors);
    canvas.drawVertices(mesh, BlendMode.dst, _mesh);
    mesh.dispose();
  }

  final Paint _cap = Paint();

  /// White caps: foam that blooms on the highest crests and fades away.
  void _whitecaps(Canvas canvas, Rect view) {
    const cell = 90.0;
    final storm = region.stormy;
    final fy = game.focus.y, fx = game.focus.x;
    final yc = math.cos(Camera3D.yaw), ys = math.sin(Camera3D.yaw);
    for (
      var gx = (view.left / cell).floor();
      gx <= (view.right / cell).ceil();
      gx++
    ) {
      for (
        var gy = (view.top / cell).floor();
        gy <= (view.bottom / cell).ceil();
        gy++
      ) {
        final h = ((gx * 92837111) ^ (gy * 689287499)) & 0x7fffffff;
        final x = (gx + (h % 997) / 997) * cell;
        final y = (gy + ((h ~/ 997) % 991) / 991) * cell;
        final life = math.sin(_t * 0.9 + (h % 628) / 100);
        if (life < (storm ? 0.2 : 0.55)) continue;
        final f = (life - 0.55) / 0.45;
        final ahead = -((x - fx) * ys + (y - fy) * yc);
        final fog = ((ahead - 250) / (Camera3D.farDy - 250)).clamp(0.0, 1.0);
        final a =
            (0.55 * f.clamp(0.0, 1.0) * (1 - fog)) *
            (0.5 + 0.5 * SceneLight.day);
        if (a <= 0.02) continue;
        _cap.color = Color.fromRGBO(240, 250, 255, a);
        final w = 10 + (h % 13).toDouble();
        final wy = y - _height(x, y) * 4 - 2;
        canvas.drawOval(
          Rect.fromCenter(center: Offset(x, wy), width: w, height: w * 0.32),
          _cap,
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(x + w * 0.45, wy + 1.5),
            width: w * 0.5,
            height: w * 0.2,
          ),
          _cap,
        );
      }
    }
  }

  final Paint _mesh = Paint();
}
