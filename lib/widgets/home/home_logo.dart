import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../art/pirate_mascot_painter.dart';

/// In-game Ocean Outlaws mark: the pirate captain mascot (idly swaying
/// and blinking) above steel "OCEAN" and gold "OUTLAWS" lettering.
/// [height] sets the overall size. The app icon uses separate artwork.
class HomeLogo extends StatefulWidget {
  const HomeLogo({
    super.key,
    required this.height,
    this.animate = true,
    this.mascot = true,
  });

  /// False shows only the game's name (the main menu).
  final bool mascot;

  final double height;

  /// Off for still renders (launch splash images).
  final bool animate;

  @override
  State<HomeLogo> createState() => _HomeLogoState();
}

class _HomeLogoState extends State<HomeLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate && widget.mascot) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static const _steel = [
    Color(0xFFFFFFFF),
    Color(0xFFCFE3F2),
    Color(0xFF6E8BA6),
    Color(0xFFB8D0E4),
    Color(0xFFEAF4FB),
  ];

  @override
  Widget build(BuildContext context) {
    final h = widget.height;
    return SizedBox(
      height: h,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.mascot)
              SizedBox.square(
                dimension: h * 0.56,
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (_, _) {
                    final t = _c.value;
                    // A quick blink near the end of each cycle.
                    final b = t > 0.92
                        ? math.sin((t - 0.92) / 0.08 * math.pi)
                        : 0.0;
                    return CustomPaint(
                      painter: PirateMascotPainter(
                        sway: math.sin(t * math.pi * 2),
                        blink: b,
                        glow: 0.6,
                      ),
                    );
                  },
                ),
              ),
            Transform.translate(
              offset: Offset(0, -h * 0.02),
              child: MetalTitle(
                'OCEAN',
                size: h * 0.15,
                spacing: 0.1,
                colors: _steel,
              ),
            ),
            Transform.translate(
              offset: Offset(0, -h * 0.04),
              child: MetalTitle('OUTLAWS', size: h * 0.21, spacing: 0.06),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bold metallic gold lettering with a navy outline and a soft shadow.
class MetalTitle extends StatelessWidget {
  const MetalTitle(
    this.text, {
    super.key,
    required this.size,
    this.spacing = 0.04,
    this.colors,
  });

  /// Five-stop vertical gradient; gold when null.
  final List<Color>? colors;

  final String text;
  final double size;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontFamily: Fonts.display,
      fontSize: size,
      height: 1.0,
      letterSpacing: size * spacing,
    );
    return Stack(
      children: [
        // Drop shadow.
        Transform.translate(
          offset: Offset(0, size * 0.07),
          child: Text(
            text,
            style: style.copyWith(color: const Color(0xAA000000)),
          ),
        ),
        Text(
          text,
          style: style.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = math.max(2, size * 0.09)
              ..strokeJoin = StrokeJoin.round
              ..color = const Color(0xFF03101A),
          ),
        ),
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (r) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            // Polished metal: bright top, deep band, warm bottom.
            colors:
                colors ??
                const [
                  Color(0xFFFFF6D2),
                  Color(0xFFFFD66B),
                  Color(0xFFC77E12),
                  Color(0xFFFFC247),
                  Color(0xFFFFE49A),
                ],
            stops: [0, 0.38, 0.55, 0.78, 1],
          ).createShader(r),
          child: Text(text, style: style.copyWith(color: Colors.white)),
        ),
      ],
    );
  }
}
