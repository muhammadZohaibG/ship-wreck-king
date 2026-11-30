import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/app/app.dart';
import 'package:ship_wreck_king/screens/main_menu_screen.dart';
import 'package:ship_wreck_king/widgets/coach/coach_tour.dart';

import 'test_helpers.dart';

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('the pirate walks a new player through the home screen once', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final s = await setUpServices();
    s.profile.data
      ..captainName = 'Zohaib'
      ..flags[kTourOnFlag] = true;
    await tester.pumpWidget(const ShipWreckApp(home: MainMenuScreen()));
    await settle(tester);
    // Greeting by name, then he points at the coins.
    expect(find.textContaining('Welcome aboard, Zohaib!'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await settle(tester);
    expect(find.textContaining('your gold coins'), findsOneWidget);
    expect(find.text('2/11'), findsOneWidget);
    // Skipping ends this screen's tour; other screens still get theirs.
    await tester.tap(find.text('Skip tour'));
    await settle(tester);
    expect(find.textContaining('your gold coins'), findsNothing);
    expect(s.profile.data.flags['tour_home'], isTrue);
    expect(CoachTour.enabled, isTrue);
    expect(CoachTour.seen('battle'), isFalse);
  });

  testWidgets('players who know the game see no tour', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final s = await setUpServices();
    s.profile.data.captainName = 'Ali';
    await tester.pumpWidget(const ShipWreckApp(home: MainMenuScreen()));
    await settle(tester);
    expect(find.text('Skip tour'), findsNothing);
  });
}
