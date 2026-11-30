/// Puts the player's chosen name wherever the crew addresses them as
/// "Captain". Named rivals ("Captain Redbeard"), titles ("Captain level",
/// "Captain's Treasure") and the generic word ("a good captain") are left
/// alone.
abstract final class CaptainName {
  static const int maxLength = 16;

  static final RegExp _en = RegExp(
    r"\bCaptain\b(?!'s| [Ll]evel| Redbeard| One-Eye| Black Storm)",
  );
  static final RegExp _ur = RegExp(
    r'(?<!اچھا )کپتان(?! سرخ| کالی| کالا| لیول| کا خزانہ| کا ابتدائی)',
  );

  /// Trims, collapses spaces and caps the length; empty when unusable.
  static String clean(String raw) {
    final s = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    return s.length > maxLength ? s.substring(0, maxLength).trim() : s;
  }

  static bool isValid(String raw) => clean(raw).length >= 2;

  /// [text] with "Captain" (or کپتان) replaced by [name]; unchanged when
  /// no name is set.
  static String apply(String text, String name) {
    if (name.isEmpty) return text;
    return text.replaceAll(_en, name).replaceAll(_ur, name);
  }

  static bool addressesCaptain(String text) =>
      _en.hasMatch(text) || _ur.hasMatch(text);
}
