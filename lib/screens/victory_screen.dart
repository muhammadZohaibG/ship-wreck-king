import 'package:flutter/material.dart';

import '../art/palette.dart';
import '../game/game_hud_state.dart';
import '../services/captain_name.dart';
import '../services/services.dart';
import '../widgets/coin_counter.dart';
import '../widgets/game_button.dart';
import '../widgets/game_text.dart';
import '../widgets/wood_panel.dart';

/// Shown over the paused game when a mission is completed.
class VictoryOverlay extends StatelessWidget {
  const VictoryOverlay({
    super.key,
    required this.summary,
    required this.onContinue,
    required this.onDockyard,
    required this.onMenu,
    this.becameKing = false,
    this.offers = const [],
  });

  /// Optional rewarded-ad offers (double loot).
  final List<Widget> offers;

  final SortieSummary summary;
  final VoidCallback onContinue;
  final VoidCallback onDockyard;
  final VoidCallback onMenu;
  final bool becameKing;

  @override
  Widget build(BuildContext context) {
    final reward = summary.completions.fold(0, (a, c) => a + c.coins);
    return Container(
      color: Colors.black.withValues(alpha: 0.55),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
        child: WoodPanel(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.emoji_events, color: Palette.gold, size: 64),
              GameText(
                becameKing
                    ? 'You are the King of the Sea!'
                    : CaptainName.apply(
                        // A voyage with no ships sunk was no battle.
                        summary.kills > 0
                            ? 'Victory, Captain! You won the battle!'
                            : 'Well sailed, Captain! Mission accomplished!',
                        Services.instance.profile.data.captainName,
                      ),
                size: 22,
                display: true,
                color: Palette.gold,
                align: TextAlign.center,
              ),
              const SizedBox(height: 8),
              for (final c in summary.completions)
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 3),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black26,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Palette.health.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle, color: Palette.health),
                      const SizedBox(width: 6),
                      Expanded(
                        child: GameText(
                          'Mission complete: ${c.mission.title}',
                          size: 15,
                        ),
                      ),
                      const CoinIcon(size: 16),
                      const SizedBox(width: 3),
                      DisplayText('+${c.coins}', size: 15),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              _row('Enemy ships sunk', '${summary.kills}'),
              _row('Coins earned this voyage', formatNumber(summary.coins)),
              _row('Mission reward', formatNumber(reward)),
              if (summary.completions.any((c) => c.levelsGained > 0))
                const GameText(
                  '⭐ Captain level up!',
                  size: 15,
                  color: Palette.turquoise,
                  align: TextAlign.center,
                ),
              for (final r in summary.unlockedRegions)
                GameText(
                  '🗺️ New region unlocked: ${r.name}',
                  size: 15,
                  color: Palette.goldLight,
                  align: TextAlign.center,
                ),
              const SizedBox(height: 14),
              for (final o in offers) ...[o, const SizedBox(height: 8)],
              GameButton(
                label: 'Continue',
                icon: Icons.play_arrow,
                tone: ButtonTone.gold,
                onPressed: onContinue,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: GameButton(
                      label: 'Main Menu',
                      icon: Icons.home,
                      fontSize: 15,
                      height: 50,
                      onPressed: onMenu,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GameButton(
                      label: 'Dockyard',
                      icon: Icons.anchor,
                      fontSize: 15,
                      height: 50,
                      tone: ButtonTone.blue,
                      onPressed: onDockyard,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(child: GameText(label, size: 15)),
        DisplayText(value, size: 17),
      ],
    ),
  );
}
