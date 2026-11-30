import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../art/pirate_mascot_painter.dart';
import '../../services/captain_name.dart';
import '../../services/services.dart';
import '../game_text.dart';
import '../mascot_says.dart';
import '../ui/game_style.dart';

/// Save flag: the player chose the guided tour ("I'm new").
const String kTourOnFlag = 'tutorial_on';

/// One thing the pirate points at and explains. With no [target] he just
/// talks, standing in the middle of the screen.
class CoachStep {
  const CoachStep(this.text, {this.target});

  final String text;
  final GlobalKey? target;
}

/// First-visit guided tours. Each screen calls [CoachTour.maybeRun] with
/// its own id and steps; for a new player the pirate walks them through
/// that screen once.
abstract final class CoachTour {
  static bool _running = false;

  static bool get enabled =>
      Services.instance.profile.data.flags[kTourOnFlag] == true;

  static bool seen(String id) =>
      Services.instance.profile.data.flags['tour_$id'] == true;

  /// Starts the tour for screen [id] after [delay] if the player wants
  /// tours and hasn't seen this one. [onStart]/[onEnd] let a screen pause
  /// itself (the battle) while the pirate talks.
  static Future<void> maybeRun(
    BuildContext context,
    String id,
    List<CoachStep> steps, {
    Duration delay = const Duration(milliseconds: 700),
    VoidCallback? onStart,
    VoidCallback? onEnd,
  }) async {
    if (!enabled || seen(id) || _running) return;
    _running = true;
    try {
      await Future<void>.delayed(delay);
      if (!context.mounted) return;
      onStart?.call();
      final profile = Services.instance.profile;
      await Navigator.of(context).push<bool>(
        PageRouteBuilder<bool>(
          opaque: false,
          barrierDismissible: false,
          transitionDuration: const Duration(milliseconds: 250),
          pageBuilder: (_, _, _) => _CoachOverlay(steps: steps),
          transitionsBuilder: (_, a, _, child) =>
              FadeTransition(opacity: a, child: child),
        ),
      );
      // Skipping only closes this screen's tour; the others still run.
      profile.data.flags['tour_$id'] = true;
      await profile.commit();
      onEnd?.call();
    } finally {
      _running = false;
    }
  }

  /// Turns the tours back on from the start (Settings › Replay tutorial).
  static Future<void> replay() async {
    final profile = Services.instance.profile;
    profile.data.flags
      ..removeWhere((k, _) => k.startsWith('tour_'))
      ..[kTourOnFlag] = true;
    await profile.commit();
  }
}

class _CoachOverlay extends StatefulWidget {
  const _CoachOverlay({required this.steps});

  final List<CoachStep> steps;

  @override
  State<_CoachOverlay> createState() => _CoachOverlayState();
}

class _CoachOverlayState extends State<_CoachOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();
  late final List<CoachStep> _steps = [
    // Skip steps whose target isn't on screen.
    for (final s in widget.steps)
      if (s.target == null || s.target!.currentContext != null) s,
  ];
  int _i = 0;

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Rect? _targetRect(CoachStep s) {
    final ctx = s.target?.currentContext;
    final box = ctx?.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return null;
    final o = box.localToGlobal(Offset.zero);
    return o & box.size;
  }

  void _next() {
    if (_i >= _steps.length - 1) {
      Navigator.of(context).pop(false);
    } else {
      setState(() => _i++);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_steps.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => Navigator.of(context).maybePop(false),
      );
      return const SizedBox.shrink();
    }
    final step = _steps[_i];
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final target = _targetRect(step);
    final name = Services.instance.profile.data.captainName;
    const mascot = 128.0;

    // Mascot and bubble go on the far side of the target: above it when the
    // target is low on the screen, below it otherwise; and on the opposite
    // half horizontally so the arm reaches across toward it.
    final low = target == null || target.center.dy > size.height * 0.5;
    final onLeft = target == null || target.center.dx >= size.width * 0.5;
    final double blockH = mascot + 150;
    double top;
    if (target == null) {
      top = size.height * 0.5 - blockH / 2;
    } else if (low) {
      top = target.top - blockH - 16;
    } else {
      top = target.bottom + 16;
    }
    top = top.clamp(pad.top + 8, size.height - pad.bottom - blockH - 8);
    final mascotLeft = onLeft ? 12.0 : size.width - mascot - 12;
    final mascotTop = low ? top + blockH - mascot : top;
    // Arm angle in the mascot's own (possibly mirrored) coordinates.
    double? angle;
    if (target != null) {
      final sc = mascot / 100;
      final shoulderX = onLeft
          ? mascotLeft + PirateMascotPainter.shoulder.dx * sc
          : mascotLeft + (100 - PirateMascotPainter.shoulder.dx) * sc;
      final shoulder = Offset(
        shoulderX,
        mascotTop + PirateMascotPainter.shoulder.dy * sc,
      );
      final d = target.center - shoulder;
      angle = math.atan2(d.dy, onLeft ? d.dx : -d.dx);
    }

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          // Dim everything except the spotlight; taps anywhere advance.
          Positioned.fill(
            child: GestureDetector(
              onTap: _next,
              child: AnimatedBuilder(
                animation: _pulse,
                builder: (_, _) => CustomPaint(
                  painter: _SpotlightPainter(target, _pulse.value),
                ),
              ),
            ),
          ),
          // The pirate, pointing.
          AnimatedPositioned(
            duration: const Duration(milliseconds: 380),
            curve: Curves.easeOutCubic,
            left: mascotLeft,
            top: mascotTop,
            width: mascot,
            height: mascot,
            child: IgnorePointer(
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.diagonal3Values(onLeft ? 1 : -1, 1, 1),
                child: AnimatedBuilder(
                  animation: _pulse,
                  builder: (_, _) => CustomPaint(
                    painter: PirateMascotPainter(
                      glow: 0.4,
                      gesture: target == null
                          ? MascotGesture.wave
                          : MascotGesture.point,
                      pointAngle: angle,
                      wave: math.sin(_pulse.value * math.pi * 2),
                      sway: math.sin(_pulse.value * math.pi * 2) * 0.5,
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Speech bubble and controls.
          AnimatedPositioned(
            duration: const Duration(milliseconds: 380),
            curve: Curves.easeOutCubic,
            left: 16,
            right: 16,
            top: low ? top : top + mascot + 4,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SpeechBubble(
                  text: CaptainName.apply(step.text, name),
                  tail: BubbleTail.bottom,
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const GameText(
                        'Skip tour',
                        size: 14,
                        color: GameColors.muted,
                      ),
                    ),
                    const Spacer(),
                    GameText(
                      '${_i + 1}/${_steps.length}',
                      size: 13,
                      color: GameColors.muted,
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: GameColors.gold,
                        foregroundColor: GameColors.navy,
                      ),
                      onPressed: _next,
                      icon: Icon(
                        _i == _steps.length - 1
                            ? Icons.check
                            : Icons.arrow_forward,
                        size: 18,
                      ),
                      label: GameText(
                        _i == _steps.length - 1 ? 'Got it!' : 'Next',
                        size: 15,
                        color: GameColors.navy,
                        shadow: false,
                        weight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Dark veil with a rounded cut-out and a pulsing gold ring.
class _SpotlightPainter extends CustomPainter {
  _SpotlightPainter(this.target, this.t);

  final Rect? target;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final veil = Path()..addRect(Offset.zero & size);
    final t0 = target;
    if (t0 == null) {
      canvas.drawPath(veil, Paint()..color = const Color(0xB3020910));
      return;
    }
    final hole = RRect.fromRectAndRadius(
      t0.inflate(8),
      const Radius.circular(18),
    );
    canvas.drawPath(
      Path.combine(PathOperation.difference, veil, Path()..addRRect(hole)),
      Paint()..color = const Color(0xB3020910),
    );
    final grow = 4 + t * 10;
    canvas.drawRRect(
      hole.inflate(grow),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFFFFC247).withValues(alpha: 1 - t),
    );
    canvas.drawRRect(
      hole,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = const Color(0xFFFFC247),
    );
  }

  @override
  bool shouldRepaint(_SpotlightPainter old) =>
      old.t != t || old.target != target;
}

/// Runs the tour [id] the first time this widget appears.
class CoachOnFirstVisit extends StatefulWidget {
  const CoachOnFirstVisit({
    super.key,
    required this.id,
    required this.steps,
    required this.child,
  });

  final String id;
  final List<CoachStep> steps;
  final Widget child;

  @override
  State<CoachOnFirstVisit> createState() => _CoachOnFirstVisitState();
}

class _CoachOnFirstVisitState extends State<CoachOnFirstVisit> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => CoachTour.maybeRun(context, widget.id, widget.steps),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
