import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/dialogue_data.dart';
import 'audio_manager.dart';
import 'captain_name.dart';
import 'voice_service.dart';

class ActiveLine {
  const ActiveLine(this.line, this.priority, this.hasVoice);

  final DialogueLine line;
  final int priority;
  final bool hasVoice;
}

class _Queued {
  _Queued(this.line, this.priority, this.at);

  final DialogueLine line;
  final int priority;
  final double at;
}

/// Plays dialogue one line at a time with subtitles.
///
/// Voice comes from a bundled recording in the chosen voice language, else
/// from the phone's text-to-speech if that language is installed, else the
/// line is subtitle-only.
///
/// * Per-event cooldowns stop warnings repeating every frame.
/// * Higher-priority lines interrupt lower ones; others wait in a short
///   queue; ambient chatter is dropped when someone is already talking.
/// * When no recording is bundled the subtitle is shown for a time based on
///   its length, so the game is fully playable without voice files.
class DialogueManager {
  DialogueManager({
    this.audio,
    this.voice,
    String Function()? voiceLanguage,
    String Function()? captainName,
    bool Function()? speakName,
    bool autoTick = true,
  }) : voiceLanguage = voiceLanguage ?? (() => 'en'),
       captainName = captainName ?? (() => ''),
       speakName = speakName ?? (() => false) {
    if (autoTick) {
      _timer = Timer.periodic(
        const Duration(milliseconds: 100),
        (_) => tick(0.1),
      );
    }
  }

  final AudioManager? audio;
  final VoiceService? voice;
  final String Function() voiceLanguage;

  /// The player's name, put in place of "Captain".
  final String Function() captainName;
  final bool Function() speakName;
  Timer? _timer;
  final ValueNotifier<ActiveLine?> current = ValueNotifier(null);
  final List<_Queued> _queue = [];
  final Map<DialogueEvent, double> _lastPlayed = {};
  final Map<DialogueEvent, int> _variant = {};
  double _time = 0;
  double _remaining = 0;
  int _generation = 0;

  static const int maxQueue = 3;
  static const double staleSeconds = 6;

  /// Subtitle-only display time for a line of [chars] characters.
  static double readingTime(int chars) => (1.4 + chars * 0.065).clamp(2.2, 6.0);

  /// Requests [event]. Returns false if suppressed by cooldown or dropped.
  bool say(DialogueEvent event, {bool ignoreCooldown = false}) {
    final entry = kDialogue[event];
    if (entry == null || entry.lines.isEmpty) return false;
    final last = _lastPlayed[event];
    if (!ignoreCooldown &&
        last != null &&
        _time - last < entry.cooldownSeconds) {
      return false;
    }
    final idx = _variant[event] ?? 0;
    _variant[event] = idx + 1;
    final line = entry.lines[idx % entry.lines.length];
    final playing = current.value;

    if (playing == null) {
      _lastPlayed[event] = _time;
      _start(line, entry.priority);
      return true;
    }
    if (entry.priority > playing.priority &&
        entry.priority >= DialoguePriority.important) {
      _lastPlayed[event] = _time;
      _start(line, entry.priority);
      return true;
    }
    if (entry.priority == DialoguePriority.ambient) return false;
    if (_queue.any((q) => q.line.id == line.id) || playing.line.id == line.id) {
      return false;
    }
    _queue.add(_Queued(line, entry.priority, _time));
    if (_queue.length > maxQueue) {
      _queue.sort((a, b) => b.priority.compareTo(a.priority));
      _queue.removeLast();
    }
    _lastPlayed[event] = _time;
    return true;
  }

  void _start(DialogueLine line, int priority) {
    final gen = ++_generation;
    final lang = voiceLanguage();
    final audible = audio?.voiceAudible == true;
    final name = captainName();
    // Recordings say "Captain"; to hear the player's name, lines that
    // address them are read by the device voice instead (when available).
    final byName =
        name.isNotEmpty &&
        speakName() &&
        voice?.canSpeak(lang) == true &&
        CaptainName.addressesCaptain(line.spoken(lang));
    final recorded =
        audible && !byName && audio?.hasAsset(line.voiceAsset(lang)) == true;
    final spoken = audible && !recorded && voice?.canSpeak(lang) == true;
    current.value = ActiveLine(line, priority, recorded || spoken);
    audio?.duck(recorded || spoken);
    _remaining = readingTime(line.en.length);
    if (recorded) {
      audio!.playVoice(line.voiceAsset(lang)).then((d) {
        if (d != null && gen == _generation) {
          _remaining = d.inMilliseconds / 1000 + 0.5;
        }
      });
    } else if (spoken) {
      // Keep the subtitle up until speech finishes (bounded by a timeout).
      _remaining = 9;
      voice!.speak(line.spokenFor(lang, name), lang, audio!.voiceVolume).then((
        _,
      ) {
        if (gen == _generation && _remaining > 0.6) _remaining = 0.6;
      });
    }
  }

  void tick(double dt) {
    _time += dt;
    if (current.value == null) return;
    _remaining -= dt;
    if (_remaining > 0) return;
    current.value = null;
    audio?.duck(false);
    _queue.removeWhere((q) => _time - q.at > staleSeconds);
    if (_queue.isEmpty) return;
    _queue.sort((a, b) {
      final p = b.priority.compareTo(a.priority);
      return p != 0 ? p : a.at.compareTo(b.at);
    });
    final next = _queue.removeAt(0);
    _start(next.line, next.priority);
  }

  /// Skips the current line (e.g. on tap).
  void skip() {
    _remaining = 0;
    audio?.stopVoice();
    voice?.stop();
    tick(0);
  }

  void clear() {
    _queue.clear();
    _generation++;
    audio?.stopVoice();
    voice?.stop();
    current.value = null;
    audio?.duck(false);
  }

  int get queuedCount => _queue.length;

  void dispose() {
    _timer?.cancel();
    current.dispose();
  }
}
