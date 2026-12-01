// Opens the Dockyard weapons tab with the biggest ship and taps every slot.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ship_wreck_king/data/ships_data.dart';
import 'package:ship_wreck_king/screens/dockyard_screen.dart';
import 'package:ship_wreck_king/widgets/mount_loadout.dart';
import 'package:ship_wreck_king/app/app.dart';

import '../test/test_helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('every cannon slot can be tapped', (t) async {
    final s = await setUpServices();
    s.profile.data.ownedShips.add('wreck_king');
    s.profile.data.selectedShipId = 'wreck_king';
    await t.pumpWidget(const ShipWreckApp(home: DockyardScreen()));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('WEAPONS'));
    await t.pump(const Duration(milliseconds: 400));
    debugPrint('SCENE: mounts');
    for (var i = 0; i < 400; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
    final ship = shipById('wreck_king');
    final slots = find.textContaining('Empty').evaluate().length;
    var ok = 0;
    for (var i = 0; i < ship.totalCannons; i++) {
      final rows = find.byType(GestureDetector).evaluate().where((e) {
        final b = e.renderObject as RenderBox;
        return b.hasSize && b.size.height < 40 && b.size.height > 10;
      }).toList();
      if (i >= rows.length) break;
      await t.tap(find.byWidget(rows[i].widget).first, warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 400));
      final r = rows[i].renderObject as RenderBox;
      debugPrint('ROW $i at ${r.localToGlobal(Offset.zero)} ${r.size}');
      if (find.textContaining('This cannon only fires').evaluate().isNotEmpty) {
        ok++;
        await t.tapAt(const Offset(5, 5));
        await t.pump(const Duration(milliseconds: 400));
      }
    }
    debugPrint(
      'CHECK: slots=${ship.totalCannons} pickerOpened=$ok empty=$slots',
    );
    debugPrint('CHECK: DONE');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
