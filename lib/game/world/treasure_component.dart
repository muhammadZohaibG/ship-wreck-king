import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../ship_wreck_game.dart';

enum PickupKind {
  chest,
  barrel,

  /// Treasure floating among the wreckage of a sunk ship.
  wreck,
}

/// Floating treasure chest or coin barrel. Pays out once on contact, plays
/// an opening animation, then disappears.
class PickupComponent extends PositionComponent
    with HasGameReference<ShipWreckGame> {
  PickupComponent({
    required this.kind,
    required this.uid,
    required this.coins,
    required double x,
    required double y,
    this.lifetime,
    this.rare = false,
  }) : super(position: Vector2(x, y), priority: 4);

  final PickupKind kind;

  /// A rare golden chest: a landmark worth travelling for.
  final bool rare;
  final int uid;
  final int coins;

  /// Barrels drift away after a while; chests stay.
  final double? lifetime;
  bool collected = false;
  double _openT = 0;
  double _age = 0;
  final double _phase = math.Random().nextDouble() * 6;

  static const double pickupRange = 30;

  @override
  void update(double dt) {
    _age += dt;
    if (collected) {
      _openT += dt;
      if (_openT > 1.1) removeFromParent();
      return;
    }
    final lt = lifetime;
    if (lt != null && _age > lt) {
      removeFromParent();
      return;
    }
    final p = game.player;
    if (!p.alive) return;
    final dx = p.motion.x - position.x, dy = p.motion.y - position.y;
    final r = p.radius + pickupRange;
    if (dx * dx + dy * dy < r * r) {
      collected = true;
      game.onPickupCollected(this);
    }
  }

  @override
  void onRemove() {
    game.pickups.remove(this);
    super.onRemove();
  }

  final Paint _p = Paint();

  @override
  void render(Canvas canvas) {
    final bob = math.sin(_age * 2.4 + _phase) * 2;
    final fade = collected ? (1 - (_openT / 1.1)).clamp(0.0, 1.0) : 1.0;
    if (lifetime != null && !collected && _age > lifetime! - 3) {
      if ((_age * 6).floor().isEven) return; // blink before vanishing
    }
    canvas.save();
    canvas.translate(0, bob);
    if (!collected) {
      // Glow ring so treasure is easy to spot.
      final pulse = 0.5 + 0.5 * math.sin(_age * 4 + _phase);
      _p
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFFFFE082)
            .withValues(alpha: 0.12 + 0.14 * pulse);
      canvas.drawCircle(
        Offset.zero,
        (kind == PickupKind.barrel ? 14 : 22) + pulse * 5,
        _p,
      );
      if (rare) {
        // A wide golden beacon so it can be seen from far across the sea.
        _p
          ..strokeWidth = 2.5
          ..color = const Color(0xFFFFD54F)
              .withValues(alpha: 0.35 + 0.3 * pulse);
        canvas.drawCircle(Offset.zero, 46 + pulse * 10, _p);
        _p.color = const Color(0xFFFFF59D)
            .withValues(alpha: 0.18 + 0.2 * pulse);
        canvas.drawCircle(Offset.zero, 70 + pulse * 14, _p);
      }
      _p.style = PaintingStyle.fill;
    }
    _p.color = Color.fromRGBO(0, 0, 0, 0.25 * fade);
    canvas.drawOval(const Rect.fromLTWH(-14, 6, 28, 10), _p);
    switch (kind) {
      case PickupKind.chest:
        if (rare) canvas.scale(1.5);
        _chest(canvas, fade);
      case PickupKind.barrel:
        _barrel(canvas, fade);
      case PickupKind.wreck:
        _wreck(canvas, fade);
    }
    canvas.restore();
  }

  void _chest(Canvas c, double fade) {
    Color a(int v) => Color(v).withValues(alpha: fade);
    final body = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-13, -6, 26, 16),
      const Radius.circular(3),
    );
    _p.color = a(rare ? 0xFFD4A017 : 0xFF8B5A2B);
    c.drawRRect(body, _p);
    _p.color = a(0xFFF6C744);
    c.drawRect(const Rect.fromLTWH(-13, -1, 26, 3), _p);
    c.drawRect(const Rect.fromLTWH(-2, -6, 4, 16), _p);
    final open = (_openT / 0.4).clamp(0.0, 1.0);
    if (collected) {
      // Gold glows out of the open chest.
      _p.color = Color.fromRGBO(255, 224, 130, 0.9 * fade);
      c.drawOval(
        Rect.fromCenter(
          center: const Offset(0, -6),
          width: 22,
          height: 8 + 6 * open,
        ),
        _p,
      );
    }
    // Lid flips up (shrinks vertically toward the back).
    final lidH = 10 * (1 - open * 0.85);
    final lid = RRect.fromRectAndRadius(
      Rect.fromLTWH(-14, -6 - lidH, 28, lidH + 1),
      const Radius.circular(5),
    );
    _p.color = a(0xFFA06A36);
    c.drawRRect(lid, _p);
    _p.color = a(0xFFF6C744);
    c.drawRect(Rect.fromLTWH(-2, -6 - lidH, 4, lidH), _p);
    _p
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = a(0xFF3B2410);
    c.drawRRect(body, _p);
    c.drawRRect(lid, _p);
    _p.style = PaintingStyle.fill;
  }

  /// Broken planks and a mast stump around a small chest.
  void _wreck(Canvas c, double fade) {
    Color a(int v) => Color(v).withValues(alpha: fade);
    c.save();
    c.rotate(_phase);
    _p.color = a(0xFF6D4C2F);
    for (final (x, y, w, r) in const [
      (-20.0, -4.0, 18.0, 0.3),
      (6.0, 8.0, 16.0, -0.5),
      (-4.0, -16.0, 14.0, 1.2),
    ]) {
      c.save();
      c.translate(x, y);
      c.rotate(r);
      c.drawRect(Rect.fromLTWH(-w / 2, -2.5, w, 5), _p);
      c.restore();
    }
    _p.color = a(0xFF4E342E);
    c.drawCircle(const Offset(14, -10), 4, _p);
    c.restore();
    c.save();
    c.scale(0.8);
    _chest(c, fade);
    c.restore();
  }

  void _barrel(Canvas c, double fade) {
    Color a(int v) => Color(v).withValues(alpha: fade);
    _p.color = a(0xFF9B6A3A);
    c.drawCircle(Offset.zero, 9, _p);
    _p
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = a(0xFF4A2C12);
    c.drawCircle(Offset.zero, 9, _p);
    c.drawCircle(Offset.zero, 5.5, _p);
    _p
      ..style = PaintingStyle.fill
      ..color = a(0xFFF6C744);
    c.drawCircle(Offset.zero, 2.5, _p);
  }
}
