import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../art/palette.dart';
import '../../art/side_ship_painter.dart';
import '../game_button.dart';
import '../game_text.dart';

/// Shows the pretend full-screen advert used until a real ad network is
/// connected. Returns true when it was watched to the end, false when it
/// was closed early.
Future<bool> showMockAd(BuildContext context, {int seconds = 5}) async {
  final r = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black,
    pageBuilder: (_, _, _) => MockAdView(seconds: seconds),
  );
  return r ?? false;
}

class MockAdView extends StatefulWidget {
  const MockAdView({super.key, this.seconds = 5});

  final int seconds;

  @override
  State<MockAdView> createState() => _MockAdViewState();
}

class _MockAdViewState extends State<MockAdView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(seconds: widget.seconds),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_c.isCompleted);
      },
      child: Material(
        color: const Color(0xFF07131F),
        child: SafeArea(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final done = _c.isCompleted;
              final left = (widget.seconds * (1 - _c.value)).ceil();
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFB300),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'TEST AD',
                            style: TextStyle(
                              color: Colors.black,
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: GameText(
                            'Sponsored',
                            size: 13,
                            color: Colors.white54,
                          ),
                        ),
                        IconButton(
                          tooltip: done ? 'Close' : 'Close (no reward)',
                          icon: const Icon(Icons.close, color: Colors.white70),
                          onPressed: () => Navigator.of(context).pop(done),
                        ),
                      ],
                    ),
                    Expanded(
                      child: CustomPaint(
                        painter: _AdScenePainter(_c.value * widget.seconds),
                        child: const SizedBox.expand(),
                      ),
                    ),
                    const GameText(
                      'This is a pretend advert.',
                      size: 20,
                      display: true,
                      color: Palette.gold,
                      align: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    const GameText(
                      'Real adverts will appear here once an ad network is connected. Nothing is downloaded and no data is shared.',
                      size: 13,
                      color: Colors.white70,
                      align: TextAlign.center,
                    ),
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: _c.value,
                        minHeight: 8,
                        color: Palette.gold,
                        backgroundColor: Colors.white12,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (done)
                      GameButton(
                        label: 'Reward earned! Close',
                        icon: Icons.check_circle,
                        tone: ButtonTone.green,
                        height: 54,
                        fontSize: 17,
                        onPressed: () => Navigator.of(context).pop(true),
                      )
                    else
                      GameText(
                        'Reward in $left s',
                        size: 16,
                        color: Colors.white,
                        align: TextAlign.center,
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A galleon sailing through rolling waves.
class _AdScenePainter extends CustomPainter {
  _AdScenePainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF16324F), Color(0xFFE0874A)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawCircle(
      Offset(w * 0.72, h * 0.42),
      math.min(w, h) * 0.12,
      Paint()..color = const Color(0xFFFFD180),
    );
    canvas.save();
    canvas.translate(w * 0.5, h * 0.62 + math.sin(t * 2.2) * 5);
    canvas.rotate(math.sin(t * 1.6) * 0.05);
    SideShipPainter.paint(
      canvas,
      width: math.min(w * 0.6, 260),
      time: t,
      hull: const Color(0xFF6B3A1E),
      hullDark: const Color(0xFF3A1E0E),
      sail: const Color(0xFFF2E3BC),
      trim: Palette.goldDeep,
      flag: const Color(0xFF222222),
    );
    canvas.restore();
    for (var layer = 0; layer < 2; layer++) {
      final path = Path()..moveTo(0, h);
      final base = h * (0.7 + layer * 0.1);
      for (var x = 0.0; x <= w; x += 8) {
        path.lineTo(x, base + math.sin(x * 0.03 + t * (2 + layer)) * 6);
      }
      path
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..color = layer == 0
              ? const Color(0xCC1B6A96)
              : const Color(0xFF0E4A6E),
      );
    }
  }

  @override
  bool shouldRepaint(_AdScenePainter old) => old.t != t;
}
