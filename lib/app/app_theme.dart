import 'package:flutter/material.dart';

class Fonts {
  /// Compact Urdu (Naskh style) for UI labels and body text.
  static const String urdu = 'Naskh';

  /// Calligraphic Nastaliq for titles and spoken dialogue.
  static const String nastaliq = 'Nastaliq';

  /// Chunky Latin display face for numbers and the logo.
  static const String display = 'Lilita';

  /// Pirate blackletter for flourishes.
  static const String pirate = 'Pirata';
}

class AppTheme {
  static ThemeData build() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF073B59),
        brightness: Brightness.dark,
        primary: const Color(0xFFFFC247),
        secondary: const Color(0xFF16C8E5),
        surface: const Color(0xFF0C2638),
      ),
      scaffoldBackgroundColor: const Color(0xFF071827),
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: const Color(0xFFF5F8FC),
        displayColor: const Color(0xFFF5F8FC),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: Color(0xFF16C8E5),
        thumbColor: Color(0xFFFFE6A0),
        inactiveTrackColor: Color(0xFF173448),
        overlayColor: Color(0x3316C8E5),
        trackHeight: 5,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? const Color(0xFFF5F8FC)
              : const Color(0xFFA9C1D1),
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? const Color(0xFF00D6C5)
              : const Color(0xFF173448),
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? Colors.transparent
              : const Color(0x6616C8E5),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xFF0C2638),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0x8016C8E5)),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Color(0xFF0C2638),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}
