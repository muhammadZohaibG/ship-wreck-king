import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/player_save_data.dart';

/// Minimal key-value storage so the save logic can be tested in memory.
abstract class SaveStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class SharedPrefsStorage implements SaveStorage {
  SharedPreferences? _prefs;

  Future<SharedPreferences> get _p async =>
      _prefs ??= await SharedPreferences.getInstance();

  @override
  Future<String?> read(String key) async => (await _p).getString(key);

  @override
  Future<void> write(String key, String value) async =>
      (await _p).setString(key, value);

  @override
  Future<void> delete(String key) async => (await _p).remove(key);
}

class MemoryStorage implements SaveStorage {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

enum SaveLoadSource { primary, backup, fresh }

/// Loads and writes the versioned save. A primary slot plus a backup of the
/// last good save protect against corruption.
class SaveService {
  SaveService(this.storage);

  final SaveStorage storage;
  static const String primaryKey = 'swk_save';
  static const String backupKey = 'swk_save_backup';

  SaveLoadSource lastLoadSource = SaveLoadSource.fresh;
  String? _lastGood;
  Future<void> _pending = Future.value();

  Future<PlayerSaveData> load() async {
    for (final (key, source) in [
      (primaryKey, SaveLoadSource.primary),
      (backupKey, SaveLoadSource.backup),
    ]) {
      try {
        final raw = await storage.read(key);
        if (raw == null || raw.isEmpty) continue;
        final data = decode(raw);
        if (data != null) {
          lastLoadSource = source;
          _lastGood = raw;
          return data;
        }
        debugPrint('SaveService: $key is corrupt, trying fallback');
      } catch (e) {
        debugPrint('SaveService: failed reading $key: $e');
      }
    }
    lastLoadSource = SaveLoadSource.fresh;
    return PlayerSaveData.newGame();
  }

  /// Decodes and migrates save JSON; returns null when unusable.
  static PlayerSaveData? decode(String raw) {
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return null;
      return PlayerSaveData.fromJson(migrate(json));
    } catch (_) {
      return null;
    }
  }

  /// Upgrades older save layouts to [PlayerSaveData.currentVersion].
  static Map<String, dynamic> migrate(Map<String, dynamic> json) {
    final v = json['version'];
    final version = v is int ? v : 0;
    if (version < 1) {
      // Pre-release saves stored a single 'health' value for the active ship.
      final h = json['health'];
      final ship = json['selectedShipId'];
      if (h is num && ship is String) {
        json['shipHealth'] = {ship: h.toDouble()};
      }
    }
    if (version < 2) {
      // English became the default voice language.
      final settings = json['settings'];
      if (settings is Map) settings['voiceLanguage'] = 'en';
    }
    if (version < 3) {
      // Longer cannon range and hull-shaped hit areas changed combat only;
      // coins, ships, upgrades and missions carry over untouched. Make sure
      // the sections added since the oldest saves exist so nothing is reset.
      json['settings'] ??= <String, dynamic>{};
    }
    if (version < 4) _creditNewMissions(json, _addedInV4);
    if (version < 5) {
      _creditNewMissions(json, _addedInV5);
      // The seas were made bigger and re-laid, so wrecks saved at the old
      // spots would float inside islands or off the map. Treasure coins in
      // them are small; the loot is simply not carried over.
      json['wreckLoot'] = <String, dynamic>{};
    }
    if (version < 6) _creditNewMissions(json, _addedInV6);
    if (version < 7) _creditNewMissions(json, _addedInV7);
    json['version'] = PlayerSaveData.currentVersion;
    return json;
  }

  /// Missions added in version 4, each with the mission that now follows it.
  /// A captain who already got past that mission was never asked to do the
  /// new one, so it is marked done and nothing is repeated. Listed from the
  /// end of the chain backwards so a run of new missions credits in turn.
  static const Map<String, String> _addedInV4 = {
    'm32': 'm13',
    'm31': 'm32',
    'm30': 'm31',
    'm29': 'm30',
    'm28': 'm29',
    'm27': 'm28',
    'm26': 'm18',
    'm25': 'm16',
    'm24': 'm25',
    'm23': 'm24',
    'm22': 'm12',
    'm21': 'm10',
    'm20': 'm21',
  };

  /// Added in version 5: whales, wrecks, a rare chest, sea monsters, races
  /// and a volcano, in order from the end of the chain backwards.
  static const Map<String, String> _addedInV5 = {
    'm41': 'm31',
    'm40': 'm41',
    'm39': 'm27',
    'm35': 'm19',
    'm43': 'm26',
    'm38': 'm17',
    'm37': 'm23',
    'm42': 'm15',
    'm36': 'm22',
    'm34': 'm7',
    'm33': 'm4',
  };

  /// Added in version 6: more missions before the first boss, and ally and
  /// cargo missions further on. The four gates before Captain Black Storm
  /// are credited only to captains who have already beaten him: someone
  /// stuck at the boss with nothing to show for it must do them now.
  static const Map<String, String> _addedInV6 = {
    'm52': 'm31',
    'm51': 'm40',
    'm50': 'm19',
    'm49': 'm17',
    'm48': 'm15',
    'm47': 'm12',
    'm46': 'm10',
    'm45': 'm10',
    'm53': 'm10',
    'm44': 'm10',
  };

  /// Added in version 7: harder missions in every sea (long voyages, races
  /// through mines, cargo runs, whale and chest hunts, kraken hunts). Each is
  /// credited to a captain who is already past the mission that follows it.
  static const Map<String, String> _addedInV7 = {
    'm54': 'm4',
    'm55': 'm5',
    'm56': 'm7',
    'm57': 'm8',
    'm58': 'm44',
    'm59': 'm20',
    'm60': 'm36',
    'm61': 'm47',
    'm62': 'm42',
    'm63': 'm23',
    'm64': 'm38',
    'm65': 'm26',
    'm66': 'm35',
    'm67': 'm50',
    'm68': 'm51',
    'm69': 'm31',
  };

  static void _creditNewMissions(
    Map<String, dynamic> json,
    Map<String, String> added,
  ) {
    final raw = json['completedMissions'];
    if (raw is! List) return;
    final done = {...raw.whereType<String>()};
    for (final e in added.entries) {
      if (done.contains(e.value)) done.add(e.key);
    }
    json['completedMissions'] = done.toList();
  }

  /// Serialises writes so two quick transactions cannot interleave.
  Future<void> save(PlayerSaveData data) {
    final encoded = jsonEncode(data.toJson());
    _pending = _pending.then((_) async {
      try {
        if (_lastGood != null && _lastGood != encoded) {
          await storage.write(backupKey, _lastGood!);
        }
        await storage.write(primaryKey, encoded);
        _lastGood = encoded;
      } catch (e) {
        debugPrint('SaveService: write failed: $e');
      }
    });
    return _pending;
  }

  Future<void> wipe() async {
    await _pending;
    _lastGood = null;
    await storage.delete(primaryKey);
    await storage.delete(backupKey);
  }
}
