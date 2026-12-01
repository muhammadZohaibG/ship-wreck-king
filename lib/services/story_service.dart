import '../data/missions_data.dart';
import '../data/ocean_graph.dart';
import '../data/regions_data.dart';
import '../data/story_data.dart';
import '../models/mission_definition.dart';
import 'services.dart';

/// Decides which part of the story is due and remembers which have been
/// told. Progress lives in the save's `flags`, so it survives restarts.
class StoryService {
  const StoryService._();

  static const String prologueFlag = 'story_prologue';

  /// Whether the story is told on its own (the Story book always works).
  static bool get enabled => Services.instance.profile.settings.storyScenes;

  static String _flag(String beatId) => 'story_$beatId';

  static Map<String, bool> get _flags => Services.instance.profile.data.flags;

  static bool prologueSeen() => _flags[prologueFlag] == true;

  static void markPrologueSeen() => _mark(prologueFlag);

  static bool seen(String beatId) => _flags[_flag(beatId)] == true;

  static void markSeen(String beatId) => _mark(_flag(beatId));

  static void _mark(String flag) {
    if (_flags[flag] == true) return;
    _flags[flag] = true;
    Services.instance.profile.commit();
  }

  /// The captain's name, or "Captain" before one is chosen.
  static String captainName() {
    final n = Services.instance.profile.data.captainName;
    return n.trim().isEmpty ? 'Captain' : n.trim();
  }

  static String fill(String text) => text.replaceAll('{name}', captainName());

  // ------------------------------------------------------------- queries

  static MissionDefinition? missionAt(int order) {
    for (final m in kMissions) {
      if (m.order == order) return m;
    }
    return null;
  }

  static StoryChapter chapterOf(int order) {
    for (final c in kChapters) {
      if (order <= c.lastOrder) return c;
    }
    return kChapters.last;
  }

  /// The chapter the captain is in now.
  static StoryChapter currentChapter(MissionDefinition? current) =>
      current == null ? kChapters.last : chapterOf(current.order);

  /// Whether [beat] has come due.
  static bool isDue(
    StoryBeat beat,
    MissionDefinition? current,
    Set<String> completed,
  ) {
    switch (beat.trigger) {
      case StoryTrigger.reach:
        // Reached when the current mission is this one or a later one.
        final reached = current == null || current.order >= beat.order;
        return reached;
      case StoryTrigger.done:
        final m = missionAt(beat.order);
        return m != null && completed.contains(m.id);
    }
  }

  /// The next story part to tell, or null. A save that is far ahead (an old
  /// game) does not get the whole story at once: all but the last two parts
  /// are quietly counted as told, and stay in the Story book to read.
  static StoryBeat? nextDue({
    required MissionDefinition? current,
    required Set<String> completed,
    required bool Function(String id) isSeen,
    void Function(String id)? onSkip,
  }) {
    final unseen = [
      for (final b in kStoryBeats)
        if (!isSeen(b.id) && isDue(b, current, completed)) b,
    ];
    if (unseen.length > 2 && onSkip != null) {
      for (final b in unseen.take(unseen.length - 2)) {
        onSkip(b.id);
      }
      return unseen[unseen.length - 2];
    }
    return unseen.isEmpty ? null : unseen.first;
  }

  /// The next part due for the current save.
  static StoryBeat? pending() {
    if (!enabled) return null;
    final profile = Services.instance.profile;
    return nextDue(
      current: profile.missions.currentMission,
      completed: profile.data.completedMissions,
      isSeen: seen,
      onSkip: markSeen,
    );
  }

  // --------------------------------------------------------------- pages

  /// The pages of [beat], with the gate and task pages added on the end.
  static List<StoryPage> pagesOf(StoryBeat beat) {
    final from = chapterOf(beat.order).regionId;
    final to = beat.gateTo;
    final pages = [...beat.pages];
    if (to != null) {
      for (final side in Compass.values) {
        if (oceanBeyond(from, side) == to) {
          pages.add(
            StoryPage(
              'A cloud gate opens to the ${side.label.toLowerCase()}. Sail ${side.label.toLowerCase()} to the edge of the sea to reach ${regionById(to).name}.',
              StoryScene.dawn,
            ),
          );
          break;
        }
      }
    }
    return pages;
  }

  /// The mission whose task this part ends with, if any.
  static MissionDefinition? taskOf(StoryBeat beat) =>
      beat.showTask ? missionAt(beat.order) : null;
}
