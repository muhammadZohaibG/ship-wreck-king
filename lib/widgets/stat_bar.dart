import 'package:flutter/material.dart';

import '../art/palette.dart';
import 'game_text.dart';

/// Labelled horizontal bar for ship statistics. [next] previews the value
/// after an upgrade.
class StatBar extends StatelessWidget {
  const StatBar({
    super.key,
    required this.label,
    required this.value,
    required this.max,
    required this.display,
    this.next,
    this.color = Palette.turquoise,
  });

  final String label;
  final double value;
  final double max;
  final String display;
  final double? next;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final f = (value / max).clamp(0.0, 1.0);
    final nf = next == null ? null : (next! / max).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(width: 92, child: GameText(label, size: 13)),
          const SizedBox(width: 6),
          Expanded(
            child: Container(
              height: 10,
              decoration: BoxDecoration(
                color: const Color(0xFF061420),
                borderRadius: BorderRadius.circular(6),
              ),
              child: LayoutBuilder(
                builder: (_, c) => Stack(
                  children: [
                    if (nf != null)
                      Positioned(
                        right: 0,
                        width: c.maxWidth * nf,
                        top: 0,
                        bottom: 0,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Palette.health.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                    Positioned(
                      right: 0,
                      width: c.maxWidth * f,
                      top: 0,
                      bottom: 0,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          gradient: LinearGradient(
                            colors: [
                              color,
                              Color.lerp(color, Colors.white, 0.35)!,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 64,
            child: Text(
              display,
              textAlign: TextAlign.left,
              style: const TextStyle(
                fontSize: 12,
                color: Palette.parchment,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Simple health bar with colour shift and a critical pulse.
class HealthIndicator extends StatelessWidget {
  const HealthIndicator({
    super.key,
    required this.current,
    required this.max,
    this.height = 16,
    this.showText = true,
  });

  final double current;
  final double max;
  final double height;
  final bool showText;

  @override
  Widget build(BuildContext context) {
    final f = max <= 0 ? 0.0 : (current / max).clamp(0.0, 1.0);
    final color = f > 0.5
        ? const Color(0xFF19D98B)
        : f > 0.3
        ? const Color(0xFFFFC247)
        : const Color(0xFFFF4D57);
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFF061420),
        borderRadius: BorderRadius.circular(height / 2),
        border: Border.all(color: const Color(0x3316C8E5)),
      ),
      child: Stack(
        children: [
          FractionallySizedBox(
            widthFactor: f,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(height / 2),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color.lerp(color, Colors.white, 0.35)!, color],
                ),
              ),
            ),
          ),
          if (showText)
            Center(
              child: Text(
                '${current.ceil()} / ${max.round()}',
                style: TextStyle(
                  fontSize: height * 0.68,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  height: 1,
                  shadows: const [Shadow(color: Colors.black, blurRadius: 2)],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
