import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/art/castle_art.dart';
import 'package:ship_wreck_king/art/dragon_art.dart';

/// Not a real test: draws the castle and dragon art to PNG files so they can
/// be looked at. Run with `flutter test tool/art_preview_test.dart`; the
/// pictures are written to build/art_preview/.
const out = 'build/art_preview';

Future<void> save(
  WidgetTester tester,
  String name,
  ui.Picture pic,
  int w,
  int h,
) async {
  await tester.runAsync(() async {
    final img = await pic.toImage(w, h);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory(out).createSync(recursive: true);
    File('$out/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  testWidgets('castle preview', (tester) async {
    for (final (name, hurt, alive) in const [
      ('castle_fresh', 0.0, true),
      ('castle_hurt', 0.8, true),
    ]) {
      final rec = ui.PictureRecorder();
      final c = ui.Canvas(rec);
      c.scale(2.2);
      c.drawRect(
        const Rect.fromLTWH(0, 0, 500, 500),
        ui.Paint()
          ..shader = ui.Gradient.linear(
            const Offset(0, 0),
            const Offset(0, 220),
            const [Color(0xFF8CC8E8), Color(0xFF3F9CC4)],
          ),
      );
      c.translate(210, 330);
      c.drawPicture(CastleArt.still);
      CastleArt.paintLive(
        c,
        t: 1.3,
        aim: const Offset(0.9, 0.3),
        muzzle: name == 'castle_hurt' ? 0.1 : 0,
        hurt: hurt,
        alive: alive,
      );
      await save(tester, name, rec.endRecording(), 1100, 900);
    }
  });

  testWidgets('dragon preview', (tester) async {
    for (final (name, t, glow, hurt) in const [
      ('dragon_a', 0.35, 0.0, 0.0),
      ('dragon_b', 1.4, 0.9, 0.6),
      ('dragon_c', 0.87, 0.0, 0.0),
    ]) {
      final rec = ui.PictureRecorder();
      final c = ui.Canvas(rec);
      c.scale(2.0);
      c.drawRect(
        const Rect.fromLTWH(0, 0, 600, 450),
        ui.Paint()
          ..shader = ui.Gradient.linear(
            const Offset(0, 0),
            const Offset(0, 300),
            const [Color(0xFF7FB6DA), Color(0xFF2F86B0)],
          ),
      );
      c.translate(300, 250);
      DragonArt.paint(c, t: t, glow: glow, hurt: hurt);
      await save(tester, name, rec.endRecording(), 1200, 900);
    }
  });
}
