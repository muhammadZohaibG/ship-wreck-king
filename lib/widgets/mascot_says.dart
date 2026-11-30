import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../art/pirate_mascot_painter.dart';
import 'game_text.dart';

/// The pirate mascot, idly animated, speaking [text] in a speech bubble.
/// [gesture] makes him wave hello or point at what he's asking for.
class MascotSays extends StatefulWidget {
  const MascotSays({
    super.key,
    required this.text,
    this.gesture = MascotGesture.none,
    this.size = 150,
    this.vertical = true,
  });

  final String text;
  final MascotGesture gesture;
  final double size;

  /// Bubble above the mascot (true) or beside him (false).
  final bool vertical;

  @override
  State<MascotSays> createState() => _MascotSaysState();
}

class _MascotSaysState extends State<MascotSays>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mascot = SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) {
          final t = _c.value;
          final blink = t > 0.92 ? math.sin((t - 0.92) / 0.08 * math.pi) : 0.0;
          return CustomPaint(
            painter: PirateMascotPainter(
              sway: math.sin(t * math.pi * 2),
              blink: blink,
              glow: 0.5,
              gesture: widget.gesture,
              wave: math.sin(
                t *
                    math.pi *
                    2 *
                    (widget.gesture == MascotGesture.wave ? 3 : 2),
              ),
            ),
          );
        },
      ),
    );
    final bubble = SpeechBubble(
      text: widget.text,
      tail: widget.vertical ? BubbleTail.bottom : BubbleTail.left,
    );
    return widget.vertical
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [bubble, const SizedBox(height: 4), mascot],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              mascot,
              const SizedBox(width: 4),
              Expanded(child: bubble),
            ],
          );
  }
}

enum BubbleTail { bottom, left }

/// Parchment speech bubble with a little tail toward the speaker.
class SpeechBubble extends StatelessWidget {
  const SpeechBubble({
    super.key,
    required this.text,
    this.tail = BubbleTail.bottom,
  });

  final String text;
  final BubbleTail tail;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _BubblePainter(tail),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          tail == BubbleTail.left ? 26 : 16,
          14,
          16,
          tail == BubbleTail.bottom ? 26 : 14,
        ),
        child: GameText(
          text,
          size: 16,
          color: const Color(0xFF1B1410),
          shadow: false,
          weight: FontWeight.w700,
          align: tail == BubbleTail.bottom ? TextAlign.center : TextAlign.start,
        ),
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  _BubblePainter(this.tail);

  final BubbleTail tail;

  @override
  void paint(Canvas canvas, Size size) {
    final body = tail == BubbleTail.bottom
        ? Rect.fromLTWH(0, 0, size.width, size.height - 12)
        : Rect.fromLTWH(10, 0, size.width - 10, size.height);
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(body, const Radius.circular(18)));
    if (tail == BubbleTail.bottom) {
      final x = size.width / 2;
      path
        ..moveTo(x - 12, body.bottom - 1)
        ..lineTo(x, size.height)
        ..lineTo(x + 12, body.bottom - 1)
        ..close();
    } else {
      final y = size.height - 26;
      path
        ..moveTo(11, y - 10)
        ..lineTo(0, y + 6)
        ..lineTo(11, y + 8)
        ..close();
    }
    canvas.drawShadow(path, const Color(0xFF000000), 6, false);
    canvas.drawPath(path, Paint()..color = const Color(0xFFF5EFE2));
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFFC9A46C)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.tail != tail;
}
