import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/components.dart';

import '../camera3d.dart';

enum Fx { foam, smoke, flash, fire, debris, ring, droplet, sparkle }

/// A single-component particle system with a fixed-size ring buffer: no
/// allocation per particle and one render pass for all of them.
class ParticleLayer extends Component {
  ParticleLayer(this.capacity, {super.priority})
    : _x = Float32List(capacity),
      _y = Float32List(capacity),
      _vx = Float32List(capacity),
      _vy = Float32List(capacity),
      _life = Float32List(capacity),
      _max = Float32List(capacity),
      _size = Float32List(capacity),
      _grow = Float32List(capacity),
      _rot = Float32List(capacity),
      _vrot = Float32List(capacity),
      _kind = Uint8List(capacity),
      _color = Uint32List(capacity);

  final int capacity;
  final Float32List _x, _y, _vx, _vy, _life, _max, _size, _grow, _rot, _vrot;
  final Uint8List _kind;
  final Uint32List _color;
  int _next = 0;
  int alive = 0;

  final Paint _paint = Paint();
  final Paint _stroke = Paint()..style = PaintingStyle.stroke;

  void emit(
    Fx kind,
    double x,
    double y, {
    double vx = 0,
    double vy = 0,
    double life = 1,
    double size = 4,
    double grow = 0,
    double rot = 0,
    double vrot = 0,
    int color = 0xFFFFFFFF,
  }) {
    final i = _next;
    _next = (_next + 1) % capacity;
    if (_life[i] <= 0) alive++;
    _kind[i] = kind.index;
    _x[i] = x;
    _y[i] = y;
    _vx[i] = vx;
    _vy[i] = vy;
    _life[i] = life;
    _max[i] = life;
    _size[i] = size;
    _grow[i] = grow;
    _rot[i] = rot;
    _vrot[i] = vrot;
    _color[i] = color;
  }

  @override
  void update(double dt) {
    final drag = math.exp(-2.2 * dt);
    for (var i = 0; i < capacity; i++) {
      if (_life[i] <= 0) continue;
      _life[i] -= dt;
      if (_life[i] <= 0) {
        alive--;
        continue;
      }
      _x[i] += _vx[i] * dt;
      _y[i] += _vy[i] * dt;
      _vx[i] *= drag;
      _vy[i] *= drag;
      _size[i] += _grow[i] * dt;
      _rot[i] += _vrot[i] * dt;
    }
  }

  @override
  void render(Canvas canvas) {
    for (var i = 0; i < capacity; i++) {
      final life = _life[i];
      if (life <= 0) continue;
      final t = life / _max[i]; // 1 -> 0
      final base = Color(_color[i]);
      final s = _size[i];
      switch (Fx.values[_kind[i]]) {
        case Fx.foam:
          _paint.color = base.withValues(alpha: 0.55 * t);
          canvas.drawCircle(Offset(_x[i], _y[i]), s, _paint);
        case Fx.smoke:
          _paint.color = base.withValues(alpha: 0.5 * t);
          canvas.drawCircle(Offset(_x[i], _y[i]), s, _paint);
        case Fx.flash:
          _paint.color = base.withValues(alpha: t);
          canvas.drawCircle(Offset(_x[i], _y[i]), s * (0.6 + 0.4 * t), _paint);
        case Fx.fire:
          _paint.color = Color.lerp(
            const Color(0xFFFFE082),
            base,
            1 - t,
          )!.withValues(alpha: t);
          canvas.drawCircle(Offset(_x[i], _y[i]), s * t + 1, _paint);
        case Fx.debris:
          canvas.save();
          canvas.translate(_x[i], _y[i]);
          canvas.rotate(_rot[i]);
          _paint.color = base.withValues(alpha: math.min(1, t * 2.5));
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset.zero,
              width: s * 2.4,
              height: s * 0.8,
            ),
            _paint,
          );
          canvas.restore();
        case Fx.ring:
          _stroke
            ..color = base.withValues(alpha: 0.8 * t)
            ..strokeWidth = 2.5 * t + 0.5;
          canvas.drawCircle(Offset(_x[i], _y[i]), s, _stroke);
        case Fx.droplet:
          _paint.color = base.withValues(alpha: t);
          canvas.drawCircle(Offset(_x[i], _y[i]), s, _paint);
        case Fx.sparkle:
          _paint.color = base.withValues(alpha: t);
          final r = s * (0.5 + 0.5 * math.sin(life * 25).abs());
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset(_x[i], _y[i]),
              width: r * 2,
              height: r * 0.6,
            ),
            _paint,
          );
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset(_x[i], _y[i]),
              width: r * 0.6,
              height: r * 2,
            ),
            _paint,
          );
      }
    }
  }

  void clear() {
    for (var i = 0; i < capacity; i++) {
      _life[i] = 0;
    }
    alive = 0;
  }
}

/// High-level effect recipes on top of two particle layers (below and above
/// ships).
class EffectsSystem {
  EffectsSystem({
    required this.below,
    required this.above,
    required this.quality,
  });

  final ParticleLayer below;
  final ParticleLayer above;

  /// 0 low, 1 medium, 2 high: scales particle counts.
  final int quality;
  final math.Random _r = math.Random();

  double get _q => const [0.45, 0.75, 1.0][quality.clamp(0, 2)];
  int _n(int base) => math.max(1, (base * _q).round());
  double _rr(double a, double b) => a + _r.nextDouble() * (b - a);

  void foam(double x, double y, double size) => below.emit(
    Fx.foam,
    x,
    y,
    life: 1.3,
    size: size,
    grow: 5,
    color: 0xFFF2FDFF,
  );

  void muzzle(double x, double y, double angle) {
    above.emit(Fx.flash, x, y, life: 0.12, size: 9, color: 0xFFFFD54F);
    above.emit(Fx.flash, x, y, life: 0.08, size: 5, color: 0xFFFFFFFF);
    for (var i = 0; i < _n(5); i++) {
      final a = angle + _rr(-0.5, 0.5);
      final sp = _rr(30, 90);
      above.emit(
        Fx.smoke,
        x,
        y,
        vx: math.cos(a) * sp,
        vy: math.sin(a) * sp,
        life: _rr(0.6, 1.1),
        size: _rr(4, 7),
        grow: 14,
        color: 0xFFDDDDDD,
      );
    }
  }

  void splash(double x, double y) {
    below.emit(Fx.ring, x, y, life: 0.7, size: 4, grow: 38, color: 0xFFFFFFFF);
    for (var i = 0; i < _n(7); i++) {
      final a = _rr(0, math.pi * 2), sp = _rr(30, 90);
      above.emit(
        Fx.droplet,
        x,
        y,
        vx: math.cos(a) * sp,
        vy: math.sin(a) * sp,
        life: _rr(0.3, 0.6),
        size: _rr(1.5, 3),
        color: 0xFFE8FBFF,
      );
    }
  }

  void woodHit(double x, double y) {
    above.emit(Fx.flash, x, y, life: 0.1, size: 10, color: 0xFFFFB74D);
    for (var i = 0; i < _n(6); i++) {
      final a = _rr(0, math.pi * 2), sp = _rr(60, 150);
      below.emit(
        Fx.debris,
        x,
        y,
        vx: math.cos(a) * sp,
        vy: math.sin(a) * sp,
        life: _rr(0.8, 1.6),
        size: _rr(1.5, 3),
        rot: a,
        vrot: _rr(-8, 8),
        color: 0xFF8B5A2B,
      );
    }
    for (var i = 0; i < _n(3); i++) {
      above.emit(
        Fx.smoke,
        x + _rr(-4, 4),
        y + _rr(-4, 4),
        life: _rr(0.6, 1.0),
        size: _rr(4, 6),
        grow: 12,
        color: 0xFF9E9E9E,
      );
    }
  }

  void explosion(double x, double y, {double scale = 1}) {
    above.emit(Fx.flash, x, y, life: 0.25, size: 34 * scale, color: 0xFFFFA726);
    above.emit(Fx.flash, x, y, life: 0.15, size: 18 * scale, color: 0xFFFFFFFF);
    below.emit(
      Fx.ring,
      x,
      y,
      life: 0.8,
      size: 10 * scale,
      grow: 90 * scale,
      color: 0xFFFFFFFF,
    );
    for (var i = 0; i < _n(14); i++) {
      final a = _rr(0, math.pi * 2), sp = _rr(40, 180) * scale;
      above.emit(
        Fx.fire,
        x,
        y,
        vx: math.cos(a) * sp,
        vy: math.sin(a) * sp,
        life: _rr(0.4, 0.9),
        size: _rr(4, 9) * scale,
        color: 0xFFE64A19,
      );
    }
    for (var i = 0; i < _n(10); i++) {
      final a = _rr(0, math.pi * 2), sp = _rr(20, 70) * scale;
      above.emit(
        Fx.smoke,
        x,
        y,
        vx: math.cos(a) * sp,
        vy: math.sin(a) * sp,
        life: _rr(1.2, 2.2),
        size: _rr(8, 14) * scale,
        grow: 18,
        color: 0xFF424242,
      );
    }
    for (var i = 0; i < _n(12); i++) {
      final a = _rr(0, math.pi * 2), sp = _rr(60, 220) * scale;
      below.emit(
        Fx.debris,
        x,
        y,
        vx: math.cos(a) * sp,
        vy: math.sin(a) * sp,
        life: _rr(2.5, 5),
        size: _rr(2, 4.5),
        rot: a,
        vrot: _rr(-6, 6),
        color: i.isEven ? 0xFF8B5A2B : 0xFF5E3A1C,
      );
    }
  }

  void burning(double x, double y, double intensity) {
    if (_r.nextDouble() > 0.35 + 0.5 * intensity) return;
    above.emit(
      Fx.fire,
      x + _rr(-6, 6),
      y + _rr(-6, 6),
      // Flames and smoke rise up the screen, whichever way it faces.
      vx: _rr(-8, 8) - Camera3D.upX * _rr(-20, -5),
      vy: -Camera3D.upY * _rr(-20, -5),
      life: _rr(0.3, 0.6),
      size: _rr(3, 5),
      color: 0xFFE64A19,
    );
    if (_r.nextDouble() < 0.4) {
      above.emit(
        Fx.smoke,
        x,
        y,
        vx: _rr(5, 20) - Camera3D.upX * _rr(-25, -10),
        vy: -Camera3D.upY * _rr(-25, -10),
        life: _rr(1, 1.8),
        size: _rr(4, 7),
        grow: 10,
        color: 0xFF303030,
      );
    }
  }

  void coinBurst(double x, double y, {int count = 10}) {
    for (var i = 0; i < _n(count); i++) {
      final a = _rr(0, math.pi * 2), sp = _rr(40, 140);
      above.emit(
        Fx.sparkle,
        x,
        y,
        vx: math.cos(a) * sp,
        vy: math.sin(a) * sp,
        life: _rr(0.6, 1.1),
        size: _rr(3, 5),
        color: 0xFFFFD54F,
      );
    }
  }
}
