import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart'
    show FontWeight, Shadow, TextDirection, TextPainter, TextSpan, TextStyle;

import '../../art/ship_25d_painter.dart' show SceneLight;
import '../../data/ocean_graph.dart';
import '../../data/regions_data.dart';
import '../camera3d.dart';
import '../ship_wreck_game.dart';
import 'world_map.dart';

/// One cloud gate on the edge of the sea: a gap in the cloud wall with a
/// bright channel of open water running through it, flanked by two towers of
/// cloud and named for the ocean beyond. A gate whose ocean is still locked
/// is plugged with storm cloud.
///
/// Drawn in two layers: the flat channel and arrows on the water, and the
/// standing clouds and sign above it.
class SeaGateComponent extends Component with HasGameReference<ShipWreckGame> {
  SeaGateComponent(this.gate, {required this.standing})
    // The standing layer sorts above ships, the flat one just over the water.
    : super(priority: standing ? 480 : 4);

  final SeaGate gate;
  final bool standing;

  double _t = 0;
  TextPainter? _label, _sub;
  bool? _labelOpen;

  bool get _open => game.isGateOpen(gate);

  @override
  void update(double dt) => _t += dt;

  /// Unit vector pointing out of the sea through this gate.
  (double, double) get _out => switch (gate.side) {
    Compass.north => (0, -1),
    Compass.south => (0, 1),
    Compass.west => (-1, 0),
    Compass.east => (1, 0),
  };

  /// Unit vector along the edge.
  (double, double) get _along => switch (gate.side) {
    Compass.north || Compass.south => (1, 0),
    _ => (0, 1),
  };

  Offset _at(double along, double out) {
    final (ox, oy) = _out;
    final (ax, ay) = _along;
    return Offset(
      gate.x + ax * along + ox * out,
      gate.y + ay * along + oy * out,
    );
  }

  @override
  void render(Canvas canvas) {
    if (!game.seaView.inflate(1400).contains(Offset(gate.x, gate.y))) return;
    final open = _open;
    if (standing) {
      _tower(canvas, -1);
      _tower(canvas, 1);
      if (!open) _plug(canvas);
      _sign(canvas, open);
    } else {
      _channel(canvas, open);
    }
  }

  // ---------------------------------------------------------------- floor

  final Paint _p = Paint();

  /// A bright lane of water through the opening, with arrows sliding out
  /// toward the next sea.
  void _channel(Canvas canvas, bool open) {
    final day = SceneLight.day;
    final to = regionById(gate.toRegionId);
    final glow = open
        ? Color.lerp(to.shallowWater, const Color(0xFFFFF3D0), 0.55)!
        : const Color(0xFF8A94A6);
    final hw = SeaGate.halfWidth;
    final a = 0.30 + 0.25 * day;
    // The lane from well inside the sea, out past the edge.
    final inner = _at(0, -950), outer = _at(0, 700);
    final p0 = _at(-hw, -950), p1 = _at(hw, -950);
    final p2 = _at(hw, 700), p3 = _at(-hw, 700);
    _p.shader = Gradient.linear(
      inner,
      outer,
      [
        glow.withValues(alpha: 0),
        glow.withValues(alpha: a),
        glow.withValues(alpha: a * 1.4),
      ],
      const [0.0, 0.55, 1.0],
    );
    canvas.drawPath(
      Path()
        ..moveTo(p0.dx, p0.dy)
        ..lineTo(p1.dx, p1.dy)
        ..lineTo(p2.dx, p2.dy)
        ..lineTo(p3.dx, p3.dy)
        ..close(),
      _p,
    );
    _p.shader = null;
    // Chevrons marching toward the gate.
    final col = open ? const Color(0xFFFFFFFF) : const Color(0xFFFF8A80);
    const gap = 210.0, count = 5;
    final shift = (_t * (open ? 90 : 0)) % gap;
    for (var i = 0; i < count; i++) {
      final out = -1050 + i * gap + shift;
      final f = ((out + 1050) / (count * gap)).clamp(0.0, 1.0);
      final alpha = (math.sin(f * math.pi) * (open ? 0.7 : 0.35)).clamp(
        0.0,
        1.0,
      );
      if (alpha < 0.03) continue;
      _p
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = col.withValues(alpha: alpha);
      final tip = _at(0, out + 50),
          l = _at(-95, out - 40),
          r = _at(95, out - 40);
      canvas.drawPath(
        Path()
          ..moveTo(l.dx, l.dy)
          ..lineTo(tip.dx, tip.dy)
          ..lineTo(r.dx, r.dy),
        _p,
      );
    }
    _p.style = PaintingStyle.fill;
  }

  // ------------------------------------------------------------- standing

  /// A billowing tower of cloud on one side of the opening.
  void _tower(Canvas canvas, int sign) {
    final base = _at(sign * (SeaGate.halfWidth + 60), 20);
    final day = SceneLight.day, warm = SceneLight.warm;
    final lit = Color.lerp(
      const Color(0xFF55688A),
      Color.lerp(
        game.region.stormy ? const Color(0xFFCBD5DE) : const Color(0xFFFFFFFF),
        const Color(0xFFFFD9B0),
        warm * 0.6,
      )!,
      day,
    )!;
    final shade = Color.lerp(
      const Color(0xFF1E2A44),
      game.region.stormy ? const Color(0xFF7D8C99) : const Color(0xFFB4C6D6),
      day,
    )!;
    canvas.save();
    canvas.translate(base.dx, base.dy);
    Camera3D.standUp(canvas);
    final sway = math.sin(_t * 0.5 + sign) * 6;
    // Lumps stacked up into a column that narrows toward the top.
    const lumps = <(double, double, double)>[
      (0, -30, 130),
      (-45, -120, 105),
      (50, -150, 100),
      (-20, -250, 90),
      (35, -330, 78),
      (-10, -420, 62),
    ];
    for (final (x, y, r) in lumps) {
      final c = Offset(x + sway * (-y / 420), y);
      _p.shader = Gradient.radial(
        c.translate(-r * 0.25, -r * 0.4),
        r * 1.35,
        [lit, Color.lerp(lit, shade, 0.55)!, shade],
        const [0.0, 0.6, 1.0],
      );
      canvas.drawCircle(c, r, _p);
    }
    _p.shader = null;
    canvas.restore();
  }

  /// Dark storm cloud filling a sealed gate.
  void _plug(Canvas canvas) {
    final day = SceneLight.day;
    final dark = Color.lerp(
      const Color(0xFF10151F),
      const Color(0xFF3B4658),
      day,
    )!;
    final mid = Color.lerp(
      const Color(0xFF1A2230),
      const Color(0xFF59667C),
      day,
    )!;
    for (var i = -3; i <= 3; i++) {
      final c = _at(i * (SeaGate.halfWidth / 3.2), 40 + (i.abs() % 2) * 50);
      final r = 135.0 - i.abs() * 6;
      canvas.save();
      canvas.translate(c.dx, c.dy);
      Camera3D.standUp(canvas);
      final bob = math.sin(_t * 0.7 + i) * 5;
      for (final (dx, dy, k) in const [
        (0.0, -60.0, 1.0),
        (-0.5, -130.0, 0.8),
        (0.55, -140.0, 0.75),
        (0.0, -215.0, 0.6),
      ]) {
        final cc = Offset(dx * r, dy + bob);
        _p.shader = Gradient.radial(
          cc.translate(-r * 0.2, -r * 0.3),
          r * k * 1.3,
          [mid, dark],
        );
        canvas.drawCircle(cc, r * k, _p);
      }
      _p.shader = null;
      // A flicker of lightning inside the cloud.
      final flash = math.sin(_t * 1.7 + i * 2.1);
      if (flash > 0.93) {
        _p.color = const Color(0x33FFF6C8);
        canvas.drawCircle(Offset(0, -140 + bob), r * 0.7, _p);
      }
      canvas.restore();
    }
  }

  /// The floating name of the ocean beyond.
  void _sign(Canvas canvas, bool open) {
    if (_label == null || _labelOpen != open) {
      _labelOpen = open;
      final to = regionById(gate.toRegionId);
      _label?.dispose();
      _sub?.dispose();
      _label = TextPainter(
        text: TextSpan(
          text: to.name,
          style: TextStyle(
            fontSize: 44,
            fontWeight: FontWeight.w900,
            color: open ? const Color(0xFFFFFFFF) : const Color(0xFFFFD0CC),
            shadows: const [Shadow(color: Color(0xFF000000), blurRadius: 10)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      _sub = TextPainter(
        text: TextSpan(
          text: open
              ? '${gate.side.label} gate'
              : '${gate.side.label} gate — sealed',
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w700,
            color: open ? const Color(0xFFFFE08A) : const Color(0xFFFF8A80),
            shadows: const [Shadow(color: Color(0xFF000000), blurRadius: 8)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    }
    final label = _label!, sub = _sub!;
    final w = math.max(label.width, sub.width) + 50;
    final h = label.height + sub.height + 22;
    // On the water in front of the opening, low enough to stay clear of
    // the HUD when the gate is near.
    final c = _at(0, -330);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    Camera3D.standUp(canvas);
    final bob = math.sin(_t * 1.4) * 8;
    canvas.translate(0, -110 + bob);
    final box = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: w, height: h),
      const Radius.circular(36),
    );
    _p.color = const Color(0xB0081A2C);
    canvas.drawRRect(box, _p);
    _p
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = open ? const Color(0xFFFFD54F) : const Color(0xFFFF7043);
    canvas.drawRRect(box, _p);
    _p.style = PaintingStyle.fill;
    label.paint(canvas, Offset(-label.width / 2, -h / 2 + 12));
    sub.paint(canvas, Offset(-sub.width / 2, -h / 2 + 16 + label.height));
    canvas.restore();
  }

  @override
  void onRemove() {
    _label?.dispose();
    _sub?.dispose();
    super.onRemove();
  }
}
