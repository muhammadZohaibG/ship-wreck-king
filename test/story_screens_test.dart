import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/app/app.dart';
import 'package:ship_wreck_king/data/story_data.dart';
import 'package:ship_wreck_king/screens/gameplay_screen.dart';
import 'package:ship_wreck_king/screens/story_player_screen.dart';
import 'package:ship_wreck_king/services/story_service.dart';
import 'package:ship_wreck_king/screens/story_screen.dart';

import 'test_helpers.dart';

final _tapTarget = find
    .descendant(
      of: find.byType(StoryPlayerScreen),
      matching: find.byType(GestureDetector),
    )
    .first;

void main() {
  gameStory();
  for (final size in [const Size(320, 568), const Size(412, 915)]) {
    testWidgets('every story picture paints at $size', (tester) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await setUpServices();
      final pages = [
        for (final s in StoryScene.values) StoryPage('A line of the story.', s),
      ];
      await tester.pumpWidget(
        ShipWreckApp(
          home: StoryPlayerScreen(title: 'Test', pages: pages),
        ),
      );
      for (var i = 0; i < pages.length; i++) {
        await tester.pump(const Duration(milliseconds: 900));
        await tester.pump(const Duration(milliseconds: 900));
        expect(tester.takeException(), isNull, reason: '${pages[i].scene}');
        await tester.tap(_tapTarget, warnIfMissed: false); // finish typing
        await tester.pump();
        await tester.tap(_tapTarget, warnIfMissed: false); // next page
        await tester.pump(const Duration(milliseconds: 800));
      }
    });
  }

  testWidgets('prologue text uses the captain name and the book lists tasks', (
    tester,
  ) async {
    final s = await setUpServices();
    s.profile.data.captainName = 'Zed';
    await tester.pumpWidget(
      ShipWreckApp(
        home: StoryPlayerScreen(title: 'Prologue', pages: kPrologue.sublist(2)),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(_tapTarget, warnIfMissed: false);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(_tapTarget, warnIfMissed: false);
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Zed'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const ShipWreckApp(home: StoryScreen()));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Chapter 1: The Leaky Boat'), findsOneWidget);
    expect(find.text('Learn to Sail'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

void gameStory() {
  testWidgets('the first voyage opens with the first chapter, then plays on', (
    tester,
  ) async {
    final s = await setUpServices();
    s.profile.settings.storyScenes = true;
    await tester.pumpWidget(
      const MaterialApp(home: GameplayScreen(regionId: 'beginners_bay')),
    );
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // Chapter one begins with its story part, and the sea is held still.
    expect(find.byType(StoryPlayerScreen), findsOneWidget);
    expect(find.text('A Boat and a Bay'), findsWidgets);
    expect(StoryService.seen('c1_start'), isTrue);
    // Tap through to the end: the task is shown, then the voyage resumes.
    for (var i = 0; i < 12; i++) {
      if (find.byType(StoryPlayerScreen).evaluate().isEmpty) break;
      await tester.pump(const Duration(seconds: 6));
      if (find.byType(StoryPlayerScreen).evaluate().isEmpty) break;
      await tester.tapAt(const Offset(200, 300));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(StoryPlayerScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
