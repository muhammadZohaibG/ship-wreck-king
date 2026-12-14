import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/app/app.dart';
import 'package:ship_wreck_king/game/progression/progression_manager.dart';
import 'package:ship_wreck_king/screens/dockyard_screen.dart';
import 'package:ship_wreck_king/screens/loading_screen.dart';
import 'package:ship_wreck_king/screens/main_menu_screen.dart';
import 'package:ship_wreck_king/screens/settings_screen.dart';
import 'package:ship_wreck_king/screens/ship_collection_screen.dart';

import 'package:ship_wreck_king/screens/tutorial_screen.dart';
import 'package:ship_wreck_king/services/services.dart';

import 'test_helpers.dart';

Future<void> pumpFor(WidgetTester tester, Duration d) async {
  final steps = d.inMilliseconds ~/ 50;
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  testWidgets('loading screen reflects real tasks then opens the next screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await setUpServices();
    var ran = 0;
    await tester.pumpWidget(
      ShipWreckApp(
        home: LoadingScreen(
          tasks: [
            LoadTask(1, () async => ran++),
            LoadTask(
              1,
              () async => throw Exception('missing asset'),
            ), // must not freeze
            LoadTask(2, () async => ran++),
          ],
          next: () => const Scaffold(body: Text('NEXT')),
        ),
      ),
    );
    expect(find.text('Created by Muhammad Zohaib'), findsOneWidget);
    await pumpFor(tester, const Duration(seconds: 2));
    expect(ran, 2);
    expect(find.text('100%'), findsWidgets);
    // Tap the scene (not the subtitle bubble, which only skips a line).
    await tester.tapAt(const Offset(30, 600));
    await pumpFor(tester, const Duration(seconds: 2));
    // First launch asks for the player's name before continuing.
    expect(
      find.textContaining('what should the crew call ye?'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), '  Zohaib  ');
    await tester.pump();
    await tester.tap(find.text('Set Sail'));
    await pumpFor(tester, const Duration(seconds: 1));
    expect(Services.instance.profile.data.captainName, 'Zohaib');
    // The mascot asks whether the player is new, by name.
    expect(find.textContaining('Ahoy, Zohaib!'), findsOneWidget);
    await tester.tap(find.text('I already know how to play'));
    await pumpFor(tester, const Duration(seconds: 1));
    expect(find.text('NEXT'), findsOneWidget);
    expect(Services.instance.profile.data.flags['tutorial_offered'], isTrue);
  });

  testWidgets('new players get the guided tour', (tester) async {
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final s = await setUpServices();
    s.profile.data.captainName = 'Ali';
    await tester.pumpWidget(
      ShipWreckApp(
        home: TutorialOfferScreen(
          next: () => const Scaffold(body: Text('NEXT')),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text("I'm new: show me how"));
    await pumpFor(tester, const Duration(seconds: 1));
    // The guided tour is switched on; each screen runs its own.
    expect(find.text('NEXT'), findsOneWidget);
    expect(s.profile.data.flags['tutorial_on'], isTrue);
  });

  testWidgets('with a saved name the loading screen goes straight on', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final s = await setUpServices();
    s.profile.data.captainName = 'Ali';
    await tester.pumpWidget(
      ShipWreckApp(
        home: LoadingScreen(
          tasks: [LoadTask(1, () async {})],
          next: () => const Scaffold(body: Text('NEXT')),
        ),
      ),
    );
    await pumpFor(tester, const Duration(seconds: 2));
    await tester.tapAt(const Offset(30, 600));
    await pumpFor(tester, const Duration(seconds: 2));
    expect(find.text('NEXT'), findsOneWidget);
  });

  testWidgets('main menu shows saved stats and all seven buttons', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final s = await setUpServices();
    s.profile.data.totalKills = 12;
    await tester.pumpWidget(const ShipWreckApp(home: MainMenuScreen()));
    await tester.pump(const Duration(milliseconds: 100));
    for (final label in [
      'Start Game',
      'Dockyard',
      'Ship Collection',
      'Missions',
      'Treasure',
      'Settings',
      'Exit',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('Pirate Skiff'), findsOneWidget); // current ship name
    expect(find.text('12'), findsWidgets); // ships destroyed
    expect(find.text('Learn to Sail'), findsOneWidget); // current mission

    await tester.ensureVisible(find.text('Settings'));
    await tester.tap(find.text('Settings'));
    await pumpFor(tester, const Duration(milliseconds: 600));
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('settings toggles persist to the save', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final s = await setUpServices();
    await tester.pumpWidget(const ShipWreckApp(home: SettingsScreen()));
    await tester.pump(const Duration(milliseconds: 100));
    expect(s.profile.settings.aimAssist, isTrue);
    await tester.scrollUntilVisible(
      find.text('Smart fire (only cannons facing an enemy)'),
      200,
    );
    await tester.pump(const Duration(milliseconds: 100));
    final aim = find
        .ancestor(
          of: find.text('Smart fire (only cannons facing an enemy)'),
          matching: find.byType(Row),
        )
        .first;
    await tester.tap(find.descendant(of: aim, matching: find.byType(Switch)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(s.profile.settings.aimAssist, isFalse);
  });

  testWidgets('dockyard repair with insufficient coins changes nothing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final s = await setUpServices();
    s.profile.progression.setHealth('skiff', 20);
    s.profile.data.coins = 0;
    await tester.pumpWidget(const ShipWreckApp(home: DockyardScreen()));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('HEALTH'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('FULL REPAIR'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(s.profile.data.coins, 0);
    expect(s.profile.progression.activeHealth, 20);
    expect(find.text(kTxMessages[TxResult.insufficientFunds]!), findsOneWidget);

    s.profile.data.coins = 500;
    s.profile.commit();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('FULL REPAIR'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(s.profile.progression.activeHealth, 100);
    expect(
      s.profile.data.coins,
      500 - (80 * ProgressionManager.repairCoinsPerHp).ceil(),
    );
    await pumpFor(tester, const Duration(seconds: 5)); // let toasts finish
  });

  testWidgets('dockyard weapons tab shows every cannon slot on screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await setUpServices();
    await tester.pumpWidget(const ShipWreckApp(home: DockyardScreen()));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('WEAPONS'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    final workshop = tester.getRect(find.text('WORKSHOP'));
    for (final label in ['Front', 'Rear']) {
      final r = tester.getRect(find.text(label));
      expect(r.bottom, lessThan(workshop.top), reason: label);
      expect(r.top, greaterThan(screen.height * 0.5), reason: label);
    }
    await pumpFor(tester, const Duration(seconds: 1));
  });

  testWidgets('ship collection lists six ships and blocks locked purchases', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final s = await setUpServices();
    await tester.pumpWidget(const ShipWreckApp(home: ShipCollectionScreen()));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('✓ Active Ship'), findsWidgets);
    expect(find.text('Pirate Skiff'), findsWidgets);
    // The ship stage must have real size in both views (regression: the
    // view switcher once gave the painter zero size, so no ship showed).
    Size stageSize() => tester.getSize(find.byKey(const ValueKey(false)).first);
    expect(stageSize().height, greaterThan(150));
    await tester.tap(find.text('Side view'));
    await pumpFor(tester, const Duration(milliseconds: 500));
    expect(
      tester.getSize(find.byKey(const ValueKey(true)).first).height,
      greaterThan(150),
    );
    expect(find.text('Health'), findsWidgets);
    expect(find.text('Speed'), findsWidgets);
    // Right arrow pages to the next ship.
    await tester.tap(find.byIcon(Icons.chevron_right));
    await pumpFor(tester, const Duration(milliseconds: 600));
    expect(find.text('Swift Corsair'), findsWidgets);
    // The corsair needs captain level 3: buying is refused.
    final coins = s.profile.data.coins;
    await tester.tap(find.text('3,600').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(s.profile.data.coins, coins);
    expect(s.profile.data.ownedShips, {'skiff'});
    await pumpFor(tester, const Duration(seconds: 3));
  });
}
