import 'package:flutter/material.dart';

import 'ui/game_style.dart';
import 'game_text.dart';

/// Dark navy glass panel with a thin cyan edge (the shared GamePanel).
class WoodPanel extends StatelessWidget {
  const WoodPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.title,
    this.dark = false,
  });

  final Widget child;
  final EdgeInsets padding;
  final String? title;

  /// Dark translucent variant for overlays on top of the game.
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [Color(0xF2102A3E), Color(0xF5071827)]
              : const [Color(0xE6123349), Color(0xF00A1F2F)],
        ),
        border: Border.all(
          color: GameColors.cyan.withValues(alpha: 0.35),
          width: 1.2,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x80000000),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      padding: padding.add(const EdgeInsets.all(4)),
      child: title == null
          ? child
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GameText(
                  title!,
                  size: 20,
                  display: true,
                  color: GameColors.goldLight,
                  align: TextAlign.center,
                ),
                Container(
                  height: 1.5,
                  margin: const EdgeInsets.only(top: 6, bottom: 12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.transparent,
                        GameColors.cyan.withValues(alpha: 0.7),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
                child,
              ],
            ),
    );
  }
}
