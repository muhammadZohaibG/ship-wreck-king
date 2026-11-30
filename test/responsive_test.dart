import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/app/app.dart';
import 'package:ship_wreck_king/screens/dockyard_screen.dart';
import 'package:ship_wreck_king/screens/gameplay_screen.dart';
import 'package:ship_wreck_king/screens/loading_screen.dart';
import 'package:ship_wreck_king/screens/main_menu_screen.dart';
import 'package:ship_wreck_king/screens/missions_screen.dart';
import 'package:ship_wreck_king/screens/name_entry_screen.dart';
import 'package:ship_wreck_king/screens/region_select_screen.dart';
import 'package:ship_wreck_king/screens/settings_screen.dart';
import 'package:ship_wreck_king/screens/ship_collection_screen.dart';
import 'package:ship_wreck_king/screens/shop_screen.dart';
import 'package:ship_wreck_king/screens/treasure_screen.dart';
import 'package:ship_wreck_king/screens/tutorial_screen.dart';
import 'package:ship_wreck_king/screens/weapons_workshop_screen.dart';

import 'test_helpers.dart';

/// Logical sizes: small phone, phone, tall phone, small tablet, tablet,
/// large tablet.
const sizes = <String, Size>{
  'small phone 320x568': Size(320, 568),
  'phone 360x640': Size(360, 640),
  'tall phone 412x915': Size(412, 915),
  'small tablet 600x960': Size(600, 960),
  'tablet 800x1280': Size(800, 1280),
  'large tablet 1024x1366': Size(1024, 1366),
};

final screens = <String, Widget Function()>{
  'home': () => const MainMenuScreen(),
  'fleet': () => const ShipCollectionScreen(),
  'dockyard': () => const DockyardScreen(),
  'workshop': () => const WeaponsWorkshopScreen(),
  'treasure': () => const TreasureScreen(),
  'missions': () => const MissionsScreen(),
  'shop': () => const ShopScreen(),
  'settings': () => const SettingsScreen(),
  'sea chart': () => const RegionSelectScreen(),
  'name entry': () => const NameEntryScreen(),
  'new player': () => const TutorialOfferScreen(),
  'battle': () => const GameplayScreen(regionId: 'beginners_bay'),
  'loading': () => LoadingScreen(
    tasks: [LoadTask(1, () async {})],
    next: () => const Scaffold(body: Text('NEXT')),
  ),
};

void main() {
  for (final s in screens.entries) {
    for (final z in sizes.entries) {
      testWidgets('${s.key} fits on ${z.key}', (tester) async {
        tester.view.physicalSize = z.value * 2.5;
        tester.view.devicePixelRatio = 2.5;
        addTearDown(tester.view.reset);
        final svc = await setUpServices();
        svc.profile.data
          ..captainName = 'Zohaib'
          ..coins = 125750;
        final errors = <String>[];
        final old = FlutterError.onError;
        FlutterError.onError = (d) {
          errors.add(d.exceptionAsString());
          FlutterError.dumpErrorToConsole(d, forceReport: true);
        };
        await tester.pumpWidget(ShipWreckApp(home: s.value()));
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        FlutterError.onError = old;
        expect(errors, isEmpty, reason: errors.join('\n'));
        if (s.key == 'home') {
          // The play icon sits in the middle of its circle.
          final icon = tester.getCenter(find.byIcon(Icons.play_arrow_rounded));
          final circle = tester.getCenter(
            find
                .ancestor(
                  of: find.byIcon(Icons.play_arrow_rounded),
                  matching: find.byType(Container),
                )
                .first,
          );
          expect((icon.dy - circle.dy).abs(), lessThan(1));
          expect((icon.dx - circle.dx).abs(), lessThan(3));
        }
        // Let animations and pending checks finish.
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2));
      });
    }
  }
}
