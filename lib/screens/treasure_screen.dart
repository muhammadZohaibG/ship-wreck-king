import 'package:flutter/material.dart';

import '../art/palette.dart';
import '../models/player_save_data.dart';
import '../services/audio_manager.dart';
import '../services/services.dart';
import '../widgets/coach/coach_tour.dart';
import '../widgets/coin_counter.dart';
import '../widgets/game_button.dart';
import '../widgets/screen_frame.dart';
import '../widgets/toast.dart';
import '../widgets/game_text.dart';
import '../widgets/wood_panel.dart';

/// A captain's trophy: a milestone that pays a one-time coin bounty.
class Trophy {
  const Trophy(this.id, this.title, this.reward, this.target, this.value);

  final String id;
  final String title;
  final int reward;
  final int target;
  final int Function(PlayerSaveData d) value;

  String get flag => 'trophy_$id';
}

final List<Trophy> kTrophies = [
  Trophy('first_blood', 'Sink your first enemy', 50, 1, (d) => d.totalKills),
  Trophy('kills_10', 'Sink 10 enemy ships', 150, 10, (d) => d.totalKills),
  Trophy('kills_50', 'Sink 50 enemy ships', 600, 50, (d) => d.totalKills),
  Trophy('kills_150', 'Sink 150 enemy ships', 1500, 150, (d) => d.totalKills),
  Trophy(
    'treasure_1',
    'Find your first treasure',
    60,
    1,
    (d) => d.treasuresFound,
  ),
  Trophy('treasure_10', 'Find 10 treasures', 400, 10, (d) => d.treasuresFound),
  Trophy('upgrades_10', 'Buy 10 upgrades', 300, 10, (d) => d.upgradesPurchased),
  Trophy('fleet_3', 'Own 3 ships', 500, 3, (d) => d.ownedShips.length),
  Trophy(
    'boss_1',
    'Defeat your first pirate boss',
    800,
    1,
    (d) => d.bossesDefeated,
  ),
  Trophy(
    'sailor',
    'Sail 20,000 leagues',
    250,
    20000,
    (d) => d.distanceSailed.round(),
  ),
];

/// Treasure room: lifetime loot statistics and claimable trophy bounties.
class TreasureScreen extends StatelessWidget {
  const TreasureScreen({super.key});

  void _claim(BuildContext context, Trophy t) {
    final s = Services.instance;
    final d = s.profile.data;
    // Validate again here: progress must be met and the flag unset.
    if (d.flags[t.flag] == true || t.value(d) < t.target) {
      showToast(context, 'This reward is not available yet.', good: false);
      return;
    }
    d.flags[t.flag] = true;
    s.profile.progression.currency.earn(t.reward);
    s.profile.commit();
    s.audio.playSfx(Sfx.treasureOpen);
    showToast(context, 'Reward claimed! +${t.reward} coins');
  }

  @override
  Widget build(BuildContext context) {
    final profile = Services.instance.profile;
    return CoachOnFirstVisit(
      id: 'treasure',
      steps: [
        CoachStep(
          'Your treasure and records: everything you have found, sunk and sailed.',
          target: _kHoard,
        ),
        const CoachStep(
          'Below are trophies. When one glows gold, tap Claim to collect its reward!',
        ),
      ],
      child: ScreenFrame(
        title: 'Treasure',
        child: ListenableBuilder(
          listenable: profile,
          builder: (context, _) {
            final d = profile.data;
            return ListView(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
              children: [
                WoodPanel(
                  key: _kHoard,
                  title: 'Captain\'s Treasure',
                  child: Column(
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CoinIcon(size: 42),
                            const SizedBox(width: 10),
                            DisplayText(formatNumber(d.coins), size: 34),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      _stat(
                        Icons.inventory_2,
                        'Treasures found',
                        '${d.treasuresFound}',
                      ),
                      _stat(
                        Icons.whatshot,
                        'Enemy ships sunk',
                        '${d.totalKills}',
                      ),
                      _stat(
                        Icons.dangerous,
                        'Bosses defeated',
                        '${d.bossesDefeated}',
                      ),
                      _stat(
                        Icons.directions_boat,
                        'Ships owned',
                        '${d.ownedShips.length}',
                      ),
                      _stat(
                        Icons.local_fire_department,
                        'Cannons',
                        '${d.unlockedWeapons.length}',
                      ),
                      _stat(
                        Icons.route,
                        'Distance sailed',
                        formatNumber(d.distanceSailed.round()),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const GameText(
                  'Captain\'s Trophies',
                  size: 20,
                  color: Palette.gold,
                  weight: FontWeight.w800,
                ),
                const SizedBox(height: 6),
                for (final t in kTrophies) _trophy(context, t, d),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _stat(IconData icon, String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Icon(icon, color: Palette.turquoise, size: 20),
        const SizedBox(width: 8),
        Expanded(child: GameText(label, size: 15)),
        DisplayText(value, size: 17),
      ],
    ),
  );

  Widget _trophy(BuildContext context, Trophy t, PlayerSaveData d) {
    final claimed = d.flags[t.flag] == true;
    final v = t.value(d).clamp(0, t.target);
    final ready = !claimed && v >= t.target;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xDD14263A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: claimed
              ? Palette.health
              : ready
              ? Palette.gold
              : Colors.white24,
          width: ready ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.emoji_events,
            color: claimed
                ? Palette.health
                : ready
                ? Palette.gold
                : Colors.white38,
            size: 28,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GameText(t.title, size: 14),
                LinearProgressIndicator(
                  value: v / t.target,
                  minHeight: 5,
                  borderRadius: BorderRadius.circular(3),
                  color: Palette.gold,
                  backgroundColor: Colors.black38,
                ),
                Text(
                  '$v / ${t.target}',
                  style: const TextStyle(fontSize: 11, color: Colors.white60),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          claimed
              ? const GameText('✓ Claimed', size: 13, color: Palette.health)
              : GameButton(
                  label: 'Claim',
                  icon: Icons.card_giftcard,
                  sublabel: '+${t.reward}',
                  height: 42,
                  fontSize: 13,
                  expand: false,
                  tone: ready ? ButtonTone.gold : ButtonTone.wood,
                  enabled: ready,
                  onPressed: () => _claim(context, t),
                ),
        ],
      ),
    );
  }
}

final GlobalKey _kHoard = GlobalKey();
