import 'package:flutter/material.dart';

import '../screens/loading_screen.dart';
import '../services/localization.dart';
import '../services/services.dart';
import 'app_theme.dart';

class ShipWreckApp extends StatefulWidget {
  const ShipWreckApp({super.key, this.home});

  /// Overridable for tests.
  final Widget? home;

  @override
  State<ShipWreckApp> createState() => _ShipWreckAppState();
}

class _ShipWreckAppState extends State<ShipWreckApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Saves progress and silences audio whenever the app leaves the screen.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final s = Services.instance;
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        if (s.profile.loaded) s.profile.save();
        s.audio.suspend();
        s.voice.stop();
      case AppLifecycleState.resumed:
        s.audio.resume();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ocean Outlaws',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      builder: (context, child) => MediaQuery(
        // Keep game layouts stable regardless of the system font size, and
        // keep everything inside the safe area.
        data: safeGameMedia(MediaQuery.of(context)),
        // Urdu text mirrors the whole layout right-to-left.
        child: ValueListenableBuilder<String>(
          valueListenable: L.language,
          builder: (_, lang, _) => Directionality(
            textDirection: lang == 'ur' ? TextDirection.rtl : TextDirection.ltr,
            child: child!,
          ),
        ),
      ),
      home: widget.home ?? const LoadingScreen(),
    );
  }
}

/// The game runs full-screen (immersive), where Android reports no system
/// bar padding; camera cut-outs and rounded corners still eat into the
/// screen. Safe padding is the larger of the reported insets and a minimum
/// margin, so HUDs and buttons are never cut off at the edges.
MediaQueryData safeGameMedia(MediaQueryData mq) {
  double side(double a, double b, double min) =>
      [a, b, min].reduce((x, y) => x > y ? x : y);
  final p = mq.padding, v = mq.viewPadding;
  final safe = EdgeInsets.fromLTRB(
    side(p.left, v.left, 10),
    side(p.top, v.top, 18),
    side(p.right, v.right, 10),
    side(p.bottom, v.bottom, 14),
  );
  return mq.copyWith(
    textScaler: mq.textScaler.clamp(maxScaleFactor: 1.15),
    padding: safe,
    viewPadding: safe,
  );
}
