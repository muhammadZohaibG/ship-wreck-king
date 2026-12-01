import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Speaks dialogue with the phone's built-in text-to-speech when no
/// recording is bundled. Never required: if the engine or a language is
/// missing on the device, [canSpeak] is false and the game shows subtitles
/// only. No network voice is requested by the game.
class VoiceService {
  FlutterTts? _tts;
  bool _ready = false;
  final Map<String, String?> _locale = {}; // 'ur' -> 'ur-PK' or null
  Completer<void>? _done;

  static const Map<String, List<String>> _candidates = {
    'ur': ['ur-PK', 'ur-IN', 'ur'],
    'en': ['en-US', 'en-GB', 'en-IN', 'en'],
  };

  Future<void> init() async {
    try {
      final tts = FlutterTts();
      await tts.awaitSpeakCompletion(false);
      tts.setCompletionHandler(() => _done?.complete());
      tts.setCancelHandler(() => _done?.complete());
      tts.setErrorHandler((_) => _done?.complete());
      _tts = tts;
      _ready = true;
      for (final lang in _candidates.keys) {
        _locale[lang] = await _resolve(lang);
      }
      debugPrint('VoiceService: locales $_locale');
    } catch (e) {
      debugPrint('VoiceService: text-to-speech unavailable: $e');
      _ready = false;
    }
  }

  Future<String?> _resolve(String lang) async {
    for (final code in _candidates[lang]!) {
      try {
        final ok = await _tts!.isLanguageAvailable(code);
        if (ok == true || ok == 1) return code;
      } catch (_) {}
    }
    return null;
  }

  /// Whether the device can speak [lang] ('ur' or 'en').
  bool canSpeak(String lang) => _ready && _locale[lang] != null;

  /// Speaks [text]; the returned future completes when speech ends.
  ///
  /// [rate] is the speed (0.5 is normal talking) and [pitch] the voice depth
  /// (1 is normal, lower is deeper). A long story line may take [timeout].
  Future<void> speak(
    String text,
    String lang,
    double volume, {
    double rate = 0.48,
    double pitch = 1.0,
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final code = _locale[lang];
    if (!_ready || code == null || volume <= 0) return;
    try {
      await stop();
      await _tts!.setLanguage(code);
      await _tts!.setVolume(volume.clamp(0.0, 1.0));
      await _tts!.setSpeechRate(rate);
      await _tts!.setPitch(pitch);
      _done = Completer<void>();
      await _tts!.speak(text);
      await _done!.future.timeout(timeout, onTimeout: () {});
    } catch (e) {
      debugPrint('VoiceService: speak failed: $e');
    }
  }

  Future<void> stop() async {
    if (!_ready) return;
    try {
      await _tts!.stop();
    } catch (_) {}
    if (_done != null && !_done!.isCompleted) _done!.complete();
  }
}
