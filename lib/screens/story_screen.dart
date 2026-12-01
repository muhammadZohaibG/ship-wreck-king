import 'package:flutter/material.dart';

import '../app/game_routes.dart';
import '../data/missions_data.dart';
import '../data/regions_data.dart';
import '../data/story_data.dart';
import '../models/mission_definition.dart';
import '../services/services.dart';
import '../services/story_service.dart';
import '../widgets/game_text.dart';
import '../widgets/screen_frame.dart';
import '../widgets/ui/game_style.dart';
import 'story_player_screen.dart';

/// Plays the opening story. Returns when it is finished or skipped.
Future<void> playPrologue(BuildContext context) async {
  await context.pushGame<bool>(
    const StoryPlayerScreen(
      title: 'The Ship Wreck King',
      pages: kPrologue,
      finishLabel: 'Begin',
    ),
  );
  StoryService.markPrologueSeen();
}

/// Plays one part of the story and remembers it was told.
Future<void> playBeat(BuildContext context, StoryBeat beat) async {
  StoryService.markSeen(beat.id);
  await context.pushGame<bool>(
    StoryPlayerScreen(
      title: beat.title,
      pages: StoryService.pagesOf(beat),
      task: StoryService.taskOf(beat),
    ),
  );
}

/// The story book: every chapter with its story parts and the tasks
/// (missions) that move it on.
class StoryScreen extends StatefulWidget {
  const StoryScreen({super.key});

  @override
  State<StoryScreen> createState() => _StoryScreenState();
}

class _StoryScreenState extends State<StoryScreen> {
  int? _open;

  @override
  Widget build(BuildContext context) {
    final profile = Services.instance.profile;
    return ScreenFrame(
      title: 'Story',
      subtitle: 'The tale of the Ship Wreck King',
      child: ListenableBuilder(
        listenable: profile,
        builder: (context, _) {
          final current = profile.missions.currentMission;
          final here = StoryService.currentChapter(current);
          final open = _open ?? kChapters.indexOf(here);
          return ListView(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
            children: [
              _Tile(
                icon: Icons.menu_book_rounded,
                title: 'Prologue: How it began',
                subtitle: 'The Sea Emperor and the burning harbour',
                accent: GameColors.gold,
                onTap: () => playPrologue(context),
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < kChapters.length; i++) ...[
                _ChapterCard(
                  index: i,
                  chapter: kChapters[i],
                  here: kChapters[i] == here,
                  expanded: open == i,
                  onToggle: () => setState(() => _open = open == i ? -1 : i),
                ),
                const SizedBox(height: 10),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String title, subtitle;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(16),
    onTap: onTap,
    child: Ink(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: GameColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          Icon(icon, color: accent, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GameText(title, size: 17, display: true),
                GameText(subtitle, size: 13, color: GameColors.muted),
              ],
            ),
          ),
          Icon(Icons.play_circle_fill_rounded, color: accent),
        ],
      ),
    ),
  );
}

class _ChapterCard extends StatelessWidget {
  const _ChapterCard({
    required this.index,
    required this.chapter,
    required this.here,
    required this.expanded,
    required this.onToggle,
  });

  final int index;
  final StoryChapter chapter;
  final bool here, expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final profile = Services.instance.profile;
    final done = profile.data.completedMissions;
    final missions = [
      for (final m in kMissions)
        if (m.order >= chapter.firstOrder && m.order <= chapter.lastOrder) m,
    ]..sort((a, b) => a.order.compareTo(b.order));
    final finished = missions.where((m) => done.contains(m.id)).length;
    final complete = finished == missions.length;
    final started = here || complete || finished > 0;
    final beats = [
      for (final b in kStoryBeats)
        if (StoryService.chapterOf(b.order) == chapter &&
            StoryService.seen(b.id))
          b,
    ];
    final accent = complete
        ? GameColors.emerald
        : here
        ? GameColors.gold
        : GameColors.muted;
    return Container(
      decoration: BoxDecoration(
        color: GameColors.surface.withValues(alpha: started ? 1 : 0.6),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: accent.withValues(alpha: here ? 0.9 : 0.4),
          width: here ? 2 : 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: started ? onToggle : null,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: accent.withValues(alpha: 0.2),
                    child: complete
                        ? Icon(Icons.check_rounded, color: accent)
                        : started
                        ? GameText('${index + 1}', size: 17, color: accent)
                        : Icon(Icons.lock_rounded, color: accent, size: 18),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GameText(
                          'Chapter ${index + 1}: ${chapter.title}',
                          size: 17,
                          display: true,
                        ),
                        GameText(
                          started
                              ? chapter.summary
                              : 'Finish the earlier chapters to read on.',
                          size: 13,
                          color: GameColors.muted,
                        ),
                        const SizedBox(height: 2),
                        GameText(
                          '${regionById(chapter.regionId).name}  •  $finished/${missions.length} tasks',
                          size: 12,
                          color: accent,
                        ),
                      ],
                    ),
                  ),
                  if (started)
                    Icon(
                      expanded ? Icons.expand_less : Icons.expand_more,
                      color: GameColors.muted,
                    ),
                ],
              ),
            ),
          ),
          if (started && expanded) ...[
            const Divider(height: 1, color: Colors.white12),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final m in missions) _TaskRow(mission: m),
                  if (beats.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    const GameText(
                      'STORY PARTS',
                      size: 12,
                      color: GameColors.gold,
                      weight: FontWeight.w800,
                    ),
                    for (final b in beats)
                      InkWell(
                        onTap: () => context.pushGame<bool>(
                          StoryPlayerScreen(
                            title: b.title,
                            pages: StoryService.pagesOf(b),
                            finishLabel: 'Close',
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.play_circle_outline_rounded,
                                size: 20,
                                color: GameColors.cyan,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: GameText(
                                  b.title,
                                  size: 15,
                                  color: GameColors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.mission});

  final MissionDefinition mission;

  @override
  Widget build(BuildContext context) {
    final profile = Services.instance.profile;
    final done = profile.data.completedMissions.contains(mission.id);
    final isNow = profile.missions.currentMission?.id == mission.id;
    final color = done
        ? GameColors.emerald
        : isNow
        ? GameColors.gold
        : GameColors.muted;
    final progress = isNow ? profile.missions.progressOf(mission) : 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            done
                ? Icons.check_circle_rounded
                : isNow
                ? Icons.flag_rounded
                : Icons.radio_button_unchecked,
            size: 20,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GameText(
                  mission.title,
                  size: 15,
                  color: isNow ? GameColors.goldLight : GameColors.white,
                ),
                if (done || isNow)
                  GameText(
                    mission.description,
                    size: 13,
                    color: GameColors.muted,
                  ),
                if (isNow) ...[
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: (progress / mission.target).clamp(0.0, 1.0),
                      minHeight: 6,
                      color: GameColors.gold,
                      backgroundColor: Colors.white12,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
