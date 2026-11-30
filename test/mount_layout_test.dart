import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/data/ships_data.dart';
import 'package:ship_wreck_king/widgets/mount_loadout.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('every cannon slot of the biggest ship is tappable', (t) async {
    await setUpServices();
    final ship = shipById('wreck_king');
    for (final size in const [Size(360, 180), Size(300, 300), Size(420, 260)]) {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: size.width,
                height: size.height,
                child: MountLoadout(ship: ship),
              ),
            ),
          ),
        ),
      );
      final rows =
          find.text('Empty').evaluate().length +
          find.textContaining('Cannon').evaluate().length;
      expect(rows, greaterThan(0));
      // No two slot rows overlap, and each can be hit by a tap.
      final rects = <Rect>[];
      for (final e in find.byType(GestureDetector).evaluate()) {
        final box = e.renderObject as RenderBox;
        if (!box.hasSize || box.size.height > 40) continue;
        rects.add(box.localToGlobal(Offset.zero) & box.size);
      }
      expect(rects.length, ship.totalCannons);
      for (var i = 0; i < rects.length; i++) {
        for (var j = i + 1; j < rects.length; j++) {
          expect(
            rects[i].overlaps(rects[j]),
            isFalse,
            reason: '$size: ${rects[i]} vs ${rects[j]}',
          );
        }
      }
    }
  });
}
