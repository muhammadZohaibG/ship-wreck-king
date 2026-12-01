import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/app/app.dart';
import 'package:ship_wreck_king/screens/main_menu_screen.dart';
import 'package:ship_wreck_king/screens/gameplay_screen.dart';
import 'package:ship_wreck_king/screens/shop_screen.dart';
import 'package:ship_wreck_king/services/localization.dart';

import 'test_helpers.dart';

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  tearDown(() => L.language.value = 'en');

  // Logical sizes: compact phone, typical, tall 20:9, small tablet.
  for (final (name, size) in [
    ('compact 320x568', const Size(320, 568)),
    ('typical 360x780', const Size(360, 780)),
    ('tall 412x915', const Size(412, 915)),
    ('wide 600x960', const Size(600, 960)),
  ]) {
    testWidgets('home screen lays out without overflow: $name', (tester) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final s = await setUpServices();
      s.profile.data
        ..coins = 2957
        ..totalKills = 4;
      await tester.pumpWidget(const ShipWreckApp(home: MainMenuScreen()));
      await settle(tester);
      expect(tester.takeException(), isNull);
      for (final label in [
        'Start Game',
        'Ship Collection',
        'Dockyard',
        'Treasure',
        'Missions',
        'Shop',
        'Settings',
        'Exit',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('2,957'), findsOneWidget);
      expect(find.text('CAPTAIN LEVEL'), findsOneWidget);
      // Start Game is on screen without scrolling.
      final start = tester.getRect(find.text('Start Game'));
      expect(start.bottom, lessThan(size.height));
    });
  }

  testWidgets('home screen in Urdu text has no overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 740) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final s = await setUpServices();
    s.profile.settings.textLanguage = 'ur';
    L.language.value = 'ur';
    await tester.pumpWidget(const ShipWreckApp(home: MainMenuScreen()));
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Start Game sails straight into the sea, with no sea chart', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await setUpServices();
    await tester.pumpWidget(const ShipWreckApp(home: MainMenuScreen()));
    await settle(tester);
    await tester.tap(find.text('Start Game'));
    await settle(tester);
    expect(find.byType(GameplayScreen), findsOneWidget);
    expect(find.text('Sea Chart'), findsNothing);
    expect(find.text('Set Sail!'), findsNothing);
  });

  testWidgets('the coin plus opens the shop', (tester) async {
    tester.view.physicalSize = const Size(412, 915) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await setUpServices();
    await tester.pumpWidget(const ShipWreckApp(home: MainMenuScreen()));
    await settle(tester);
    await tester.tap(find.byIcon(Icons.add));
    await settle(tester);
    expect(find.byType(ShopScreen), findsOneWidget);
  });
}
