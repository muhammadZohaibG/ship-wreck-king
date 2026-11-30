import 'package:flutter/foundation.dart';

import '../data/strings_ur.dart';

/// UI text language. All on-screen strings are written in English in code
/// and translated here when Urdu is selected.
class L {
  L._();

  /// 'en' or 'ur'. Listened to by the app root to rebuild and flip layout
  /// direction.
  static final ValueNotifier<String> language = ValueNotifier('en');

  static bool get isUrdu => language.value == 'ur';

  static final List<(RegExp, String)> _templates = [
    for (final (p, t) in kUrduTemplates) (RegExp(p), t),
  ];

  /// Translates English UI text into the current language.
  static String t(String en) => isUrdu ? toUrdu(en) : en;

  static String toUrdu(String en) {
    final exact = kUrduStrings[en];
    if (exact != null) return exact;
    for (final (re, out) in _templates) {
      final m = re.firstMatch(en);
      if (m == null) continue;
      var r = out;
      for (var i = 1; i <= m.groupCount; i++) {
        r = r.replaceAll('{$i}', toUrdu(m.group(i)!));
      }
      return r;
    }
    return en;
  }
}
