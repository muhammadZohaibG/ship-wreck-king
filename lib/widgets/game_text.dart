import 'package:flutter/material.dart';

import '../app/app_theme.dart';
import '../art/palette.dart';
import '../services/localization.dart';

/// On-screen text in the player's chosen language. Pass English; it is
/// translated (and rendered right-to-left with Urdu fonts) when Urdu is
/// selected. An optional outline keeps it readable over game art.
class GameText extends StatelessWidget {
  const GameText(
    this.text, {
    super.key,
    this.size = 16,
    this.color = Palette.parchment,
    this.display = false,
    this.weight = FontWeight.w600,
    this.align = TextAlign.start,
    this.outline = false,
    this.maxLines,
    this.shadow = true,
  });

  final String text;
  final double size;
  final Color color;

  /// Headline/dialogue style: Lilita in English, Nastaliq in Urdu.
  final bool display;
  final FontWeight weight;
  final TextAlign align;
  final bool outline;
  final int? maxLines;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    // Depend on Directionality so a language switch rebuilds const texts.
    Directionality.of(context);
    final ur = L.isUrdu;
    final shown = L.t(text);
    final family = ur
        ? (display ? Fonts.nastaliq : Fonts.urdu)
        : (display ? Fonts.display : null);
    final height = ur ? (display ? 1.9 : 1.45) : 1.2;
    final fontSize = !ur && display ? size * 0.95 : size;
    TextStyle style(Paint? fg) => TextStyle(
      fontFamily: family,
      fontSize: fontSize,
      fontWeight: display && !ur ? FontWeight.normal : weight,
      height: height,
      color: fg == null ? color : null,
      foreground: fg,
      shadows: shadow && fg == null
          ? const [
              Shadow(
                color: Color(0xAA000000),
                blurRadius: 3,
                offset: Offset(0, 1.5),
              ),
            ]
          : null,
    );
    Widget t(TextStyle s) => Text(
      shown,
      textDirection: ur ? TextDirection.rtl : TextDirection.ltr,
      textAlign: align,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
      style: s,
    );
    if (!outline) return t(style(null));
    return Stack(
      children: [
        t(
          style(
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = size * 0.16
              ..strokeJoin = StrokeJoin.round
              ..color = Palette.outline,
          ),
        ),
        t(style(null)),
      ],
    );
  }
}

/// Bold Latin/numeric text in the display font with an ink outline.
class DisplayText extends StatelessWidget {
  const DisplayText(
    this.text, {
    super.key,
    this.size = 18,
    this.color = Palette.goldLight,
    this.strokeColor = Palette.outline,
  });

  final String text;
  final double size;
  final Color color;
  final Color strokeColor;

  @override
  Widget build(BuildContext context) {
    TextStyle s({Paint? fg}) => TextStyle(
      fontFamily: Fonts.display,
      fontSize: size,
      color: fg == null ? color : null,
      foreground: fg,
      height: 1.1,
    );
    return Stack(
      children: [
        Text(
          text,
          style: s(
            fg: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = size * 0.18
              ..strokeJoin = StrokeJoin.round
              ..color = strokeColor,
          ),
        ),
        Text(text, style: s()),
      ],
    );
  }
}
