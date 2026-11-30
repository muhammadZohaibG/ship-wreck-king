import 'package:flutter/painting.dart';

/// Brand colours of Ship Wreck King. UI colours match the design system in
/// `widgets/ui/game_style.dart`; wood and ink are for illustrations.
class Palette {
  static const deepOcean = Color(0xFF073B59);
  static const ocean = Color(0xFF1C8FB8);
  static const turquoise = Color(0xFF00D6C5);
  static const foam = Color(0xFFE8FBFF);
  static const wood = Color(0xFF8B5A2B);
  static const woodDark = Color(0xFF4A2C12);
  static const woodLight = Color(0xFFC08A52);
  static const plank = Color(0xFFA06A36);
  static const gold = Color(0xFFFFC247);
  static const goldDeep = Color(0xFFE59A1C);
  static const goldLight = Color(0xFFFFE6A0);

  /// Primary text.
  static const parchment = Color(0xFFF5F8FC);
  static const ink = Color(0xFF2A1A0C);
  static const danger = Color(0xFFFF4D57);
  static const health = Color(0xFF19D98B);
  static const rope = Color(0xFFD9B77C);
  static const night = Color(0xFF071827);

  /// Dark outline for UI text and buttons.
  static const outline = Color(0xFF041019);

  static const goldGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [goldLight, gold, goldDeep],
    stops: [0.0, 0.5, 1.0],
  );
}
