import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../art/palette.dart';
import '../art/side_ship_painter.dart';
import '../art/top_ship_painter.dart';
import '../data/dialogue_data.dart';
import '../data/missions_data.dart';
import '../data/ships_data.dart';
import '../game/progression/progression_manager.dart';
import '../models/ship_definition.dart';
import '../services/audio_manager.dart';
import '../services/services.dart';
import '../widgets/coach/coach_tour.dart';
import '../widgets/coin_counter.dart';
import '../widgets/game_button.dart';
import '../widgets/ui/game_style.dart';
import '../widgets/game_text.dart';
import '../widgets/ocean_background.dart';
import '../widgets/screen_frame.dart';
import 'dock_feedback.dart';

/// Ship gallery: one big animated ship per page, browsed with arrows or a
/// swipe. Buy with earned coins, then choose the active ship.
class ShipCollectionScreen extends StatefulWidget {
  const ShipCollectionScreen({super.key});

  @override
  State<ShipCollectionScreen> createState() => _ShipCollectionScreenState();
}

class _ShipCollectionScreenState extends State<ShipCollectionScreen>
    with SingleTickerProviderStateMixin {
  late final PageController _pages;
  late final Ticker _ticker;
  final ValueNotifier<double> _time = ValueNotifier(0);
  int _index = 0;
  bool _side = false;

  @override
  void initState() {
    super.initState();
    final selected = Services.instance.profile.data.selectedShipId;
    _index = math.max(0, kShips.indexWhere((s) => s.id == selected));
    _pages = PageController(initialPage: _index, viewportFraction: 0.86);
    _ticker = createTicker((d) => _time.value = d.inMicroseconds / 1e6)
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    _pages.dispose();
    super.dispose();
  }

  void _go(int delta) {
    final next = (_index + delta).clamp(0, kShips.length - 1);
    if (next == _index) return;
    Services.instance.click();
    _pages.animateToPage(
      next,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = Services.instance.profile;
    return CoachOnFirstVisit(
      id: 'fleet',
      steps: [
        CoachStep(
          'Your fleet. Switch between the view from above and from the side.',
          target: _kViews,
        ),
        CoachStep(
          'Swipe or tap the arrows to see the next ship. Bigger ships carry more cannons on every side.',
          target: _kNextShip,
        ),
        const CoachStep(
          'Locked ships show what you need to buy them. Choose your active ship here too.',
        ),
      ],
      child: ScreenFrame(
        title: 'Ship Collection',
        showSubtitles: true,
        child: ListenableBuilder(
          listenable: profile,
          builder: (context, _) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ViewChip(
                        key: _kViews,
                        icon: Icons.crop_square,
                        label: 'Top view',
                        on: !_side,
                        onTap: () => setState(() => _side = false),
                      ),
                      const SizedBox(width: 10),
                      _ViewChip(
                        icon: Icons.sailing,
                        label: 'Side view',
                        on: _side,
                        onTap: () => setState(() => _side = true),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PageView.builder(
                      controller: _pages,
                      itemCount: kShips.length,
                      onPageChanged: (i) => setState(() => _index = i),
                      itemBuilder: (context, i) => AnimatedBuilder(
                        animation: _pages,
                        builder: (context, child) {
                          // Neighbouring cards shrink and fade for depth.
                          var page = i.toDouble();
                          if (_pages.position.haveDimensions) {
                            page = _pages.page ?? page;
                          }
                          final d = (page - i).abs().clamp(0.0, 1.0);
                          return Opacity(
                            opacity: 1 - d * 0.45,
                            child: Transform.scale(
                              scale: 1 - d * 0.12,
                              child: child,
                            ),
                          );
                        },
                        child: _ShipPage(
                          ship: kShips[i],
                          time: _time,
                          side: _side,
                          onToggleView: () => setState(() => _side = !_side),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 2,
                      child: _Arrow(
                        icon: Icons.chevron_left,
                        enabled: _index > 0,
                        onTap: () => _go(-1),
                      ),
                    ),
                    Positioned(
                      right: 2,
                      key: _kNextShip,
                      child: _Arrow(
                        icon: Icons.chevron_right,
                        enabled: _index < kShips.length - 1,
                        onTap: () => _go(1),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 70),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < kShips.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: i == _index ? 22 : 9,
                        height: 9,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(5),
                          color: i == _index
                              ? Palette.gold
                              : profile.data.ownedShips.contains(kShips[i].id)
                              ? Palette.parchment.withValues(alpha: 0.6)
                              : Colors.white24,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: enabled ? 1 : 0.25,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          width: 44,
          height: 64,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: const Color(0xD90C2638),
            border: Border.all(
              color: GameColors.cyan.withValues(alpha: 0.7),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: GameColors.cyan.withValues(alpha: 0.25),
                blurRadius: 12,
              ),
            ],
          ),
          child: Icon(icon, color: GameColors.cyan, size: 34),
        ),
      ),
    );
  }
}

class _ShipPage extends StatelessWidget {
  const _ShipPage({
    required this.ship,
    required this.time,
    required this.side,
    required this.onToggleView,
  });

  final ShipDefinition ship;
  final ValueNotifier<double> time;
  final bool side;
  final VoidCallback onToggleView;

  @override
  Widget build(BuildContext context) {
    final profile = Services.instance.profile;
    final prog = profile.progression;
    final owned = profile.data.ownedShips.contains(ship.id);
    final selected = profile.data.selectedShipId == ship.id;
    final stats = prog.statsFor(ship.id);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected
                ? GameColors.gold
                : GameColors.cyan.withValues(alpha: 0.35),
            width: selected ? 2 : 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: (selected ? GameColors.gold : GameColors.cyan).withValues(
                alpha: selected ? 0.3 : 0.12,
              ),
              blurRadius: 20,
            ),
          ],
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0E3550), Color(0xFF071827)],
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            // Animated stage: the ship sails on moving water.
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Tap the ship to flip between top and side view.
                  GestureDetector(
                    onTap: onToggleView,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 350),
                      // Fill the stage; the default layout would give the
                      // painter zero size.
                      layoutBuilder: (current, previous) => Stack(
                        fit: StackFit.expand,
                        children: [...previous, ?current],
                      ),
                      child: RepaintBoundary(
                        key: ValueKey(side),
                        child: CustomPaint(
                          painter: side
                              ? _SideStagePainter(time, ship.style, owned)
                              : _StagePainter(time, ship.style, owned),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    left: 12,
                    right: 12,
                    child: Row(
                      children: [
                        Expanded(
                          child: GameText(
                            ship.name,
                            size: 22,
                            display: true,
                            color: Palette.goldLight,
                            outline: true,
                            maxLines: 1,
                          ),
                        ),
                        _TierStars(tier: ship.tier),
                      ],
                    ),
                  ),
                  if (selected)
                    const Positioned(
                      bottom: 10,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: _Badge('✓ Active Ship', Palette.health),
                      ),
                    )
                  else if (!owned)
                    const Center(
                      child: Icon(Icons.lock, size: 54, color: Colors.white70),
                    ),
                ],
              ),
            ),
            // Icon stat bars instead of text-heavy rows.
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
              child: Column(
                children: [
                  _IconStat(
                    Icons.favorite,
                    Palette.health,
                    stats.maxHealth / 600,
                    'Health',
                    stats.maxHealth.round().toString(),
                  ),
                  _IconStat(
                    Icons.speed,
                    Palette.turquoise,
                    stats.maxSpeed / 240,
                    'Speed',
                    stats.maxSpeed.round().toString(),
                  ),
                  _IconStat(
                    Icons.shield,
                    const Color(0xFF90A4AE),
                    stats.armor / 60,
                    'Armor',
                    stats.armor.round().toString(),
                  ),
                  _IconStat(
                    Icons.local_fire_department,
                    const Color(0xFFFF7043),
                    stats.dps / 60,
                    'Firepower',
                    stats.dps.toStringAsFixed(0),
                  ),
                  const SizedBox(height: 4),
                  _MountRow(ship: ship),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
              child: _Action(ship: ship),
            ),
          ],
        ),
      ),
    );
  }
}

class _TierStars extends StatelessWidget {
  const _TierStars({required this.tier});

  final int tier;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < 6; i++)
        Icon(
          Icons.star,
          size: 16,
          color: i <= tier ? Palette.gold : Colors.white24,
        ),
    ],
  );
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, this.color);

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color, width: 2),
    ),
    child: GameText(text, size: 15, color: color, weight: FontWeight.w800),
  );
}

/// Icon + animated fill bar with the stat's name and value on top.
class _IconStat extends StatelessWidget {
  const _IconStat(this.icon, this.color, this.fraction, this.label, this.value);

  final IconData icon;
  final Color color;
  final double fraction;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(icon, size: 22, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 22,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: fraction.clamp(0.04, 1.0)),
                      duration: const Duration(milliseconds: 700),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, _) => LinearProgressIndicator(
                        value: v,
                        color: color.withValues(alpha: 0.85),
                        backgroundColor: Colors.black38,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        children: [
                          GameText(
                            label,
                            size: 13,
                            weight: FontWeight.w800,
                            color: Colors.white,
                          ),
                          const Spacer(),
                          Text(
                            value,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              shadows: [
                                Shadow(color: Colors.black, blurRadius: 3),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Four little cannon icons around a hull: lit where this ship has a mount.
class _MountRow extends StatelessWidget {
  const _MountRow({required this.ship});

  final ShipDefinition ship;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.gps_fixed, size: 20, color: Palette.gold),
        const SizedBox(width: 6),
        for (final m in Mount.values)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: SizedBox(
              width: 30,
              height: 26,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Center(
                    child: Transform.rotate(
                      angle: m.angle, // icon points up = ship's bow
                      child: Icon(
                        Icons.navigation,
                        size: 20,
                        color: ship.slotsAt(m) > 0
                            ? Palette.gold
                            : Colors.white12,
                      ),
                    ),
                  ),
                  // Two cannons in this direction.
                  if (ship.slotsAt(m) > 1)
                    Positioned(
                      right: -2,
                      top: -4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF7043),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '×${ship.slotsAt(m)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            height: 1.2,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(width: 4),
        Expanded(
          child: GameText(
            'Cannons ${ship.totalCannons}',
            maxLines: 1,
            align: TextAlign.end,
            size: 14,
            weight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.ship});

  final ShipDefinition ship;

  @override
  Widget build(BuildContext context) {
    final profile = Services.instance.profile;
    final owned = profile.data.ownedShips.contains(ship.id);
    final selected = profile.data.selectedShipId == ship.id;
    if (selected) {
      return const SizedBox(height: 50);
    }
    if (owned) {
      return GameButton(
        label: 'Select Ship',
        icon: Icons.check,
        tone: ButtonTone.blue,
        height: 50,
        fontSize: 17,
        onPressed: () {
          final r = profile.transact((p) => p.selectShip(ship.id));
          DockFeedback.report(
            context,
            r,
            successText: '${ship.name} is now your ship!',
            successSfx: Sfx.button,
          );
        },
      );
    }
    final check = profile.progression.checkShipUnlock(ship.id);
    final req = ship.requiredMissionId == null
        ? null
        : missionById(ship.requiredMissionId!);
    final lock = switch (check) {
      TxResult.levelTooLow => (Icons.military_tech, 'LV ${ship.requiredLevel}'),
      TxResult.missionRequired => (Icons.flag, req?.title ?? ''),
      _ => null,
    };
    return Row(
      children: [
        if (lock != null) ...[
          Icon(lock.$1, color: const Color(0xFFFFAB91)),
          const SizedBox(width: 4),
          Flexible(
            child: GameText(
              lock.$2,
              size: 13,
              color: const Color(0xFFFFAB91),
              maxLines: 1,
            ),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          flex: 2,
          child: GameButton(
            label: formatNumber(ship.unlockCost),
            icon: Icons.shopping_cart,
            tone: check == TxResult.success ? ButtonTone.gold : ButtonTone.wood,
            enabled: check == TxResult.success,
            height: 50,
            fontSize: 17,
            // The manager re-validates; a disabled look is not the guard.
            onPressed: () {
              final r = profile.transact((p) => p.unlockShip(ship.id));
              DockFeedback.report(
                context,
                r,
                successText: '${ship.name} purchased!',
                successLine: DialogueEvent.unlockShip,
                successSfx: Sfx.unlock,
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Animated sea with the ship bobbing, rocking and leaving a wake.
class _StagePainter extends CustomPainter {
  _StagePainter(this.time, this.style, this.owned) : super(repaint: time);

  final ValueNotifier<double> time;
  final ShipStyle style;
  final bool owned;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final rect = Offset.zero & size;
    canvas.clipRect(rect);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF2FA6C9), Color(0xFF0E4F72)],
        ).createShader(rect),
    );
    canvas.save();
    canvas.translate(0, (t * 30) % 110);
    OceanPainter.paintGlints(
      canvas,
      Rect.fromLTWH(0, -110, size.width, size.height + 110),
      t,
      cell: 90,
      alpha: 0.3,
    );
    canvas.restore();

    // Ship points up and "sails" forward: wake streams downward.
    // Bigger ships draw bigger, so the fleet's size difference shows.
    final scale = size.height * 0.62 / (style.length * 0.5 + 75);
    final cx = size.width / 2 + math.sin(t * 0.7) * 6;
    final cy = size.height * 0.56 + math.sin(t * 1.6) * 5;
    final foam = Paint();
    for (var i = 1; i <= 16; i++) {
      final y = cy + style.length * scale * 0.45 + i * 9.0;
      final spread = style.beam * scale * 0.25 + i * 2.2;
      foam.color = Palette.foam.withValues(alpha: (1 - i / 16) * 0.45);
      final wob = math.sin(t * 4 - i * 0.6) * 2;
      canvas.drawCircle(Offset(cx - spread + wob, y), 4 + i * 0.35, foam);
      canvas.drawCircle(Offset(cx + spread - wob, y), 4 + i * 0.35, foam);
    }
    // Bow spray.
    for (var k = 0; k < 6; k++) {
      final a = (t * 2.2 + k / 6) % 1.0;
      foam.color = Palette.foam.withValues(alpha: 0.6 * (1 - a));
      final side = k.isEven ? -1 : 1;
      canvas.drawCircle(
        Offset(
          cx + side * (6 + a * 26),
          cy - style.length * scale * 0.48 + a * 18,
        ),
        2.5 + a * 3,
        foam,
      );
    }

    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(-math.pi / 2 + math.sin(t * 1.1) * 0.05);
    canvas.scale(scale);
    if (!owned) {
      canvas.saveLayer(null, Paint()..color = const Color(0x99000000));
    }
    TopShipPainter.paint(
      canvas,
      style,
      billow: 0.75 + 0.2 * math.sin(t * 2),
      time: t,
    );
    if (!owned) {
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: style.length * 2,
          height: style.beam * 3,
        ),
        Paint()
          ..color = const Color(0xAA0B1A26)
          ..blendMode = BlendMode.srcATop,
      );
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StagePainter old) =>
      old.style != style || old.owned != owned;
}

class _ViewChip extends StatelessWidget {
  const _ViewChip({
    super.key,
    required this.icon,
    required this.label,
    required this.on,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Services.instance.click();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: on ? GameColors.goldGradient : null,
          color: on ? null : const Color(0xCC0C2638),
          border: Border.all(
            color: on
                ? GameColors.goldLight
                : GameColors.cyan.withValues(alpha: 0.4),
            width: 1.2,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 18,
              color: on ? GameColors.navy : GameColors.muted,
            ),
            const SizedBox(width: 6),
            GameText(
              label,
              size: 14,
              color: on ? GameColors.navy : GameColors.white,
              weight: FontWeight.w800,
              shadow: false,
            ),
          ],
        ),
      ),
    );
  }
}

/// Side view: sunset sky, rolling waves and the galleon in this ship's
/// colours, scaled by the ship's real size.
class _SideStagePainter extends CustomPainter {
  _SideStagePainter(this.time, this.style, this.owned) : super(repaint: time);

  final ValueNotifier<double> time;
  final ShipStyle style;
  final bool owned;

  void _wave(
    Canvas c,
    Size s,
    double t,
    double top,
    Color color,
    double amp,
    double phase,
  ) {
    final p = Path()..moveTo(0, s.height);
    for (var x = 0.0; x <= s.width + 8; x += 8) {
      p.lineTo(
        x,
        top +
            math.sin(x * 0.03 + t * 1.6 + phase) * amp +
            math.sin(x * 0.07 - t * 1.1 + phase) * amp * 0.4,
      );
    }
    p
      ..lineTo(s.width, s.height)
      ..close();
    c.drawPath(p, Paint()..color = color);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final rect = Offset.zero & size;
    canvas.clipRect(rect);
    final horizon = size.height * 0.58;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1B3B6F), Color(0xFF6B4B8A), Color(0xFFF2A65A)],
          stops: [0, 0.5, 1],
        ).createShader(Rect.fromLTWH(0, 0, size.width, horizon)),
    );
    canvas.drawCircle(
      Offset(size.width * 0.75, horizon - 10),
      size.width * 0.09,
      Paint()..color = const Color(0xFFFFE0A0),
    );
    // Drifting clouds.
    final cloud = Paint()..color = Colors.white.withValues(alpha: 0.18);
    for (var i = 0; i < 4; i++) {
      final x = ((i * 0.31 + t * 0.012) % 1.2 - 0.1) * size.width;
      final y = size.height * (0.12 + i * 0.07);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: 90, height: 22),
        cloud,
      );
    }
    canvas.drawRect(
      Rect.fromLTWH(0, horizon, size.width, size.height - horizon),
      Paint()..color = const Color(0xFF0E4F72),
    );
    _wave(canvas, size, t, horizon + 4, const Color(0xFF1A6A94), 3, 0);

    final w = size.width * (0.42 + (style.length - 52) / 98 * 0.4);
    final cx = size.width / 2;
    final cy = horizon + size.height * 0.12 + math.sin(t * 1.5) * 4;
    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(math.sin(t * 1.2) * 0.035);
    if (!owned) canvas.saveLayer(null, Paint());
    SideShipPainter.paint(
      canvas,
      width: w,
      time: t,
      hull: style.hull,
      hullDark: style.hullDark,
      sail: style.sail,
      trim: style.goldTrim ? Palette.gold : style.sailTrim,
      flag: style.flag,
      cannonFlash: ((t * 0.4) % 1.0) < 0.06 ? 1 - ((t * 0.4) % 1.0) / 0.06 : 0,
    );
    if (!owned) {
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(0, -w * 0.4),
          width: w * 2,
          height: w * 2,
        ),
        Paint()
          ..color = const Color(0xAA0B1A26)
          ..blendMode = BlendMode.srcATop,
      );
      canvas.restore();
    }
    canvas.restore();
    // Foreground waves hide the waterline for depth.
    _wave(canvas, size, t, cy + w * 0.1, const Color(0xCC1F7FB0), 5, 2);
    _wave(canvas, size, t * 1.2, cy + w * 0.2, const Color(0xFF13608A), 7, 4);
  }

  @override
  bool shouldRepaint(_SideStagePainter old) =>
      old.style != style || old.owned != owned;
}

final GlobalKey _kViews = GlobalKey(), _kNextShip = GlobalKey();
