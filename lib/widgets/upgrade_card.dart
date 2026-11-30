import 'package:flutter/material.dart';

import '../art/palette.dart';
import '../game/progression/progression_manager.dart';
import '../services/monetization/ad_service.dart';
import 'coin_counter.dart';
import 'game_button.dart';
import 'game_text.dart';
import 'monetization/ad_offer_button.dart';
import 'ui/game_style.dart';

/// One upgrade track: level pips, current → next value, cost and button.
class UpgradeCard extends StatelessWidget {
  const UpgradeCard({
    super.key,
    required this.title,
    required this.description,
    required this.level,
    required this.maxLevel,
    required this.current,
    required this.next,
    required this.cost,
    required this.affordable,
    required this.onUpgrade,
    this.icon = Icons.upgrade,
    this.coins,
    this.onAdUpgrade,
  });

  /// Coins the player has; with [onAdUpgrade], used to offer the optional
  /// ad discount when the full price is just out of reach.
  final int? coins;

  /// Buys the upgrade at the ad-discounted price.
  final VoidCallback? onAdUpgrade;

  final String title;
  final String description;
  final int level;
  final int maxLevel;
  final String current;
  final String? next;
  final int cost;
  final bool affordable;
  final VoidCallback onUpgrade;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final maxed = level >= maxLevel;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xCC123349), Color(0xE00A1F2F)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: maxed
              ? GameColors.gold.withValues(alpha: 0.8)
              : affordable
              ? GameColors.emerald.withValues(alpha: 0.55)
              : GameColors.cyan.withValues(alpha: 0.25),
          width: 1.2,
        ),
        boxShadow: [
          if (affordable && !maxed)
            BoxShadow(
              color: GameColors.emerald.withValues(alpha: 0.12),
              blurRadius: 14,
            ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: GameColors.cyan, size: 22),
              const SizedBox(width: 6),
              Expanded(
                child: GameText(
                  title,
                  size: 16,
                  weight: FontWeight.w800,
                  color: GameColors.goldLight,
                ),
              ),
              for (var i = 0; i < maxLevel; i++)
                Container(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsets.only(left: 3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < level
                        ? GameColors.gold
                        : const Color(0xFF173448),
                    border: Border.all(
                      color: i < level
                          ? GameColors.goldLight
                          : GameColors.cyan.withValues(alpha: 0.3),
                    ),
                  ),
                ),
            ],
          ),
          GameText(description, size: 12, color: GameColors.muted),
          const SizedBox(height: 4),
          Row(
            children: [
              GameText('Level $level/$maxLevel', size: 13),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: Text(
                    next == null ? current : '$current  →  $next',
                    style: TextStyle(
                      color: next == null
                          ? GameColors.white
                          : GameColors.emerald,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          maxed
              ? const GameText(
                  '✓ Max level',
                  size: 14,
                  color: Palette.gold,
                  align: TextAlign.center,
                )
              : GameButton(
                  label: 'Upgrade',
                  icon: Icons.arrow_upward,
                  tone: affordable ? ButtonTone.green : ButtonTone.wood,
                  height: 44,
                  fontSize: 15,
                  enabled: affordable,
                  sublabel: null,
                  onPressed: onUpgrade,
                ),
          if (!maxed &&
              !affordable &&
              onAdUpgrade != null &&
              (coins ?? 0) >=
                  ProgressionManager.discounted(
                    cost,
                    ProgressionManager.adDiscount,
                  ))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: AdOfferButton(
                placement: AdPlacement.upgradeDiscount,
                label:
                    'Upgrade for ${formatNumber(ProgressionManager.discounted(cost, ProgressionManager.adDiscount))} (30% off)',
                icon: Icons.local_offer,
                tone: ButtonTone.green,
                height: 46,
                fontSize: 14,
                onRewarded: onAdUpgrade!,
              ),
            ),
          if (!maxed)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CoinIcon(size: 16),
                  const SizedBox(width: 4),
                  DisplayText(
                    formatNumber(cost),
                    size: 14,
                    color: affordable
                        ? Palette.goldLight
                        : const Color(0xFFFF8A80),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
