import '../services/captain_name.dart';

/// Persisted audio and gameplay preferences.
class GameSettings {
  GameSettings({
    this.masterVolume = 1.0,
    this.musicVolume = 0.6,
    this.sfxVolume = 0.85,
    this.voiceVolume = 1.0,
    this.muteAll = false,
    this.musicEnabled = true,
    this.voiceEnabled = true,
    this.vibration = true,
    this.graphicsQuality = 1,
    this.aimAssist = true,
    this.autoFire = true,
    this.storyScenes = true,
    this.textLanguage = 'en',
    this.voiceLanguage = 'en',
    this.speakName = true,
    this.adOffers = true,
    this.mockAdsAvailable = true,
    this.mockPurchasesSucceed = true,
  });

  double masterVolume;
  double musicVolume;
  double sfxVolume;
  double voiceVolume;
  bool muteAll;
  bool musicEnabled;
  bool voiceEnabled;
  bool vibration;

  /// 0 = low, 1 = medium, 2 = high.
  int graphicsQuality;
  bool aimAssist;

  /// Cannons facing an enemy fire by themselves.
  bool autoFire;

  /// Tell the story (opening and chapter scenes) as the game goes on.
  bool storyScenes;

  /// On-screen text language: 'en' or 'ur'.
  String textLanguage;

  /// Spoken dialogue language: 'en' or 'ur'. Independent of [textLanguage].
  String voiceLanguage;

  /// Lines that call the player by name use the device voice so the name
  /// can be spoken (recordings only say "Captain").
  bool speakName;

  /// Show optional "watch an ad" offers. Ads are never forced.
  bool adOffers;

  /// Test switches for the mock ad network and store, until real gateways
  /// are connected.
  bool mockAdsAvailable;
  bool mockPurchasesSucceed;

  static const languages = ['en', 'ur'];

  Map<String, dynamic> toJson() => {
    'masterVolume': masterVolume,
    'musicVolume': musicVolume,
    'sfxVolume': sfxVolume,
    'voiceVolume': voiceVolume,
    'muteAll': muteAll,
    'musicEnabled': musicEnabled,
    'voiceEnabled': voiceEnabled,
    'vibration': vibration,
    'graphicsQuality': graphicsQuality,
    'aimAssist': aimAssist,
    'autoFire': autoFire,
    'storyScenes': storyScenes,
    'textLanguage': textLanguage,
    'voiceLanguage': voiceLanguage,
    'speakName': speakName,
    'adOffers': adOffers,
    'mockAdsAvailable': mockAdsAvailable,
    'mockPurchasesSucceed': mockPurchasesSucceed,
  };

  factory GameSettings.fromJson(Object? raw) {
    final j = raw is Map ? raw : const {};
    return GameSettings(
      masterVolume: _vol(j['masterVolume'], 1.0),
      musicVolume: _vol(j['musicVolume'], 0.6),
      sfxVolume: _vol(j['sfxVolume'], 0.85),
      voiceVolume: _vol(j['voiceVolume'], 1.0),
      muteAll: _bool(j['muteAll'], false),
      musicEnabled: _bool(j['musicEnabled'], true),
      voiceEnabled: _bool(j['voiceEnabled'], true),
      vibration: _bool(j['vibration'], true),
      graphicsQuality: _int(j['graphicsQuality'], 1).clamp(0, 2),
      aimAssist: _bool(j['aimAssist'], true),
      autoFire: _bool(j['autoFire'], true),
      storyScenes: _bool(j['storyScenes'], true),
      textLanguage: _lang(j['textLanguage'], 'en'),
      voiceLanguage: _lang(j['voiceLanguage'], 'en'),
      speakName: _bool(j['speakName'], true),
      adOffers: _bool(j['adOffers'], true),
      mockAdsAvailable: _bool(j['mockAdsAvailable'], true),
      mockPurchasesSucceed: _bool(j['mockPurchasesSucceed'], true),
    );
  }

  static String _lang(Object? v, String d) =>
      languages.contains(v) ? v as String : d;

  static double _vol(Object? v, double d) =>
      v is num && v.isFinite ? v.toDouble().clamp(0.0, 1.0) : d;
}

/// All persistent player progression. Mutated only through the managers in
/// `lib/game/economy` and `lib/game/progression`, which validate every change.
class PlayerSaveData {
  PlayerSaveData({
    this.version = currentVersion,
    this.level = 1,
    this.xp = 0,
    this.coins = 0,
    this.totalKills = 0,
    this.treasuresFound = 0,
    this.bossesDefeated = 0,
    this.upgradesPurchased = 0,
    this.distanceSailed = 0,
    required this.selectedShipId,
    required this.ownedShips,
    required this.shipUpgrades,
    required this.shipHealth,
    required this.unlockedWeapons,
    required this.equippedWeaponId,
    required this.weaponUpgrades,
    Map<String, Map<String, String>>? loadouts,
    required this.missionProgress,
    required this.completedMissions,
    required this.unlockedRegions,
    required this.currentRegionId,
    required this.settings,
    required this.flags,
    Set<String>? purchases,
    Map<String, List<List<double>>>? wreckLoot,
    this.adDay = 0,
    this.adCount = 0,
    this.freeCoinsAt = 0,
    this.captainName = '',
  }) : loadouts = loadouts ?? {},
       purchases = purchases ?? {},
       wreckLoot = wreckLoot ?? {};

  static const int currentVersion = 7;
  static const String starterShipId = 'skiff';
  static const String starterWeaponId = 'basic';
  static const String starterRegionId = 'beginners_bay';

  int version;
  int level;
  int xp;
  int coins;
  int totalKills;
  int treasuresFound;
  int bossesDefeated;
  int upgradesPurchased;
  double distanceSailed;
  String selectedShipId;
  Set<String> ownedShips;

  /// shipId -> upgrade track -> level. Upgrades belong to a single ship.
  Map<String, Map<String, int>> shipUpgrades;

  /// shipId -> current hull points. Missing entry means full health.
  Map<String, double> shipHealth;
  Set<String> unlockedWeapons;

  /// Default cannon for mounts that have no explicit loadout entry.
  String equippedWeaponId;

  /// shipId -> mount name -> weaponId ('' means the mount is left empty).
  Map<String, Map<String, String>> loadouts;
  Map<String, Map<String, int>> weaponUpgrades;
  Map<String, int> missionProgress;
  Set<String> completedMissions;
  Set<String> unlockedRegions;
  String currentRegionId;
  GameSettings settings;
  Map<String, bool> flags;

  /// Store products bought (one-time packs cannot be bought twice).
  Set<String> purchases;

  /// regionId -> floating wreck treasure [x, y, coins] left to collect.
  Map<String, List<List<double>>> wreckLoot;

  /// Rewarded ads watched on day [adDay] (yyyymmdd), for the daily limit.
  int adDay;
  int adCount;

  /// When the free-coins ad was last claimed (ms since epoch).
  int freeCoinsAt;

  /// What the crew calls the player (asked on first launch).
  String captainName;

  factory PlayerSaveData.newGame() => PlayerSaveData(
    coins: 150,
    selectedShipId: starterShipId,
    ownedShips: {starterShipId},
    shipUpgrades: {},
    shipHealth: {},
    unlockedWeapons: {starterWeaponId},
    equippedWeaponId: starterWeaponId,
    weaponUpgrades: {},
    missionProgress: {},
    completedMissions: {},
    unlockedRegions: {starterRegionId},
    currentRegionId: starterRegionId,
    settings: GameSettings(),
    flags: {},
  );

  Map<String, dynamic> toJson() => {
    'version': version,
    'level': level,
    'xp': xp,
    'coins': coins,
    'totalKills': totalKills,
    'treasuresFound': treasuresFound,
    'bossesDefeated': bossesDefeated,
    'upgradesPurchased': upgradesPurchased,
    'distanceSailed': distanceSailed,
    'selectedShipId': selectedShipId,
    'ownedShips': ownedShips.toList(),
    'shipUpgrades': shipUpgrades,
    'shipHealth': shipHealth,
    'unlockedWeapons': unlockedWeapons.toList(),
    'equippedWeaponId': equippedWeaponId,
    'loadouts': loadouts,
    'weaponUpgrades': weaponUpgrades,
    'missionProgress': missionProgress,
    'completedMissions': completedMissions.toList(),
    'unlockedRegions': unlockedRegions.toList(),
    'currentRegionId': currentRegionId,
    'settings': settings.toJson(),
    'flags': flags,
    'purchases': purchases.toList(),
    'wreckLoot': wreckLoot,
    'adDay': adDay,
    'adCount': adCount,
    'freeCoinsAt': freeCoinsAt,
    'captainName': captainName,
  };

  /// Parses save JSON defensively: any malformed field falls back to its
  /// new-game default instead of throwing. Cross-references (selected ship
  /// owned, equipped weapon unlocked, ...) are repaired by
  /// `ProgressionManager.sanitize`.
  factory PlayerSaveData.fromJson(Map<String, dynamic> j) {
    final d = PlayerSaveData.newGame();
    return PlayerSaveData(
      version: _int(j['version'], currentVersion),
      level: _int(j['level'], 1).clamp(1, 99),
      xp: _int(j['xp'], 0).clamp(0, 1 << 30),
      coins: _int(j['coins'], d.coins).clamp(0, 1 << 30),
      totalKills: _int(j['totalKills'], 0).clamp(0, 1 << 30),
      treasuresFound: _int(j['treasuresFound'], 0).clamp(0, 1 << 30),
      bossesDefeated: _int(j['bossesDefeated'], 0).clamp(0, 1 << 30),
      upgradesPurchased: _int(j['upgradesPurchased'], 0).clamp(0, 1 << 30),
      distanceSailed: _double(j['distanceSailed'], 0).clamp(0, 1e12),
      selectedShipId: _str(j['selectedShipId'], d.selectedShipId),
      ownedShips: _strSet(j['ownedShips'], d.ownedShips),
      shipUpgrades: _nestedIntMap(j['shipUpgrades']),
      shipHealth: _doubleMap(j['shipHealth']),
      unlockedWeapons: _strSet(j['unlockedWeapons'], d.unlockedWeapons),
      equippedWeaponId: _str(j['equippedWeaponId'], d.equippedWeaponId),
      loadouts: _nestedStrMap(j['loadouts']),
      weaponUpgrades: _nestedIntMap(j['weaponUpgrades']),
      missionProgress: _intMap(j['missionProgress']),
      completedMissions: _strSet(j['completedMissions'], const {}),
      unlockedRegions: _strSet(j['unlockedRegions'], d.unlockedRegions),
      currentRegionId: _str(j['currentRegionId'], d.currentRegionId),
      settings: GameSettings.fromJson(j['settings']),
      flags: _boolMap(j['flags']),
      purchases: _strSet(j['purchases'], const {}),
      wreckLoot: _lootMap(j['wreckLoot']),
      adDay: _int(j['adDay'], 0),
      adCount: _int(j['adCount'], 0).clamp(0, 1000),
      freeCoinsAt: _int(j['freeCoinsAt'], 0),
      captainName: CaptainName.clean(
        j['captainName'] is String ? j['captainName'] as String : '',
      ),
    );
  }
}

int _int(Object? v, int d) =>
    v is int ? v : (v is num && v.isFinite ? v.toInt() : d);
double _double(Object? v, double d) =>
    v is num && v.isFinite ? v.toDouble() : d;
bool _bool(Object? v, bool d) => v is bool ? v : d;
String _str(Object? v, String d) => v is String && v.isNotEmpty ? v : d;

Set<String> _strSet(Object? v, Set<String> d) {
  if (v is! List) return {...d};
  return {...v.whereType<String>()};
}

Map<String, int> _intMap(Object? v) {
  final out = <String, int>{};
  if (v is Map) {
    v.forEach((k, val) {
      if (k is String && val is num && val.isFinite) out[k] = val.toInt();
    });
  }
  return out;
}

Map<String, double> _doubleMap(Object? v) {
  final out = <String, double>{};
  if (v is Map) {
    v.forEach((k, val) {
      if (k is String && val is num && val.isFinite) out[k] = val.toDouble();
    });
  }
  return out;
}

Map<String, bool> _boolMap(Object? v) {
  final out = <String, bool>{};
  if (v is Map) {
    v.forEach((k, val) {
      if (k is String && val is bool) out[k] = val;
    });
  }
  return out;
}

Map<String, Map<String, String>> _nestedStrMap(Object? v) {
  final out = <String, Map<String, String>>{};
  if (v is Map) {
    v.forEach((k, val) {
      if (k is String && val is Map) {
        final inner = <String, String>{};
        val.forEach((m, w) {
          if (m is String && w is String) inner[m] = w;
        });
        out[k] = inner;
      }
    });
  }
  return out;
}

Map<String, Map<String, int>> _nestedIntMap(Object? v) {
  final out = <String, Map<String, int>>{};
  if (v is Map) {
    v.forEach((k, val) {
      if (k is String) out[k] = _intMap(val);
    });
  }
  return out;
}

Map<String, List<List<double>>> _lootMap(Object? v) {
  final out = <String, List<List<double>>>{};
  if (v is! Map) return out;
  v.forEach((k, list) {
    if (k is! String || list is! List) return;
    final items = <List<double>>[];
    for (final e in list) {
      if (e is List &&
          e.length == 3 &&
          e.every((n) => n is num && n.isFinite) &&
          (e[2] as num) > 0) {
        items.add([for (final n in e) (n as num).toDouble()]);
      }
    }
    out[k] = items.take(30).toList();
  });
  return out;
}
