import 'package:flutter/material.dart';

import '../app/game_routes.dart';
import '../art/palette.dart';
import '../data/missions_data.dart';
import '../data/regions_data.dart';
import '../models/mission_definition.dart';
import '../services/services.dart';
import '../widgets/coach/coach_tour.dart';
import '../widgets/coin_counter.dart';
import '../widgets/game_button.dart';
import '../widgets/screen_frame.dart';
import '../widgets/game_text.dart';
import '../widgets/mission_hint.dart';
import 'dockyard_screen.dart';
import 'gameplay_screen.dart';

/// Mission log: completed, active and locked missions with progress.
class MissionsScreen extends StatelessWidget {
  const MissionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final profile = Services.instance.profile;
    return CoachOnFirstVisit(
      id: 'missions',
      steps: [
        CoachStep(
          'Your missions, in order. The gold one is your current mission: tap it for a hint or to sail straight there.',
          target: _kFirstMission,
        ),
        const CoachStep(
          'Finish missions for coins and to unlock new seas and ships.',
        ),
      ],
      child: ScreenFrame(
        title: 'Missions',
        child: ListenableBuilder(
          listenable: profile,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
            children: [
              for (final m in kMissions)
                MissionCard(
                  key: m == profile.missions.currentMission
                      ? _kFirstMission
                      : null,
                  mission: m,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class MissionCard extends StatelessWidget {
  const MissionCard({super.key, required this.mission});

  final MissionDefinition mission;

  @override
  Widget build(BuildContext context) {
    final profile = Services.instance.profile;
    final missions = profile.missions;
    final done = missions.isCompleted(mission.id);
    final active = missions.isActive(mission);
    final progress = missions.progressOf(mission);
    final current = missions.currentMission?.id == mission.id;
    final region = regionById(mission.regionId);
    final regionOpen = profile.progression.isRegionUnlocked(region.id);
    final color = done
        ? Palette.health
        : (active ? Palette.gold : Colors.white24);

    return GestureDetector(
      onTap: () => showMissionHint(context, mission),
      child: Opacity(
        opacity: done || active ? 1 : 0.55,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xDD14263A),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color, width: current ? 2.5 : 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 15,
                    backgroundColor: color.withValues(alpha: 0.25),
                    child: done
                        ? const Icon(
                            Icons.check,
                            color: Palette.health,
                            size: 18,
                          )
                        : active
                        ? DisplayText('${mission.order}', size: 14)
                        : const Icon(
                            Icons.lock,
                            size: 16,
                            color: Colors.white54,
                          ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GameText(
                      mission.title,
                      size: 17,
                      weight: FontWeight.w800,
                      color: done ? Palette.health : Palette.parchment,
                    ),
                  ),
                  const CoinIcon(size: 16),
                  const SizedBox(width: 3),
                  DisplayText(formatNumber(mission.coinReward), size: 14),
                ],
              ),
              const SizedBox(height: 2),
              GameText(mission.description, size: 13, color: Colors.white70),
              GameText(
                'Region: ${region.name}',
                size: 12,
                color: Palette.turquoise,
              ),
              const GameText(
                '💡 Tap for a hint',
                size: 12,
                color: Palette.goldLight,
              ),
              if (active) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      mission.objective == MissionObjective.sailDistance
                          ? '${(progress * 100 / mission.target).floor()}%'
                          : '$progress/${mission.target}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: LinearProgressIndicator(
                        value: progress / mission.target,
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(4),
                        color: Palette.gold,
                        backgroundColor: Colors.black38,
                      ),
                    ),
                  ],
                ),
                if (current &&
                    regionOpen &&
                    !mission.objective.isDockyardTask) ...[
                  const SizedBox(height: 8),
                  GameButton(
                    label: 'Play Mission',
                    icon: Icons.sailing,
                    tone: ButtonTone.gold,
                    height: 44,
                    fontSize: 16,
                    onPressed: () {
                      profile.transact((p) => p.selectRegion(region.id));
                      context.replaceGame(GameplayScreen(regionId: region.id));
                    },
                  ),
                ],
                if (current && mission.objective.isDockyardTask) ...[
                  const SizedBox(height: 8),
                  GameButton(
                    label: 'Open Dockyard',
                    icon: Icons.anchor,
                    tone: ButtonTone.blue,
                    height: 44,
                    fontSize: 16,
                    onPressed: () => context.pushGame(const DockyardScreen()),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

final GlobalKey _kFirstMission = GlobalKey();
