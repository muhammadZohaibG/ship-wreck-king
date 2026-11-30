import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/player_save_data.dart';

enum Sfx {
  cannonFire('cannon_fire'),
  cannonHeavy('cannon_heavy'),
  impactWood('impact_wood'),
  splash('splash'),
  explosion('explosion'),
  shipSink('ship_sink'),
  coin('coin'),
  treasureOpen('treasure_open'),
  button('button'),
  repair('repair'),
  upgrade('upgrade'),
  warning('warning'),
  victory('victory'),
  defeat('defeat'),
  unlock('unlock');

  const Sfx(this.file);
  final String file;
  String get asset => 'audio/sfx/$file.wav';
}

enum MusicTrack {
  menu('audio/music/menu_theme.m4a'),
  battle('audio/music/battle_theme.m4a'),

  /// Loading screen: a heavy call to arms.
  war('audio/music/war_theme.m4a');

  const MusicTrack(this.asset);
  final String asset;
}

enum Ambience {
  ocean('audio/ambience/ocean_waves.wav'),
  dockyard('audio/ambience/dockyard.wav');

  const Ambience(this.asset);
  final String asset;
}

/// Plays bundled audio. Every call is fire-and-forget and swallows platform
/// errors so missing codecs or assets can never crash gameplay.
class AudioManager {
  AudioManager();

  static const int _sfxVoices = 6;
  static const Duration _sameSoundGap = Duration(milliseconds: 70);

  GameSettings _settings = GameSettings();
  bool _available = false;
  final Set<String> _bundled = {};
  final List<AudioPlayer> _sfx = [];
  int _nextSfx = 0;
  AudioPlayer? _music;
  AudioPlayer? _ambience;
  AudioPlayer? _voice;
  MusicTrack? _currentMusic;
  Ambience? _currentAmbience;
  bool _suspended = false;
  final Map<Sfx, DateTime> _lastPlayed = {};

  bool get available => _available;

  /// True when a bundled asset exists (e.g. a recorded voice line).
  bool hasAsset(String asset) => _bundled.contains('assets/$asset');

  /// Reads the asset manifest so voice lines can be resolved without
  /// attempting to load missing files.
  Future<void> indexAssets() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      _bundled
        ..clear()
        ..addAll(
          manifest.listAssets().where((a) => a.startsWith('assets/audio/')),
        );
    } catch (e) {
      debugPrint('AudioManager: asset manifest unavailable: $e');
    }
  }

  Future<void> init(GameSettings settings) async {
    _settings = settings;
    try {
      await AudioPlayer.global.setAudioContext(
        AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers)
            .build(),
      );
      for (var i = 0; i < _sfxVoices; i++) {
        final p = AudioPlayer(playerId: 'sfx_$i');
        await p.setReleaseMode(ReleaseMode.stop);
        _sfx.add(p);
      }
      _music = AudioPlayer(playerId: 'music');
      await _music!.setReleaseMode(ReleaseMode.loop);
      _ambience = AudioPlayer(playerId: 'ambience');
      await _ambience!.setReleaseMode(ReleaseMode.loop);
      _voice = AudioPlayer(playerId: 'voice');
      await _voice!.setReleaseMode(ReleaseMode.stop);
      _available = true;
    } catch (e) {
      debugPrint('AudioManager: audio unavailable: $e');
      _available = false;
    }
  }

  /// Pre-decodes short effects so the first cannon shot has no delay.
  Future<void> preload() async {
    if (!_available) return;
    try {
      final cache = AudioCache.instance;
      await cache.loadAll([
        for (final s in Sfx.values)
          if (hasAsset(s.asset) || _bundled.isEmpty) s.asset,
      ]);
    } catch (e) {
      debugPrint('AudioManager: preload failed: $e');
    }
  }

  double get _master => _settings.muteAll ? 0 : _settings.masterVolume;

  /// Music sits under voice and effects even at 100%, and dips further
  /// while a character is speaking.
  static const double musicMix = 0.7;
  static const double duckLevel = 0.3;
  bool _ducked = false;

  double get _musicVol => _settings.musicEnabled
      ? _master * _settings.musicVolume * musicMix * (_ducked ? duckLevel : 1)
      : 0;
  double get _ambienceVol => _sfxVol * 0.45 * (_ducked ? 0.5 : 1);

  /// Lowers music and ambience while dialogue is playing.
  void duck(bool on) {
    if (_ducked == on) return;
    _ducked = on;
    if (!_available) return;
    _guard(() async {
      await _music?.setVolume(_musicVol);
      await _ambience?.setVolume(_ambienceVol);
    });
  }

  bool get isDucked => _ducked;
  double get _sfxVol => _master * _settings.sfxVolume;
  double get _voiceVol =>
      _settings.voiceEnabled ? _master * _settings.voiceVolume : 0;

  bool get voiceAudible => _voiceVol > 0;
  double get voiceVolume => _voiceVol;

  /// Re-applies volumes after the settings screen changes them.
  void applySettings(GameSettings s) {
    _settings = s;
    if (!_available) return;
    _guard(() async {
      await _music?.setVolume(_musicVol);
      await _ambience?.setVolume(_ambienceVol);
      await _voice?.setVolume(_voiceVol);
      if (_musicVol <= 0) {
        await _music?.pause();
      } else if (_currentMusic != null && !_suspended) {
        await _music?.resume();
      }
    });
  }

  void playSfx(Sfx s, {double volume = 1}) {
    if (!_available || _suspended) return;
    final v = (_sfxVol * volume).clamp(0.0, 1.0);
    if (v <= 0.01) return;
    final now = DateTime.now();
    final last = _lastPlayed[s];
    if (last != null && now.difference(last) < _sameSoundGap) return;
    _lastPlayed[s] = now;
    final p = _sfx[_nextSfx];
    _nextSfx = (_nextSfx + 1) % _sfx.length;
    _guard(() async {
      await p.stop();
      await p.play(AssetSource(s.asset), volume: v);
    });
  }

  void playMusic(MusicTrack t) {
    if (!_available) return;
    if (_currentMusic == t) {
      if (!_suspended && _musicVol > 0) _guard(() => _music!.resume());
      return;
    }
    _currentMusic = t;
    _guard(() async {
      await _music!.stop();
      await _music!.setVolume(_musicVol);
      if (_musicVol > 0 && !_suspended) {
        await _music!.play(AssetSource(t.asset), volume: _musicVol);
      } else {
        await _music!.setSource(AssetSource(t.asset));
      }
    });
  }

  void playAmbience(Ambience? a) {
    if (!_available || _currentAmbience == a) return;
    _currentAmbience = a;
    _guard(() async {
      await _ambience!.stop();
      if (a != null && !_suspended) {
        await _ambience!.play(AssetSource(a.asset), volume: _ambienceVol);
      }
    });
  }

  /// Plays a voice line if its recording is bundled. Returns its duration,
  /// or null when no recording exists (the caller then shows subtitles only).
  Future<Duration?> playVoice(String asset) async {
    if (!_available || !hasAsset(asset) || _voiceVol <= 0) return null;
    try {
      await _voice!.stop();
      await _voice!.play(AssetSource(asset), volume: _voiceVol);
      final d = await _voice!.getDuration();
      return d ?? const Duration(seconds: 3);
    } catch (e) {
      debugPrint('AudioManager: voice $asset failed: $e');
      return null;
    }
  }

  void stopVoice() {
    if (_available) _guard(() => _voice!.stop());
  }

  /// Called when gameplay pauses or the app goes to the background.
  void suspend({bool keepMusic = false}) {
    if (!_available) return;
    _suspended = !keepMusic;
    _guard(() async {
      await _ambience?.pause();
      if (!keepMusic) await _music?.pause();
      for (final p in _sfx) {
        await p.stop();
      }
    });
  }

  void resume() {
    if (!_available) return;
    _suspended = false;
    _guard(() async {
      if (_currentMusic != null && _musicVol > 0) await _music?.resume();
      if (_currentAmbience != null) await _ambience?.resume();
    });
  }

  void _guard(Future<void> Function() f) {
    unawaited(
      f().catchError((Object e) {
        debugPrint('AudioManager: $e');
      }),
    );
  }

  Future<void> dispose() async {
    for (final p in [..._sfx, _music, _ambience, _voice]) {
      try {
        await p?.dispose();
      } catch (_) {}
    }
    _sfx.clear();
    _available = false;
  }
}
