import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PictureRecorder;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/scheduler.dart';

import '../app/app_theme.dart';
import '../app/game_routes.dart';
import '../art/island_art.dart';
import '../art/palette.dart';
import '../art/side_ship_painter.dart';
import '../art/top_ship_painter.dart';
import '../data/dialogue_data.dart';
import '../data/enemies_data.dart';
import '../data/regions_data.dart';
import '../data/ships_data.dart';
import '../services/audio_manager.dart';
import '../services/services.dart';
import '../widgets/home/home_logo.dart';
import '../widgets/battle_atmosphere.dart';
import '../widgets/game_text.dart';
import 'main_menu_screen.dart';
import 'name_entry_screen.dart';

/// One unit of real start-up work shown on the loading bar.
class LoadTask {
  const LoadTask(this.weight, this.run);

  final double weight;
  final Future<void> Function() run;
}

/// Cinematic opening: two rival captains roar at each other across a
/// stormy sunset sea while the game actually initialises.
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key, this.tasks, this.next});

  /// Overridable for tests.
  final List<LoadTask>? tasks;
  final Widget Function()? next;

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _time = ValueNotifier(0);
  double _progress = 0; // real progress 0..1
  double _shown = 0; // animated bar value, never ahead of _progress
  bool _loaded = false;
  bool _introStarted = false;
  bool _introDone = false;
  bool _leaving = false;
  String? _failure;
  Timer? _introTimer;

  Services get _s => Services.instance;

  /// Loading-screen artwork, if one is bundled in assets/images.
  ImageProvider? _art;

  Future<void> _findArt() async {
    for (final name in [
      'loading_bg.jpg',
      'loading_bg.png',
      'loading_bg.webp',
    ]) {
      try {
        await rootBundle.load('assets/images/$name');
        if (!mounted) return;
        final img = AssetImage('assets/images/$name');
        await precacheImage(img, context);
        if (mounted) setState(() => _art = img);
        return;
      } catch (_) {}
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_art == null && !_artChecked) {
      _artChecked = true;
      _findArt();
    }
  }

  bool _artChecked = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
    _run();
  }

  void _tick(Duration d) {
    _time.value = d.inMicroseconds / 1e6;
    final target = _progress;
    if (_shown < target) {
      setState(
        () =>
            _shown = math.min(target, _shown + 0.02 + (target - _shown) * 0.12),
      );
    }
    if (_loaded && _shown >= 0.999 && (_introDone || _time.value > 14)) {
      _leave();
    }
  }

  List<LoadTask> _defaultTasks() => [
    LoadTask(3, () => _s.profile.load()),
    LoadTask(1, () => _s.audio.indexAssets()),
    LoadTask(1, () => _s.voice.init()),
    LoadTask(2, () => _s.audio.init(_s.profile.settings)),
    LoadTask(2, () async {
      _s.audio.playMusic(MusicTrack.war);
      _startIntro();
      await _s.audio.preload();
    }),
    LoadTask(2, _warmArt),
  ];

  /// Pre-records ship and island pictures so the first frames of play are
  /// smooth.
  Future<void> _warmArt() async {
    final rec = PictureRecorderCanvas();
    for (final s in kShips) {
      TopShipPainter.paint(rec.canvas, s.style);
    }
    for (final e in [
      ...kRegularEnemies,
      ...kBosses,
      kGuardFrigate,
      kDreadnought,
    ]) {
      TopShipPainter.paint(rec.canvas, e.style);
    }
    rec.finish();
    await Future<void>.delayed(Duration.zero);
    final region = regionById(_s.profile.data.currentRegionId);
    IslandArt.harbor(region, 95).dispose();
  }

  Future<void> _run() async {
    final tasks = widget.tasks ?? _defaultTasks();
    final total = tasks.fold(0.0, (a, t) => a + t.weight);
    var done = 0.0;
    for (final t in tasks) {
      try {
        await t.run().timeout(const Duration(seconds: 10));
      } catch (e) {
        // Keep going with fallbacks (e.g. no audio) instead of freezing.
        debugPrint('LoadingScreen: task failed: $e');
        _failure = 'Some sounds failed to load; the game still works.';
      }
      done += t.weight;
      if (!mounted) return;
      setState(() => _progress = done / total);
    }
    _startIntro();
    if (mounted) setState(() => _loaded = true);
  }

  /// No dialogue on the loading screen: once everything is loaded the
  /// scene holds for a moment (or until tapped), then the game opens.
  void _startIntro() {
    if (_introStarted) return;
    _introStarted = true;
    _introTimer = Timer(const Duration(seconds: 6), () {
      if (mounted) setState(() => _introDone = true);
    });
  }

  void _leave() {
    if (_leaving || !mounted) return;
    _leaving = true;
    _s.dialogue.clear();
    // First launch: ask the player's name before the menu.
    if (_s.profile.data.captainName.isEmpty) {
      context.replaceGame(NameEntryScreen(next: widget.next));
      return;
    }
    context.replaceGame(widget.next?.call() ?? const MainMenuScreen());
  }

  @override
  void dispose() {
    _introTimer?.cancel();
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  int get _messageIndex => (_shown * kLoadingMessages.length).floor().clamp(
    0,
    kLoadingMessages.length - 1,
  );

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final logoW = math.min(size.width * 0.8, 360.0);
    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (_loaded) _introDone = true;
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            // The artwork (with a slow cinematic push-in) when bundled,
            // otherwise the drawn storm duel.
            if (_art != null)
              ValueListenableBuilder<double>(
                valueListenable: _time,
                builder: (_, t, child) {
                  final p = (t / 26).clamp(0.0, 1.0);
                  final ease = Curves.easeInOut.transform(p);
                  return Transform.scale(
                    scale: 1.06 + 0.1 * ease,
                    alignment: Alignment(0.25 - 0.4 * ease, -0.1 + 0.15 * ease),
                    child: child,
                  );
                },
                child: Image(
                  image: _art!,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                ),
              )
            else
              RepaintBoundary(
                child: CustomPaint(painter: _NightBattlePainter(_time)),
              ),
            // Living battle: embers, smoke, rain, cannon flashes, lightning.
            RepaintBoundary(
              child: CustomPaint(painter: BattleAtmospherePainter(_time)),
            ),
            Positioned(
              top: pad.top + 8,
              left: 0,
              right: 0,
              child: Column(
                children: [
                  ValueListenableBuilder<double>(
                    valueListenable: _time,
                    builder: (_, t, _) => Transform.translate(
                      offset: Offset(0, math.sin(t * 1.4) * 3),
                      child: HomeLogo(height: logoW * 0.82),
                    ),
                  ),
                  const SizedBox(height: 2),
                  const _CreditLine(),
                ],
              ),
            ),
            Positioned(
              left: 24,
              right: 24,
              bottom: pad.bottom + 26,
              child: _LoadingBar(
                progress: _shown,
                message: _failure ?? kLoadingMessages[_messageIndex],
                ready: _loaded && _shown >= 0.999,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small helper to record throwaway drawing for cache warm-up.
class PictureRecorderCanvas {
  PictureRecorderCanvas() : _rec = PictureRecorder() {
    canvas = Canvas(_rec);
  }

  final PictureRecorder _rec;
  late final Canvas canvas;

  void finish() => _rec.endRecording().dispose();
}

class _CreditLine extends StatelessWidget {
  const _CreditLine();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Palette.gold.withValues(alpha: 0.5)),
      ),
      child: const Text(
        'Created by Muhammad Zohaib',
        style: TextStyle(
          fontFamily: Fonts.pirate,
          fontSize: 20,
          color: Palette.goldLight,
          letterSpacing: 0.8,
          shadows: [
            Shadow(color: Colors.black, blurRadius: 4, offset: Offset(0, 2)),
          ],
        ),
      ),
    );
  }
}

class _LoadingBar extends StatelessWidget {
  const _LoadingBar({
    required this.progress,
    required this.message,
    required this.ready,
  });

  final double progress;
  final String message;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          // Only the new line fades in; overlapping old and new text
          // reads as garbage.
          layoutBuilder: (current, _) => current ?? const SizedBox.shrink(),
          child: GameText(
            ready ? 'Tap to continue' : message,
            key: ValueKey(ready ? 'ready' : message),
            size: 17,
            outline: true,
            align: TextAlign.center,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 30,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: const Color(0xD9071827),
            border: Border.all(color: const Color(0xB316C8E5), width: 1.2),
            boxShadow: const [
              BoxShadow(
                color: Colors.black54,
                blurRadius: 8,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: Stack(
              children: [
                Container(color: const Color(0xFF061420)),
                FractionallySizedBox(
                  widthFactor: progress.clamp(0.0, 1.0),
                  heightFactor: 1,
                  alignment: Alignment.centerLeft,
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: Palette.goldGradient,
                    ),
                    child: CustomPaint(painter: _RopeStripes()),
                  ),
                ),
                Center(
                  child: DisplayText(
                    '${(progress * 100).round()}%',
                    size: 15,
                    color: const Color(0xFFF5F8FC),
                    strokeColor: const Color(0xFF071827),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _RopeStripes extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..strokeWidth = 5;
    for (var x = -size.height; x < size.width; x += 14) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Night sea battle seen from the deck of the player's ship: moonlit storm
/// clouds, an enemy galleon with black skull sails firing its broadside
/// across rough water, and in the foreground the rail, a cannon, a hanging
/// lantern, rigging and a torn flag. Muzzle flashes, smoke, embers, rain and
/// lightning are added on top by [BattleAtmospherePainter].
class _NightBattlePainter extends CustomPainter {
  _NightBattlePainter(this.time) : super(repaint: time);

  final ValueNotifier<double> time;
  final Paint _p = Paint();

  static const _bone = Color(0xFFD9CFB8);

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final w = size.width, h = size.height;
    final horizon = h * 0.55;
    final moon = Offset(w * 0.8, h * 0.13);

    // Sky.
    _p.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF050A14), Color(0xFF14233A), Color(0xFF2A3346)],
      stops: [0, 0.6, 1],
    ).createShader(Rect.fromLTWH(0, 0, w, horizon));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, horizon + 2), _p);
    // Moon and halo.
    _p.shader = RadialGradient(
      colors: [
        const Color(0xFFDDE6F2).withValues(alpha: 0.55),
        const Color(0xFF6B84A8).withValues(alpha: 0.15),
        Colors.transparent,
      ],
      stops: const [0, 0.35, 1],
    ).createShader(Rect.fromCircle(center: moon, radius: w * 0.45));
    canvas.drawCircle(moon, w * 0.45, _p);
    _p.shader = null;
    _p.color = const Color(0xFFF2F0E6);
    canvas.drawCircle(moon, w * 0.075, _p);
    _p.color = const Color(0x22707A88);
    canvas.drawCircle(moon.translate(-w * 0.02, -w * 0.015), w * 0.02, _p);
    canvas.drawCircle(moon.translate(w * 0.025, w * 0.02), w * 0.014, _p);

    // Storm clouds, rim-lit by the moon.
    for (var layer = 0; layer < 3; layer++) {
      for (var i = 0; i < 6; i++) {
        final cx =
            ((i * 0.21 + layer * 0.13 + t * 0.004 * (layer + 1)) % 1.4 - 0.2) *
            w;
        final cy = h * (0.06 + layer * 0.11 + (i % 3) * 0.03);
        final rect = Rect.fromCenter(
          center: Offset(cx, cy),
          width: w * (0.5 + (i % 3) * 0.12),
          height: h * (0.08 + (i % 2) * 0.03),
        );
        final lit = (1 - ((cx - moon.dx).abs() / w)).clamp(0.0, 1.0);
        _p
          ..color = Color.lerp(
            const Color(0xFF0A1220),
            const Color(0xFF3C4A60),
            0.25 + 0.45 * lit - layer * 0.08,
          )!.withValues(alpha: 0.85)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
        canvas.drawOval(rect, _p);
      }
    }
    _p.maskFilter = null;

    // Sea.
    final sea = Rect.fromLTWH(0, horizon, w, h - horizon);
    _p.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF1E2A3A), Color(0xFF0B141F), Color(0xFF05090F)],
    ).createShader(sea);
    canvas.drawRect(sea, _p);
    _p.shader = null;
    // Moonlight path on the water.
    for (var i = 0; i < 26; i++) {
      final y = horizon + 4 + i * h * 0.012;
      final shimmer = 0.5 + 0.5 * math.sin(t * 2 + i * 1.7);
      _p.color = const Color(0xFFCFD8E6)
          .withValues(alpha: (0.35 - i * 0.011).clamp(0.0, 1.0) * shimmer);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(moon.dx + math.sin(t + i) * 6, y),
          width: w * (0.04 + i * 0.006) * (0.6 + shimmer * 0.6),
          height: 1.6,
        ),
        _p,
      );
    }
    // Choppy wave crests.
    final crest = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var row = 0; row < 9; row++) {
      final y = horizon + (row + 1) * h * 0.035;
      crest
        ..strokeWidth = 1 + row * 0.25
        ..color = const Color(0xFF8FA6BF).withValues(alpha: 0.08 + row * 0.01);
      final path = Path()..moveTo(0, y);
      for (var x = 0.0; x <= w + 6; x += 6) {
        path.lineTo(
          x,
          y +
              math.sin(x / (30 + row * 8) + t * (1 + row * 0.15) + row) *
                  (1.5 + row * 0.6),
        );
      }
      canvas.drawPath(path, crest);
    }

    // The enemy galleon, facing left, rolling in the swell.
    final shipW = w * 0.72;
    final u = shipW / 100;
    final cy = h * 0.575;
    canvas.save();
    canvas.translate(w * 0.6, cy + math.sin(t * 0.9) * 4);
    canvas.rotate(math.sin(t * 0.7) * 0.02);
    canvas.scale(-1, 1);
    SideShipPainter.paint(
      canvas,
      width: shipW,
      time: t * 0.6,
      hull: const Color(0xFF2A2420),
      hullDark: const Color(0xFF0E0B09),
      sail: const Color(0xFF1C1B1D),
      trim: const Color(0xFF3A3530),
      flag: const Color(0xFF6E1414),
    );
    canvas.restore();
    // Lantern glints along its rail.
    for (var k = 0; k < 4; k++) {
      final x = w * 0.6 + (k - 1.5) * 18 * u;
      final f = 0.75 + 0.25 * math.sin(t * 9 + k * 2);
      _glowDot(canvas, Offset(x, cy - 9 * u), w * 0.03, f);
    }
    // Spray breaking over its bow.
    _p.color = const Color(0xFFBFCAD6)
        .withValues(alpha: 0.25 + 0.15 * math.sin(t * 2.2));
    _p.maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.6 - 48 * u, cy + 8 * u),
        width: w * 0.3,
        height: h * 0.04,
      ),
      _p,
    );
    _p.maskFilter = null;

    _foreground(canvas, w, h, t);
  }

  /// Rail, cannon, lantern, rigging and flag on the player's deck.
  void _foreground(Canvas c, double w, double h, double t) {
    // Rigging lines from the upper left.
    _p
      ..color = const Color(0xFF2B1D12)
      ..strokeWidth = 3.2
      ..style = PaintingStyle.stroke;
    c.drawLine(Offset(w * 0.0, h * 0.0), Offset(w * 0.55, h * 0.35), _p);
    _p.strokeWidth = 2.2;
    c.drawLine(Offset(w * 0.12, 0), Offset(w * 0.42, h * 0.42), _p);
    c.drawLine(Offset(w * 0.3, 0), Offset(w * 0.2, h * 0.38), _p);
    _p.style = PaintingStyle.fill;

    // Torn black flag with a skull, waving from the top left.
    final wave = math.sin(t * 2.4);
    final flag = Path()
      ..moveTo(w * 0.1, 0)
      ..quadraticBezierTo(w * 0.32, h * 0.02 + wave * 6, w * 0.52, h * 0.005)
      ..lineTo(w * 0.5 + wave * 4, h * 0.08)
      ..lineTo(w * 0.44, h * 0.065)
      ..lineTo(w * 0.42 + wave * 3, h * 0.12)
      ..lineTo(w * 0.36, h * 0.1)
      ..lineTo(w * 0.32 + wave * 4, h * 0.2)
      ..quadraticBezierTo(w * 0.2, h * 0.18 - wave * 5, w * 0.1, h * 0.21)
      ..close();
    _p.color = const Color(0xFF16120F);
    c.drawPath(flag, _p);
    _skull(c, Offset(w * 0.28, h * 0.09 + wave * 2), w * 0.06, 0.55);

    // Mast on the left edge with a hanging lantern.
    _p.shader = const LinearGradient(
      colors: [Color(0xFF1A110A), Color(0xFF4A2F1B), Color(0xFF1A110A)],
    ).createShader(Rect.fromLTWH(0, 0, w * 0.1, h));
    c.drawRect(Rect.fromLTWH(-w * 0.02, 0, w * 0.1, h), _p);
    _p.shader = null;
    final sway = math.sin(t * 1.3) * 0.08;
    c.save();
    c.translate(w * 0.13, h * 0.2);
    c.rotate(sway);
    _p
      ..color = const Color(0xFF1C140C)
      ..strokeWidth = 2;
    c.drawLine(Offset.zero, Offset(0, h * 0.03), _p);
    final lantern = Rect.fromCenter(
      center: Offset(0, h * 0.06),
      width: w * 0.07,
      height: h * 0.05,
    );
    final flick = 0.8 + 0.2 * math.sin(t * 17) * math.sin(t * 7.3);
    _glowDot(c, lantern.center, w * 0.16, flick);
    _p.color = const Color(0xFFFFC46B).withValues(alpha: 0.9 * flick);
    c.drawRRect(
      RRect.fromRectAndRadius(lantern.deflate(4), const Radius.circular(4)),
      _p,
    );
    _p
      ..color = const Color(0xFF1C140C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4;
    c.drawRRect(RRect.fromRectAndRadius(lantern, const Radius.circular(5)), _p);
    c.drawLine(lantern.topCenter, lantern.bottomCenter, _p);
    _p.style = PaintingStyle.fill;
    c.restore();

    // Deck rail and planks along the bottom.
    final railTop = h * 0.74;
    _p.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF3B2617), Color(0xFF1A0F07)],
    ).createShader(Rect.fromLTWH(0, railTop, w, h - railTop));
    final deck = Path()
      ..moveTo(0, railTop + h * 0.04)
      ..lineTo(w, railTop - h * 0.02)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    c.drawPath(deck, _p);
    _p.shader = null;
    // Firelight on the rail top.
    _p
      ..color = const Color(0xFFFF9A3C).withValues(alpha: 0.35)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    c.drawLine(
      Offset(0, railTop + h * 0.04),
      Offset(w, railTop - h * 0.02),
      _p,
    );
    _p.style = PaintingStyle.fill;
    // Balusters.
    _p.color = const Color(0xFF120A05);
    for (var i = 0; i < 9; i++) {
      final x = w * (0.04 + i * 0.12);
      final y = railTop + h * 0.04 - (x / w) * h * 0.06;
      c.drawRect(Rect.fromLTWH(x, y + 6, w * 0.025, h * 0.06), _p);
    }

    // Cannon pointing at the enemy, bottom right.
    c.save();
    c.translate(w * 0.72, h * 0.8);
    c.rotate(-0.42);
    final barrel = RRect.fromRectAndRadius(
      Rect.fromLTWH(-w * 0.18, -w * 0.06, w * 0.36, w * 0.12),
      Radius.circular(w * 0.04),
    );
    _p.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF6A6460), Color(0xFF26221F), Color(0xFF0C0A09)],
      stops: [0, 0.4, 1],
    ).createShader(barrel.outerRect);
    c.drawRRect(barrel, _p);
    _p.shader = null;
    // Muzzle ring and firelight on the barrel.
    _p.color = const Color(0xFF1A1715);
    c.drawCircle(Offset(w * 0.18, 0), w * 0.068, _p);
    _p.color = const Color(0xFF050404);
    c.drawCircle(Offset(w * 0.19, 0), w * 0.04, _p);
    _p.color = const Color(0xFFFF8A3A).withValues(alpha: 0.35);
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-w * 0.12, -w * 0.05, w * 0.28, w * 0.02),
        const Radius.circular(4),
      ),
      _p,
    );
    c.restore();
    // Gun carriage.
    _p.color = const Color(0xFF2A1A0E);
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.58, h * 0.81, w * 0.3, h * 0.07),
        const Radius.circular(6),
      ),
      _p,
    );
    _p.color = const Color(0xFF140C06);
    c.drawCircle(Offset(w * 0.63, h * 0.885), w * 0.05, _p);
    c.drawCircle(Offset(w * 0.83, h * 0.885), w * 0.05, _p);
    // Stack of cannonballs.
    for (final (dx, dy) in [(0.0, 0.0), (0.07, 0.0), (0.035, -0.045)]) {
      final o = Offset(w * (0.12 + dx), h * 0.88 + w * dy);
      _p.shader = RadialGradient(
        center: const Alignment(-0.4, -0.4),
        colors: const [Color(0xFF5A5652), Color(0xFF0A0908)],
      ).createShader(Rect.fromCircle(center: o, radius: w * 0.04));
      c.drawCircle(o, w * 0.04, _p);
    }
    _p.shader = null;
  }

  void _skull(Canvas c, Offset at, double s, double alpha) {
    final col = _bone.withValues(alpha: alpha);
    _p.color = col;
    // Crossbones.
    _p
      ..strokeWidth = s * 0.18
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    c.drawLine(at + Offset(-s, -s * 0.2), at + Offset(s, s * 1.2), _p);
    c.drawLine(at + Offset(s, -s * 0.2), at + Offset(-s, s * 1.2), _p);
    _p.style = PaintingStyle.fill;
    // Skull.
    c.drawOval(
      Rect.fromCenter(center: at, width: s * 1.15, height: s * 1.05),
      _p,
    );
    c.drawRect(
      Rect.fromCenter(
        center: at + Offset(0, s * 0.5),
        width: s * 0.6,
        height: s * 0.35,
      ),
      _p,
    );
    _p.color = const Color(0xFF0A0807).withValues(alpha: alpha);
    c.drawCircle(at + Offset(-s * 0.22, s * 0.02), s * 0.17, _p);
    c.drawCircle(at + Offset(s * 0.22, s * 0.02), s * 0.17, _p);
  }

  void _glowDot(Canvas c, Offset at, double r, double a) {
    _p.shader = RadialGradient(
      colors: [
        const Color(0xFFFFB04A).withValues(alpha: 0.6 * a),
        Colors.transparent,
      ],
    ).createShader(Rect.fromCircle(center: at, radius: r));
    c.drawCircle(at, r, _p);
    _p.shader = null;
    _p.color = const Color(0xFFFFD28A).withValues(alpha: a);
    c.drawCircle(at, r * 0.12, _p);
  }

  @override
  bool shouldRepaint(covariant _NightBattlePainter old) => false;
}
