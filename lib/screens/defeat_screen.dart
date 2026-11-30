import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../art/palette.dart';
import '../art/side_ship_painter.dart';
import '../game/game_hud_state.dart';
import '../widgets/coin_counter.dart';
import '../widgets/game_button.dart';
import '../widgets/game_text.dart';
import '../widgets/wood_panel.dart';

/// Shown when the player's ship sinks: a big round "watch an ad to revive"
/// button and a way back to the Dockyard, nothing else.
class DefeatOverlay extends StatelessWidget {
  const DefeatOverlay({
    super.key,
    required this.summary,
    required this.onDockyard,
    this.offers = const [],
  });

  final SortieSummary summary;

  /// The optional rewarded-ad revive, drawn as a big round button.
  final List<Widget> offers;
  final VoidCallback onDockyard;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xAA1A0505),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
        child: WoodPanel(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 124, child: _SinkingShip()),
              const GameText(
                'Your ship has sunk...',
                size: 22,
                display: true,
                color: Color(0xFFFF8A80),
                align: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Expanded(
                    child: GameText('Coins earned this run', size: 15),
                  ),
                  const CoinIcon(size: 18),
                  const SizedBox(width: 4),
                  DisplayText(formatNumber(summary.coins), size: 17),
                ],
              ),
              Row(
                children: [
                  const Expanded(child: GameText('Enemies sunk', size: 15)),
                  DisplayText('${summary.kills}', size: 17),
                ],
              ),
              const SizedBox(height: 14),
              for (final o in offers) ...[
                Center(child: o),
                const SizedBox(height: 14),
              ],
              GameButton(
                label: 'Dockyard',
                icon: Icons.anchor,
                tone: ButtonTone.blue,
                onPressed: onDockyard,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SinkingShip extends StatefulWidget {
  const _SinkingShip();

  @override
  State<_SinkingShip> createState() => _SinkingShipState();
}

class _SinkingShipState extends State<_SinkingShip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, _) => CustomPaint(painter: _SinkPainter(_c.value)),
  );
}

class _SinkPainter extends CustomPainter {
  _SinkPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final sink = (t * 1.2).clamp(0.0, 1.0);
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, w, h * 0.72));
    canvas.translate(w / 2, h * 0.55 + sink * h * 0.35);
    canvas.rotate(-0.25 - sink * 0.35);
    SideShipPainter.paint(
      canvas,
      width: math.min(w * 0.55, 180),
      time: t * 4,
      hull: const Color(0xFF6B3A1E),
      hullDark: const Color(0xFF3A1E0E),
      sail: const Color(0xFFBFB49A),
      trim: Palette.goldDeep,
      flag: const Color(0xFF222222),
    );
    canvas.restore();
    final water = Path()..moveTo(0, h);
    for (var x = 0.0; x <= w; x += 6) {
      water.lineTo(x, h * 0.7 + math.sin(x * 0.05 + t * 12) * 3);
    }
    water
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(water, Paint()..color = const Color(0xFF1B6A96));
    final bubble = Paint()..color = Colors.white.withValues(alpha: 0.7);
    for (var i = 0; i < 6; i++) {
      final bt = (t * 2 + i / 6) % 1.0;
      canvas.drawCircle(
        Offset(w / 2 - 30 + i * 12.0, h * 0.72 - bt * 30),
        2 + i % 3,
        bubble,
      );
    }
  }

  @override
  bool shouldRepaint(_SinkPainter old) => old.t != t;
}
