import 'package:flutter/material.dart';

import '../../app/app_theme.dart';

/// Colours of the game's design system.
abstract final class GameColors {
  static const navy = Color(0xFF071827);
  static const midnight = Color(0xFF073B59);
  static const cyan = Color(0xFF16C8E5);
  static const teal = Color(0xFF00D6C5);
  static const gold = Color(0xFFFFC247);
  static const goldLight = Color(0xFFFFE6A0);
  static const red = Color(0xFFFF4D57);
  static const emerald = Color(0xFF19D98B);
  static const white = Color(0xFFF5F8FC);

  /// Secondary text on dark panels.
  static const muted = Color(0xFFA9C1D1);

  /// Panel surfaces.
  static const surface = Color(0xFF0C2638);
  static const surfaceHigh = Color(0xFF123349);

  static const goldGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFE6A0), Color(0xFFFFC247), Color(0xFFE59A1C)],
    stops: [0, 0.5, 1],
  );
}

/// Shared spacing and text styles.
abstract final class GameStyle {
  static const double gutter = 16;
  static const double radius = 18;

  static TextStyle label(double size, {Color color = GameColors.white}) =>
      TextStyle(
        fontFamily: Fonts.display,
        fontSize: size,
        color: color,
        height: 1.1,
        letterSpacing: 0.4,
      );

  static TextStyle body(
    double size, {
    Color color = GameColors.muted,
    FontWeight weight = FontWeight.w600,
  }) =>
      TextStyle(fontSize: size, color: color, fontWeight: weight, height: 1.2);

  /// Dark translucent panel with a thin accent border and a top highlight.
  static BoxDecoration panel({
    Color accent = GameColors.cyan,
    double accentAlpha = 0.45,
    double radius = GameStyle.radius,
  }) => BoxDecoration(
    borderRadius: BorderRadius.circular(radius),
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        GameColors.midnight.withValues(alpha: 0.88),
        GameColors.navy.withValues(alpha: 0.92),
      ],
    ),
    border: Border.all(
      color: accent.withValues(alpha: accentAlpha),
      width: 1.2,
    ),
    boxShadow: const [
      BoxShadow(color: Color(0x66000000), blurRadius: 14, offset: Offset(0, 6)),
    ],
  );
}

/// Scales down slightly while pressed, plays the click sound through
/// [onTap]'s caller, and lights a glow while held.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onTap,
    required this.builder,
    this.semanticLabel,
  });

  final VoidCallback? onTap;
  final Widget Function(BuildContext context, bool pressed) builder;
  final String? semanticLabel;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.955 : 1,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: widget.builder(context, _down),
        ),
      ),
    );
  }
}
