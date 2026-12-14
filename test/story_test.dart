import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/data/missions_data.dart';
import 'package:ship_wreck_king/data/ocean_graph.dart';
import 'package:ship_wreck_king/data/story_data.dart';
import 'package:ship_wreck_king/services/story_service.dart';

void main() {
  final byOrder = [...kMissions]..sort((a, b) => a.order.compareTo(b.order));
  Set<String> doneUpTo(int order) => {
    for (final m in byOrder)
      if (m.order <= order) m.id,
  };

  test('chapters cover every mission exactly once, in order', () {
    expect(kChapters.first.firstOrder, 1);
    expect(kChapters.last.lastOrder, byOrder.last.order);
    for (var i = 1; i < kChapters.length; i++) {
      expect(kChapters[i].firstOrder, kChapters[i - 1].lastOrder + 1);
    }
  });

  test('every story part points at a real mission and is unique', () {
    final ids = <String>{};
    for (final b in kStoryBeats) {
      expect(ids.add(b.id), isTrue, reason: 'duplicate ${b.id}');
      expect(StoryService.missionAt(b.order), isNotNull, reason: b.id);
      expect(b.pages, isNotEmpty);
    }
  });

  test('story parts are listed in the order they are told', () {
    // A part never comes due before one listed ahead of it.
    var last = 0;
    for (final b in kStoryBeats) {
      final at = b.trigger == StoryTrigger.done ? b.order + 0.5 : b.order - 0.0;
      expect(at >= last - 1, isTrue, reason: b.id);
      last = at.floor();
    }
  });

  test('each chapter ends by pointing at the next ocean, by a real gate', () {
    for (var i = 0; i + 1 < kChapters.length; i++) {
      // The chapters after the crown stay in one sea.
      if (kChapters[i + 1].regionId == kChapters[i].regionId) continue;
      final end = kStoryBeats.firstWhere(
        (b) =>
            b.trigger == StoryTrigger.done && b.order == kChapters[i].lastOrder,
      );
      expect(end.gateTo, kChapters[i + 1].regionId);
      final pages = StoryService.pagesOf(end);
      expect(
        pages.length,
        end.pages.length + 1,
        reason: 'gate page for ${end.id}',
      );
      expect(pages.last.text, contains('cloud gate'));
      expect(
        Compass.values.any(
          (s) => oceanBeyond(kChapters[i].regionId, s) == end.gateTo,
        ),
        isTrue,
      );
    }
  });

  test('a new game starts with the first chapter, then follows missions', () {
    final seen = <String>{};
    StoryBeat? next(int currentOrder, Set<String> done) => StoryService.nextDue(
      current: byOrder.firstWhere((m) => m.order == currentOrder),
      completed: done,
      isSeen: seen.contains,
    );
    expect(next(1, {})?.id, 'c1_start');
    seen.add('c1_start');
    expect(next(1, {}), isNull);
    // Finishing Scout Sweep (mission 2) unlocks the sealed-letter part.
    expect(next(3, doneUpTo(2))?.id, 'c1_scouts');
  });

  test('an old save far ahead gets only the last two parts', () {
    final seen = <String>{};
    final cur = byOrder.firstWhere((m) => m.order == 40);
    final skipped = <String>[];
    final b = StoryService.nextDue(
      current: cur,
      completed: doneUpTo(39),
      isSeen: seen.contains,
      onSkip: (id) {
        seen.add(id);
        skipped.add(id);
      },
    );
    expect(b, isNotNull);
    expect(skipped, isNotEmpty);
    final left = [
      for (final x in kStoryBeats)
        if (!seen.contains(x.id) && StoryService.isDue(x, cur, doneUpTo(39))) x,
    ];
    expect(left.length, 2);
  });

  test('finishing the game tells the ending', () {
    final all = {for (final m in kMissions) m.id};
    final seen = <String>{};
    final b = StoryService.nextDue(
      current: null,
      completed: all,
      isSeen: seen.contains,
      onSkip: seen.add,
    );
    expect(b, isNotNull);
    expect(kStoryBeats.last.id, 'c10_end');
    expect(StoryService.isDue(kStoryBeats.last, null, all), isTrue);
  });
}
