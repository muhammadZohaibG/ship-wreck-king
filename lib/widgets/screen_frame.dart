import 'package:flutter/material.dart';

import '../services/services.dart';
import 'coin_counter.dart';
import 'game_button.dart';
import 'subtitle_overlay.dart';
import 'game_text.dart';
import 'ui/game_background.dart';
import 'ui/game_style.dart';

/// Common layout for menu screens: deep-sea backdrop, back button, title
/// and live coin balance.
class ScreenFrame extends StatelessWidget {
  const ScreenFrame({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.onBack,
    this.showSubtitles = false,
    this.deep = const Color(0xFF0B3C5D),
    this.shallow = const Color(0xFF14628C),
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final VoidCallback? onBack;
  final bool showSubtitles;
  final Color deep;
  final Color shallow;

  @override
  Widget build(BuildContext context) {
    final s = Services.instance;
    return Scaffold(
      backgroundColor: GameColors.navy,
      body: GameBackground(
        tint: deep == const Color(0xFF0B3C5D) ? null : shallow,
        child: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                    child: Row(
                      children: [
                        RoundIconButton(
                          icon: Icons.arrow_back_rounded,
                          tooltip: 'Back',
                          size: 44,
                          onPressed:
                              onBack ?? () => Navigator.of(context).maybePop(),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerStart,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                GameText(
                                  title,
                                  size: 24,
                                  display: true,
                                  color: GameColors.goldLight,
                                ),
                                if (subtitle != null)
                                  GameText(
                                    subtitle!,
                                    size: 12,
                                    color: GameColors.muted,
                                    shadow: false,
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ListenableBuilder(
                          listenable: s.profile,
                          builder: (_, _) => CoinCounter(
                            coins: s.profile.data.coins,
                            size: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Hairline under the header.
                  Container(
                    height: 1,
                    margin: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          GameColors.cyan.withValues(alpha: 0.4),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  // On tablets, content keeps a comfortable reading width.
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 680),
                        child: child,
                      ),
                    ),
                  ),
                ],
              ),
              if (showSubtitles)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 12,
                  child: SubtitleOverlay(dialogue: s.dialogue, compact: true),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
