import 'package:flutter/material.dart';

import '../services/services.dart';
import 'game_text.dart';
import 'ui/game_style.dart';

enum ButtonTone { wood, gold, green, red, blue }

/// Large wooden/gold game button with press animation and click sound.
class GameButton extends StatefulWidget {
  const GameButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.sublabel,
    this.tone = ButtonTone.wood,
    this.height = 58,
    this.fontSize = 19,
    this.enabled = true,
    this.expand = true,
  });

  final String label;
  final String? sublabel;
  final IconData? icon;

  /// Small badge at the right edge (e.g. the reward of an ad button).
  final IconData? trailingIcon;
  final VoidCallback? onPressed;
  final ButtonTone tone;
  final double height;
  final double fontSize;

  /// Visual state only; [onPressed] logic must still validate itself.
  final bool enabled;
  final bool expand;

  @override
  State<GameButton> createState() => _GameButtonState();
}

class _GameButtonState extends State<GameButton> {
  bool _down = false;

  (Color, Color, Color) get _colors => switch (widget.tone) {
    // Secondary: dark navy glass.
    ButtonTone.wood => (
      GameColors.surfaceHigh,
      GameColors.surface,
      const Color(0xFF0A1F2F),
    ),
    ButtonTone.gold => (
      GameColors.goldLight,
      GameColors.gold,
      const Color(0xFFE59A1C),
    ),
    ButtonTone.green => (
      const Color(0xFF5BF0B5),
      GameColors.emerald,
      const Color(0xFF0E9E63),
    ),
    ButtonTone.red => (
      const Color(0xFFFF8A91),
      GameColors.red,
      const Color(0xFFB8303A),
    ),
    ButtonTone.blue => (
      const Color(0xFF6BE3F5),
      GameColors.cyan,
      const Color(0xFF0B84A8),
    ),
  };

  @override
  Widget build(BuildContext context) {
    final (light, mid, dark) = _colors;
    final enabled = widget.enabled && widget.onPressed != null;
    final glass = widget.tone == ButtonTone.wood;
    final textColor = switch (widget.tone) {
      ButtonTone.gold || ButtonTone.green => GameColors.navy,
      _ => GameColors.white,
    };
    final edge = glass
        ? GameColors.cyan.withValues(alpha: _down ? 0.9 : 0.45)
        : light.withValues(alpha: 0.9);
    final child = AnimatedScale(
      scale: _down ? 0.95 : 1,
      duration: const Duration(milliseconds: 90),
      child: Opacity(
        opacity: enabled ? 1 : 0.55,
        child: Container(
          height: widget.height,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [light, mid, dark],
              stops: const [0, 0.5, 1],
            ),
            border: Border.all(color: edge, width: 1.2),
            boxShadow: [
              if (!glass && enabled)
                BoxShadow(
                  color: mid.withValues(alpha: _down ? 0.55 : 0.28),
                  blurRadius: _down ? 18 : 12,
                ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                offset: Offset(0, _down ? 1 : 4),
                blurRadius: _down ? 3 : 8,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
            children: [
              if (widget.icon != null) ...[
                Container(
                  width: widget.height * 0.62,
                  height: widget.height * 0.62,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: glass
                        ? GameColors.cyan.withValues(alpha: 0.12)
                        : Colors.white.withValues(alpha: 0.18),
                    border: Border.all(
                      color: glass
                          ? GameColors.cyan.withValues(alpha: 0.5)
                          : Colors.white.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Icon(
                    widget.icon,
                    color: textColor,
                    size: widget.height * 0.36,
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Flexible(
                fit: widget.expand ? FlexFit.tight : FlexFit.loose,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GameText(
                      widget.label,
                      size: widget.fontSize,
                      color: textColor,
                      weight: FontWeight.w800,
                      maxLines: 1,
                      shadow: textColor == GameColors.white,
                    ),
                    if (widget.sublabel != null)
                      Text(
                        widget.sublabel!,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: widget.fontSize * 0.55,
                          color: textColor.withValues(alpha: 0.8),
                          height: 1.0,
                        ),
                      ),
                  ],
                ),
              ),
              if (widget.trailingIcon != null) ...[
                const SizedBox(width: 8),
                Icon(
                  widget.trailingIcon,
                  color: textColor.withValues(alpha: 0.9),
                  size: widget.height * 0.42,
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onPressed == null
            ? null
            : () {
                _tryClick();
                widget.onPressed!();
              },
        child: child,
      ),
    );
  }

  void _tryClick() {
    try {
      Services.instance.click();
    } catch (_) {}
  }
}

/// Round icon button used on HUDs and app bars.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.size = 48,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final double size;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          try {
            Services.instance.click();
          } catch (_) {}
          onPressed();
        },
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [GameColors.surfaceHigh, Color(0xFF0A1F2F)],
            ),
            border: Border.all(
              color: GameColors.cyan.withValues(alpha: 0.6),
              width: 1.2,
            ),
            boxShadow: const [
              BoxShadow(
                color: Colors.black54,
                blurRadius: 6,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Icon(icon, color: GameColors.white, size: size * 0.5),
        ),
      ),
    );
  }
}
