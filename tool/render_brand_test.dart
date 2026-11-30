// Renders the launcher icons and native splash images from the Ocean
// Outlaws logo artwork (assets/images/logo.png).
//
// Run from the project root:  flutter test tool/render_brand_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/widgets/home/home_logo.dart';

const res = 'android/app/src/main/res';

Future<void> savePicture(
  String path,
  int w,
  int h,
  void Function(Canvas) draw,
) async {
  final rec = ui.PictureRecorder();
  draw(Canvas(rec));
  final img = await rec.endRecording().toImage(w, h);
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(png!.buffer.asUint8List());
}

void main() {
  testWidgets('render brand assets', (tester) async {
    await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(
        File('assets/images/logo.png').readAsBytesSync(),
      );
      final logo = (await codec.getNextFrame()).image;
      final src = Rect.fromLTWH(
        0,
        0,
        logo.width.toDouble(),
        logo.height.toDouble(),
      );
      // The artwork has rounded black corners; trim them off.
      final inner = src.deflate(src.width * 0.035);
      final paint = Paint()..filterQuality = FilterQuality.high;

      /// Draws the logo into [dst] with rounded corners.
      void logoAt(Canvas c, Rect dst, {double radius = 0.12}) {
        c.save();
        c.clipRRect(
          RRect.fromRectAndRadius(dst, Radius.circular(dst.width * radius)),
        );
        c.drawImageRect(logo, inner, dst, paint);
        c.restore();
      }

      // Legacy launcher icons: the full artwork as a rounded square.
      const legacy = {
        'mdpi': 48,
        'hdpi': 72,
        'xhdpi': 96,
        'xxhdpi': 144,
        'xxxhdpi': 192,
      };
      for (final e in legacy.entries) {
        final s = e.value.toDouble();
        await savePicture(
          '$res/mipmap-${e.key}/ic_launcher.png',
          e.value,
          e.value,
          (c) => logoAt(c, Rect.fromLTWH(0, 0, s, s), radius: 0.2),
        );
      }

      // Adaptive icon foreground: 108dp canvas of which the launcher shows
      // the central ~72dp; the artwork fills slightly more than that so the
      // title and skull stay visible under any mask shape.
      const adaptive = {
        'mdpi': 108,
        'hdpi': 162,
        'xhdpi': 216,
        'xxhdpi': 324,
        'xxxhdpi': 432,
      };
      for (final e in adaptive.entries) {
        final s = e.value.toDouble();
        await savePicture(
          '$res/mipmap-${e.key}/ic_launcher_foreground.png',
          e.value,
          e.value,
          (c) {
            // The whole artwork, scaled so the skull and title sit inside
            // the central circle the launcher shows; the logo's own sea
            // colour fills the edge.
            c.drawRect(
              Rect.fromLTWH(0, 0, s, s),
              Paint()..color = const Color(0xFF0D3A66),
            );
            c.drawImageRect(
              logo,
              inner,
              Rect.fromCenter(
                center: Offset(s / 2, s * 0.47),
                width: s * 0.7,
                height: s * 0.7,
              ),
              paint,
            );
          },
        );
      }
    });

    // Launch splashes use the in-game logo (not the icon artwork).
    await tester.runAsync(() async {
      final loader = FontLoader('Lilita')
        ..addFont(
          Future.value(
            ByteData.sublistView(
              File('assets/fonts/LilitaOne-Regular.ttf').readAsBytesSync(),
            ),
          ),
        );
      await loader.load();
    });
    Future<void> renderLogo(String path, double box, double logo) async {
      final key = GlobalKey();
      tester.view.physicalSize = Size(box, box);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: RepaintBoundary(
              key: key,
              child: SizedBox.square(
                dimension: box,
                child: Center(child: HomeLogo(height: logo, animate: false)),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(() async {
        final b =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await b.toImage();
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File(path)
          ..createSync(recursive: true)
          ..writeAsBytesSync(png!.buffer.asUint8List());
      });
    }

    // Android 12+: 288dp canvas, content inside the central 192dp circle.
    await renderLogo('$res/drawable-xxhdpi/splash_icon.png', 864, 420);
    // Older Android: centred bitmap.
    await renderLogo('$res/drawable-xxhdpi/splash_logo.png', 760, 700);
    await renderLogo('docs/branding_logo.png', 760, 700);
    tester.view.reset();
  });
}
