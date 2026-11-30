import 'dart:math' as math;
import 'dart:ui';

import '../camera3d.dart';
import '../combat/damage_system.dart';
import 'enemy_ship.dart';
import 'ship_component.dart';

/// A sea monster. It moves, fights, takes hits and sinks exactly like an
/// enemy ship (its hull is the size of its body), but it is drawn as a
/// serpent rising out of the water instead of a ship.
class SeaMonster extends EnemyShip {
  SeaMonster({
    required super.def,
    required super.ai,
    required super.x,
    required super.y,
    required super.difficulty,
    required super.uid,
    super.heading,
    super.faction,
    super.squad,
    super.leash,
  });

  double _flash = 0;
  final Paint _p = Paint();
  final Paint _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  @override
  void update(double dt) {
    super.update(dt);
    if (_flash > 0) _flash -= dt;
  }

  @override
  void onDamaged(DamageResult r, int attacker) {
    _flash = 0.14;
    super.onDamaged(r, attacker);
  }

  /// Height of the head above the water, in world units.
  double get _height => 120 * style.length * drawScale / 120;

  @override
  void render(Canvas canvas) {
    final sinkT = alive
        ? 0.0
        : (sinkTime / ShipComponent.sinkDuration).clamp(0.0, 1.0);
    final k = style.length * drawScale / 120;
    canvas.save();
    Camera3D.standUp(canvas);
    canvas.scale(k);
    final t = time + uid;

    // Churned water around the body.
    final ring = 0.5 + 0.5 * math.sin(t * 2.2);
    _p.color = Color.fromRGBO(210, 250, 245, 0.18 + 0.12 * ring);
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(0, 4),
        width: 150 + 8 * ring,
        height: 30 + 3 * ring,
      ),
      _p,
    );

    if (sinkT > 0) {
      _p.color = Color.fromRGBO(255, 255, 255, 1 - sinkT);
      canvas.saveLayer(const Rect.fromLTRB(-200, -400, 200, 60), _p);
      canvas.clipRect(const Rect.fromLTRB(-200, -400, 200, 14));
      canvas.translate(0, sinkT * 95);
    } else if (alive) {
      // Bob and sway as it swims.
      canvas.translate(0, math.sin(t * 1.9) * 2.5);
      canvas.rotate(math.sin(t * 1.3) * 0.03);
    }

    _tentacles(canvas, t);
    _head(canvas, t);

    if (sinkT > 0) canvas.restore();
    if (alive) {
      // Name tag and health bar float above the head.
      canvas.translate(0, -_height / k + style.length * 0.62 - 8);
      renderOverlay(canvas);
    }
    canvas.restore();
  }

  void _tentacles(Canvas c, double t) {
    for (var i = 0; i < 6; i++) {
      final f = i / 5 - 0.5; // -0.5 .. 0.5
      final bx = f * 90;
      final sway = math.sin(t * 2.1 + i * 1.3);
      final up = 52 + (i.isOdd ? 22 : 0) + 6 * sway;
      final tipX = bx * 1.5 + sway * 16;
      final path = Path()
        ..moveTo(bx, 4)
        ..quadraticBezierTo(bx + sway * 24, -up * 0.55, tipX, -up);
      _line
        ..strokeWidth = 12
        ..color = const Color(0xFF0C3A33);
      c.drawPath(path, _line);
      _line
        ..strokeWidth = 8
        ..color = _tint(const Color(0xFF2E8F7A));
      c.drawPath(path, _line);
      // Suckers along the underside and a curled tip.
      _p.color = Color.fromRGBO(190, 255, 230, 0.55);
      c.drawCircle(Offset(tipX, -up), 2.6, _p);
      c.drawCircle(Offset(bx + sway * 12, -up * 0.5), 1.8, _p);
    }
  }

  void _head(Canvas c, double t) {
    // Spines along the crest.
    _p.color = _tint(const Color(0xFF0C3A33));
    for (var i = -2; i <= 2; i++) {
      c.drawPath(
        Path()
          ..moveTo(i * 15.0 - 7, -92 + i.abs() * 9)
          ..lineTo(i * 15.0, -112 + i.abs() * 12)
          ..lineTo(i * 15.0 + 7, -92 + i.abs() * 9)
          ..close(),
        _p,
      );
    }
    // Domed head.
    final head = Rect.fromCenter(
      center: const Offset(0, -56),
      width: 96,
      height: 108,
    );
    _p
      ..shader = Gradient.linear(
        const Offset(0, -110),
        const Offset(0, -4),
        [
          _tint(const Color(0xFF58C7A4)),
          _tint(const Color(0xFF1F6B5C)),
          _tint(const Color(0xFF0C3A33)),
        ],
        [0, 0.55, 1],
      )
      ..style = PaintingStyle.fill;
    c.drawOval(head, _p);
    _p.shader = null;
    // Mottled spots.
    _p.color = const Color(0x330C3A33);
    for (final (x, y, r) in const [
      (-26.0, -78.0, 7.0),
      (22.0, -84.0, 9.0),
      (-8.0, -30.0, 6.0),
      (30.0, -50.0, 5.0),
    ]) {
      c.drawCircle(Offset(x, y), r, _p);
    }
    // Glowing eyes with slit pupils.
    final blink = (t * 0.45) % 1 > 0.96 ? 0.2 : 1.0;
    for (final x in const [-19.0, 19.0]) {
      _p.color = const Color(0xFFFFE066);
      c.drawOval(
        Rect.fromCenter(center: Offset(x, -62), width: 17, height: 17 * blink),
        _p,
      );
      _p.color = const Color(0xFF1A0A00);
      c.drawOval(
        Rect.fromCenter(center: Offset(x, -62), width: 4, height: 13 * blink),
        _p,
      );
    }
    // Wide mouth with a row of teeth.
    _p.color = const Color(0xFF14070A);
    c.drawPath(
      Path()
        ..moveTo(-28, -36)
        ..quadraticBezierTo(0, -20, 28, -36)
        ..quadraticBezierTo(0, -46, -28, -36),
      _p,
    );
    _p.color = const Color(0xFFF5F8FC);
    for (var i = -3; i <= 3; i++) {
      c.drawPath(
        Path()
          ..moveTo(i * 8.0 - 3, -38 + (i.abs() * 0.6))
          ..lineTo(i * 8.0, -31 + (i.abs() * 0.5))
          ..lineTo(i * 8.0 + 3, -38 + (i.abs() * 0.6))
          ..close(),
        _p,
      );
    }
    if (_flash > 0) {
      _p.color = Color.fromRGBO(255, 255, 255, 0.55 * (_flash / 0.14));
      c.drawOval(head, _p);
    }
  }

  /// A hit paints the beast lighter for a moment.
  Color _tint(Color base) => _flash > 0
      ? Color.lerp(base, const Color(0xFFFFFFFF), 0.5 * (_flash / 0.14))!
      : base;
}
