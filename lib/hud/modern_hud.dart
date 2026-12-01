// Modern HUD for a sailing / naval combat game.
// Sea-glass & brass pieces laid out over the battle by GameplayScreen.
// Pure Flutter, no extra packages.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/game_hud_state.dart';

/// Design tokens: "sea glass & brass".
class HudTheme {
  HudTheme._();

  static const Color abyss = Color(0xFF0A2232);
  static const Color seaGlass = Color(0xFF123A4F);
  static const Color foam = Color(0xFF7FF3E3);
  static const Color brass = Color(0xFFF2C14E);
  static const Color brassDeep = Color(0xFFC9852C);
  static const Color coral = Color(0xFFFF5A5F);
  static const Color hpHigh = Color(0xFF38E8A0);
  static const Color hpMid = Color(0xFFFFC94D);
  static const Color hpLow = Color(0xFFFF5A5F);
  static const Color textMuted = Color(0xB3FFFFFF);

  /// Turn off on low-end devices: backdrop blur over a live 3D scene is costly.
  static bool enableBlur = true;

  static const TextStyle number = TextStyle(
    color: Colors.white,
    fontSize: 14,
    fontWeight: FontWeight.w800,
    fontFeatures: [ui.FontFeature.tabularFigures()],
  );
}

// ─────────────────────────────────────────────────────────────
// Building blocks
// ─────────────────────────────────────────────────────────────

class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(10),
    this.radius = 18,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final body = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            HudTheme.seaGlass.withValues(alpha: 0.78),
            HudTheme.abyss.withValues(alpha: 0.62),
          ],
        ),
        border: Border.all(
          color: (borderColor ?? Colors.white).withValues(alpha: 0.16),
        ),
      ),
      child: child,
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: HudTheme.enableBlur
          ? BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: body,
            )
          : body,
    );
  }
}

class HudIconButton extends StatelessWidget {
  const HudIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 42,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: GlassPanel(
          radius: size / 2,
          padding: EdgeInsets.zero,
          child: SizedBox.square(
            dimension: size,
            child: Icon(icon, color: Colors.white, size: size * 0.5),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.color, this.stroke = 4});

  final double progress;
  final Color color;
  final Color track = const Color(0x33FFFFFF);
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );
    final p = progress.clamp(0.0, 1.0);
    if (p <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * p,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.color != color;
}

// ─────────────────────────────────────────────────────────────
// Player status: level ring (XP) + health bar with damage trail
// ─────────────────────────────────────────────────────────────

class PlayerStatusCard extends StatelessWidget {
  const PlayerStatusCard({
    super.key,
    required this.name,
    required this.level,
    required this.xp,
    required this.hp,
    required this.maxHp,
  });

  final String name;
  final int level;

  /// 0..1 progress to next level.
  final double xp;
  final double hp;
  final double maxHp;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
      radius: 30,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: 48,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: xp),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (context, v, child) => CustomPaint(
                painter: _RingPainter(progress: v, color: HudTheme.brass),
                child: child,
              ),
              child: Center(
                child: Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF3FA9D6), Color(0xFF1C5A86)],
                    ),
                  ),
                  child: Text(
                    '$level',
                    style: HudTheme.number.copyWith(fontSize: 16),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 150),
                  child: HealthBar(hp: hp, maxHp: maxHp),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class HealthBar extends StatelessWidget {
  const HealthBar({
    super.key,
    required this.hp,
    required this.maxHp,
    this.width = double.infinity,
    this.height = 14,
  });

  final double hp;
  final double maxHp;
  final double width;
  final double height;

  static Color colorFor(double r) =>
      r > 0.5 ? HudTheme.hpHigh : (r > 0.25 ? HudTheme.hpMid : HudTheme.hpLow);

  @override
  Widget build(BuildContext context) {
    final ratio = maxHp <= 0 ? 0.0 : (hp / maxHp).clamp(0.0, 1.0);

    return SizedBox(
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: Colors.black.withValues(alpha: 0.4)),
            // Slow white trail shows how much was just lost.
            TweenAnimationBuilder<double>(
              tween: Tween<double>(end: ratio),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: v,
                child: ColoredBox(color: Colors.white.withValues(alpha: 0.55)),
              ),
            ),
            // Fast colored fill.
            TweenAnimationBuilder<double>(
              tween: Tween<double>(end: ratio),
              duration: const Duration(milliseconds: 200),
              builder: (context, v, _) {
                final c = colorFor(v);
                return FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: v,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color.lerp(c, Colors.white, 0.25)!, c],
                      ),
                    ),
                  ),
                );
              },
            ),
            CustomPaint(painter: _SegmentPainter(segments: 10)),
            Align(
              alignment: Alignment.topCenter,
              child: FractionallySizedBox(
                heightFactor: 0.45,
                widthFactor: 1,
                child: ColoredBox(color: Colors.white.withValues(alpha: 0.12)),
              ),
            ),
            Center(
              child: Text(
                '${hp.round()} / ${maxHp.round()}',
                style: HudTheme.number.copyWith(
                  fontSize: 10,
                  shadows: const [Shadow(blurRadius: 3, color: Colors.black54)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SegmentPainter extends CustomPainter {
  _SegmentPainter({required this.segments});
  final int segments;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black.withValues(alpha: 0.18)
      ..strokeWidth = 1;
    for (var i = 1; i < segments; i++) {
      final x = size.width * i / segments;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_SegmentPainter old) => old.segments != segments;
}

// ─────────────────────────────────────────────────────────────
// Quest tracker
// ─────────────────────────────────────────────────────────────

class QuestTracker extends StatefulWidget {
  const QuestTracker({
    super.key,
    required this.title,
    required this.objective,
    required this.progress,
    this.icon = Icons.explore_rounded,
    this.onTap,
    this.onLongPress,
  });

  final String title;
  final String objective;
  final double progress;

  /// A picture of the goal (enemy, treasure, harbour...), so the card can
  /// be understood without reading.
  final IconData icon;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  State<QuestTracker> createState() => _QuestTrackerState();
}

class _QuestTrackerState extends State<QuestTracker>
    with SingleTickerProviderStateMixin {
  /// Plays once when the bar fills: a green flash and a popping tick.
  late final AnimationController _done = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void didUpdateWidget(QuestTracker old) {
    super.didUpdateWidget(old);
    if (widget.progress >= 1 && old.progress < 1) _done.forward(from: 0);
  }

  @override
  void dispose() {
    _done.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _done,
      builder: (context, _) {
        final t = _done.value;
        // Rises fast, holds, then fades back to normal.
        final k = _done.isAnimating
            ? (t < 0.15 ? t / 0.15 : (1 - (t - 0.15) / 0.85)).clamp(0.0, 1.0)
            : 0.0;
        return _build(k);
      },
    );
  }

  Widget _build(double k) {
    final title = widget.title;
    final objective = widget.objective;
    final progress = widget.progress;
    final accent = Color.lerp(HudTheme.foam, HudTheme.hpHigh, k)!;
    return GestureDetector(
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 250),
        child: GlassPanel(
          radius: 16,
          padding: const EdgeInsets.fromLTRB(10, 9, 12, 10),
          borderColor: accent,
          // On very narrow phones the compass icon gives way to the text.
          child: LayoutBuilder(
            builder: (context, box) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (box.maxWidth >= 160) ...[
                  Transform.scale(
                    scale: 1 + 0.35 * k,
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: accent.withValues(alpha: 0.15 + 0.3 * k),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.6),
                        ),
                        boxShadow: [
                          if (k > 0)
                            BoxShadow(
                              color: accent.withValues(alpha: 0.6 * k),
                              blurRadius: 14,
                            ),
                        ],
                      ),
                      child: Icon(
                        k > 0 ? Icons.check_rounded : widget.icon,
                        size: 18,
                        color: k > 0 ? Colors.white : HudTheme.foam,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        objective,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: HudTheme.textMuted,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 7),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(end: progress.clamp(0.0, 1.0)),
                          duration: const Duration(milliseconds: 500),
                          builder: (context, v, _) => LinearProgressIndicator(
                            value: v,
                            minHeight: 4,
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.12,
                            ),
                            valueColor: AlwaysStoppedAnimation(accent),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${(progress * 100).round()}%',
                  style: HudTheme.number.copyWith(color: accent, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Currency chip with count-up animation
// ─────────────────────────────────────────────────────────────

class CurrencyChip extends StatelessWidget {
  const CurrencyChip({
    super.key,
    required this.amount,
    this.icon = Icons.monetization_on_rounded,
    this.color = HudTheme.brass,
    this.onAdd,
  });

  final int amount;
  final IconData icon;
  final Color color;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      radius: 30,
      padding: EdgeInsets.fromLTRB(4, 4, onAdd == null ? 14 : 4, 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [color, HudTheme.brassDeep],
              ),
              boxShadow: [
                BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 8),
              ],
            ),
            child: Icon(icon, size: 17, color: Colors.white),
          ),
          const SizedBox(width: 8),
          TweenAnimationBuilder<int>(
            tween: IntTween(end: amount),
            duration: const Duration(milliseconds: 600),
            builder: (context, v, _) => Text('$v', style: HudTheme.number),
          ),
          if (onAdd != null) ...[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: onAdd,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: HudTheme.hpHigh.withValues(alpha: 0.9),
                ),
                child: const Icon(
                  Icons.add_rounded,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Radar mini-map
// ─────────────────────────────────────────────────────────────

enum BlipKind { dot, enemy, objective }

class MapBlip {
  const MapBlip(this.position, this.color, {this.kind = BlipKind.dot});

  /// Position relative to the player, normalized so 1.0 = map edge.
  /// Values beyond 1 are pinned to the rim as off-map indicators.
  final Offset position;
  final Color color;
  final BlipKind kind;
}

class MiniMap extends StatefulWidget {
  const MiniMap({
    super.key,
    this.size = 112,
    this.blips = const [],
    this.islands = const [],
    this.zones = const [],
    this.heading = 0,
  });

  final double size;
  final List<MapBlip> blips;

  /// Nearby islands: centre (1.0 = radar edge) and radius, same scale.
  final List<(Offset, double)> islands;

  /// Dangerous waters (monster lairs): centre and radius, same scale.
  final List<(Offset, double)> zones;

  /// Player heading in radians (0 = north/up, clockwise).
  final double heading;

  @override
  State<MiniMap> createState() => _MiniMapState();
}

class _MiniMapState extends State<MiniMap> with SingleTickerProviderStateMixin {
  late final AnimationController _sweep;

  @override
  void initState() {
    super.initState();
    _sweep = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return SizedBox(
      width: s,
      height: s + 6,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 6,
            child: AnimatedBuilder(
              animation: _sweep,
              builder: (context, child) {
                // The brass rim breathes a soft sea-glass glow.
                final glow = 0.5 + 0.5 * math.sin(_sweep.value * math.pi * 4);
                return Container(
                  width: s,
                  height: s,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: HudTheme.brass.withValues(alpha: 0.85),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 12,
                      ),
                      BoxShadow(
                        color: HudTheme.foam.withValues(
                          alpha: 0.18 + 0.22 * glow,
                        ),
                        blurRadius: 10 + 6 * glow,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: CustomPaint(
                      painter: _MiniMapPainter(
                        sweep: _sweep.value * math.pi * 2,
                        blips: widget.blips,
                        islands: widget.islands,
                        zones: widget.zones,
                        heading: widget.heading,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          // North marker sitting on the brass rim.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: HudTheme.brass,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'N',
                  style: TextStyle(
                    color: HudTheme.abyss,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniMapPainter extends CustomPainter {
  _MiniMapPainter({
    required this.sweep,
    required this.blips,
    required this.islands,
    required this.zones,
    required this.heading,
  });

  final double sweep;
  final List<MapBlip> blips;
  final List<(Offset, double)> islands;
  final List<(Offset, double)> zones;
  final double heading;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final circle = Rect.fromCircle(center: c, radius: r);

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF1A4D66), Color(0xFF0A2232)],
        ).createShader(circle),
    );

    final grid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.08);
    canvas.drawCircle(c, r * 0.33, grid);
    canvas.drawCircle(c, r * 0.66, grid);
    canvas.drawLine(Offset(c.dx, 0), Offset(c.dx, size.height), grid);
    canvas.drawLine(Offset(0, c.dy), Offset(size.width, c.dy), grid);

    // Monster lairs: a red patch of danger.
    for (final (o, zr) in zones) {
      final p = c + o * (r * 0.86);
      final rr = zr * r * 0.86;
      canvas.drawCircle(p, rr, Paint()..color = const Color(0x33E53935));
      canvas.drawCircle(
        p,
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xAAFF5252),
      );
    }

    // Islands: a ring of sand round a green middle.
    final sand = Paint()..color = const Color(0xCCE3C98E);
    final green = Paint()..color = const Color(0xCC3E8F4A);
    for (final (o, ir) in islands) {
      final p = c + o * (r * 0.86);
      final rr = math.max(2.2, ir * r * 0.86);
      canvas.drawCircle(p, rr, sand);
      canvas.drawCircle(p, rr * 0.62, green);
    }

    // Radar sweep.
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(sweep);
    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..shader = SweepGradient(
          colors: [
            Colors.transparent,
            HudTheme.foam.withValues(alpha: 0.0),
            HudTheme.foam.withValues(alpha: 0.32),
          ],
          stops: const [0, 0.78, 1],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: r)),
    );
    canvas.restore();

    for (final b in blips) {
      var v = b.position;
      final offMap = v.distance > 1;
      if (offMap) v = v / v.distance;
      final p = c + v * (r * 0.86);
      final alpha = offMap ? 0.6 : 1.0;
      final color = b.color.withValues(alpha: alpha);

      switch (b.kind) {
        case BlipKind.enemy:
          canvas.drawCircle(
            p,
            6.5,
            Paint()
              ..color = b.color.withValues(alpha: 0.35 * alpha)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
          );
          canvas.drawCircle(p, 3.5, Paint()..color = color);
        case BlipKind.objective:
          canvas.drawCircle(
            p,
            5,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = color,
          );
          canvas.drawCircle(p, 1.8, Paint()..color = color);
        case BlipKind.dot:
          canvas.drawCircle(p, 3, Paint()..color = color);
      }
    }

    // Player arrow.
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(heading);
    final arrow = Path()
      ..moveTo(0, -8)
      ..lineTo(6, 6)
      ..lineTo(0, 3)
      ..lineTo(-6, 6)
      ..close();
    canvas.drawShadow(arrow, Colors.black, 2, false);
    canvas.drawPath(arrow, Paint()..color = Colors.white);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MiniMapPainter old) => true;
}

// ─────────────────────────────────────────────────────────────
// Virtual joystick with direction glow
// ─────────────────────────────────────────────────────────────

class VirtualJoystick extends StatefulWidget {
  const VirtualJoystick({super.key, required this.input, this.size = 140});

  /// Steering written straight into the game's input (each axis -1..1).
  final PlayerInput input;
  final double size;

  @override
  State<VirtualJoystick> createState() => _VirtualJoystickState();
}

class _VirtualJoystickState extends State<VirtualJoystick> {
  // Tracks one finger only, so the fire button can be held at the same time.
  int? _pointer;
  Offset _knob = Offset.zero;

  bool get _active => _pointer != null;
  double get _radius => widget.size / 2;
  double get _maxTravel => _radius * 0.45;

  void _update(Offset local) {
    var d = local - Offset(_radius, _radius);
    if (d.distance > _maxTravel) d = d / d.distance * _maxTravel;
    setState(() => _knob = d);
    widget.input
      ..moveX = d.dx / _maxTravel
      ..moveY = d.dy / _maxTravel;
  }

  void _reset() {
    setState(() {
      _knob = Offset.zero;
      _pointer = null;
    });
    widget.input
      ..moveX = 0
      ..moveY = 0;
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        if (_pointer != null) return;
        _pointer = e.pointer;
        _update(e.localPosition);
      },
      onPointerMove: (e) {
        if (e.pointer == _pointer) _update(e.localPosition);
      },
      onPointerUp: (e) {
        if (e.pointer == _pointer) _reset();
      },
      onPointerCancel: (e) {
        if (e.pointer == _pointer) _reset();
      },
      child: SizedBox.square(
        dimension: widget.size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedOpacity(
              opacity: _active ? 1 : 0.8,
              duration: const Duration(milliseconds: 150),
              child: CustomPaint(
                size: Size.square(widget.size),
                painter: _JoystickBasePainter(direction: _knob),
              ),
            ),
            TweenAnimationBuilder<Offset>(
              tween: Tween<Offset>(end: _knob),
              duration: _active
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              builder: (context, offset, child) =>
                  Transform.translate(offset: offset, child: child),
              child: AnimatedScale(
                scale: _active ? 0.92 : 1,
                duration: const Duration(milliseconds: 120),
                child: Container(
                  width: widget.size * 0.4,
                  height: widget.size * 0.4,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(
                      center: Alignment(-0.3, -0.4),
                      colors: [
                        Color(0xFFFFE6A3),
                        HudTheme.brass,
                        HudTheme.brassDeep,
                      ],
                      stops: [0, 0.5, 1],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.5),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: HudTheme.brass.withValues(alpha: 0.45),
                        blurRadius: 14,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _JoystickBasePainter extends CustomPainter {
  _JoystickBasePainter({required this.direction});
  final Offset direction;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 2;

    canvas.drawCircle(
      c,
      r,
      Paint()..color = HudTheme.abyss.withValues(alpha: 0.35),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: 0.2),
    );
    canvas.drawCircle(
      c,
      r * 0.62,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.08),
    );

    // Compass ticks.
    final tick = Paint()
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.25);
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final dir = Offset(math.cos(a), math.sin(a));
      final len = i.isEven ? 10.0 : 6.0;
      canvas.drawLine(c + dir * (r - 4), c + dir * (r - 4 - len), tick);
    }

    // Direction glow on the rim.
    if (direction.distance > 4) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r - 1),
        direction.direction - 0.45,
        0.9,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..color = HudTheme.brass
          ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 3),
      );
    }
  }

  @override
  bool shouldRepaint(_JoystickBasePainter old) => old.direction != direction;
}

// ─────────────────────────────────────────────────────────────
// Action button with radial cooldown
// ─────────────────────────────────────────────────────────────

class HudActionButton extends StatefulWidget {
  const HudActionButton({
    super.key,
    required this.icon,
    required this.readiness,
    this.onDown,
    this.onUp,
    this.size = 84,
    this.cooldownSeconds,
    this.colors = const [Color(0xFFFF6B6B), Color(0xFFC81E3A)],
    this.semanticLabel,
  });

  final IconData icon;

  /// 0 just used .. 1 ready, reported by the game.
  final ValueListenable<double> readiness;

  /// Finger down / up (hold-to-fire buttons use both).
  final VoidCallback? onDown;
  final VoidCallback? onUp;
  final double size;

  /// Full cooldown length; when given, the seconds left are shown.
  final double? cooldownSeconds;
  final List<Color> colors;
  final String? semanticLabel;

  @override
  State<HudActionButton> createState() => _HudActionButtonState();
}

class _HudActionButtonState extends State<HudActionButton> {
  bool _pressed = false;

  void _down() {
    setState(() => _pressed = true);
    if (widget.readiness.value >= 1) HapticFeedback.lightImpact();
    widget.onDown?.call();
  }

  void _up() {
    if (!_pressed) return;
    setState(() => _pressed = false);
    widget.onUp?.call();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final top = widget.colors.first;
    final bottom = widget.colors.last;

    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: Listener(
        onPointerDown: (_) => _down(),
        onPointerUp: (_) => _up(),
        onPointerCancel: (_) => _up(),
        child: AnimatedScale(
          scale: _pressed ? 0.9 : 1,
          duration: const Duration(milliseconds: 90),
          child: ValueListenableBuilder<double>(
            valueListenable: widget.readiness,
            builder: (context, ready, _) {
              final cooling = ready < 1;
              final remaining = (1 - ready).clamp(0.0, 1.0);
              final secs = (widget.cooldownSeconds ?? 0) * remaining;

              return SizedBox.square(
                dimension: s,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: bottom.withValues(
                                alpha: cooling ? 0 : 0.5,
                              ),
                              blurRadius: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.all(5),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              center: const Alignment(-0.3, -0.4),
                              colors: [
                                Color.lerp(top, Colors.white, 0.3)!,
                                top,
                                bottom,
                              ],
                              stops: const [0, 0.45, 1],
                            ),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.35),
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Icon(
                      widget.icon,
                      size: s * 0.42,
                      color: Colors.white.withValues(alpha: cooling ? 0.45 : 1),
                    ),
                    if (cooling) ...[
                      Positioned.fill(
                        child: Padding(
                          padding: const EdgeInsets.all(5),
                          child: CustomPaint(
                            painter: _CooldownPainter(remaining),
                          ),
                        ),
                      ),
                      if (secs > 0.05)
                        Text(
                          secs >= 1
                              ? '${secs.ceil()}'
                              : secs.toStringAsFixed(1),
                          style: HudTheme.number.copyWith(fontSize: s * 0.26),
                        ),
                    ],
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _RingPainter(
                          progress: ready,
                          color: cooling ? Colors.white : HudTheme.brass,
                          stroke: 3,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _CooldownPainter extends CustomPainter {
  _CooldownPainter(this.remaining);
  final double remaining;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawArc(
      Offset.zero & size,
      -math.pi / 2,
      math.pi * 2 * remaining,
      true,
      Paint()..color = Colors.black.withValues(alpha: 0.5),
    );
  }

  @override
  bool shouldRepaint(_CooldownPainter old) => old.remaining != remaining;
}

// ─────────────────────────────────────────────────────────────
// World-space enemy nameplate (position it with your world→screen projection)
// ─────────────────────────────────────────────────────────────

class EnemyTag extends StatelessWidget {
  const EnemyTag({
    super.key,
    required this.name,
    required this.level,
    required this.hpRatio,
  });

  final String name;
  final int level;
  final double hpRatio;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 16,
              height: 16,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFF8B5CF6),
              ),
              child: Text(
                '$level',
                style: HudTheme.number.copyWith(fontSize: 9),
              ),
            ),
            const SizedBox(width: 4),
            Text(
              name,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                shadows: [Shadow(blurRadius: 3, color: Colors.black)],
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        SizedBox(
          width: 64,
          height: 5,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: Colors.black.withValues(alpha: 0.5)),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: hpRatio.clamp(0.0, 1.0),
                  child: const ColoredBox(color: HudTheme.coral),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Low-health vignette
// ─────────────────────────────────────────────────────────────

class LowHealthVignette extends StatelessWidget {
  const LowHealthVignette({super.key, required this.active});
  final bool active;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: active ? 1 : 0,
        duration: const Duration(milliseconds: 400),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              radius: 1.1,
              colors: [
                Colors.transparent,
                HudTheme.coral.withValues(alpha: 0.45),
              ],
              stops: const [0.6, 1],
            ),
          ),
        ),
      ),
    );
  }
}
