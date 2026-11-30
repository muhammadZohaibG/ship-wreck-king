import 'package:flutter/foundation.dart';

import '../data/regions_data.dart';
import '../game/missions/game_event.dart';
import '../game/missions/mission_manager.dart';
import '../game/progression/progression_manager.dart';
import '../models/player_save_data.dart';
import '../models/region_definition.dart';
import 'localization.dart';
import 'save_service.dart';

/// Owns the live save data and exposes validated, auto-saving operations to
/// the UI and the game. Listeners are notified after every change.
class ProfileService extends ChangeNotifier {
  ProfileService(this.saveService);

  final SaveService saveService;
  PlayerSaveData _data = PlayerSaveData.newGame();
  late ProgressionManager progression = ProgressionManager(_data);
  late MissionManager missions = MissionManager(_data, progression);
  bool loaded = false;

  /// Newly unlocked regions waiting to be announced.
  final List<RegionDefinition> pendingRegionUnlocks = [];

  PlayerSaveData get data => _data;
  GameSettings get settings => _data.settings;

  Future<void> load() async {
    _attach(await saveService.load());
    final isNew = saveService.lastLoadSource == SaveLoadSource.fresh;
    progression.sanitize();
    missions.refresh();
    L.language.value = settings.textLanguage;
    loaded = true;
    if (isNew || saveService.lastLoadSource == SaveLoadSource.backup) {
      await save();
    }
    notifyListeners();
  }

  void _attach(PlayerSaveData d) {
    _data = d;
    progression = ProgressionManager(d);
    missions = MissionManager(d, progression);
  }

  Future<void> save() => saveService.save(_data);

  /// Saves and notifies; used after every transaction.
  Future<void> commit() {
    notifyListeners();
    return save();
  }

  /// Runs a dockyard transaction and persists it only on success.
  TxResult transact(TxResult Function(ProgressionManager p) op) {
    final r = op(progression);
    if (r == TxResult.success) commit();
    return r;
  }

  /// Upgrades also feed the "purchase upgrade" mission.
  (TxResult, List<MissionCompletion>) upgrade(
    TxResult Function(ProgressionManager p) op,
  ) {
    final r = op(progression);
    var done = const <MissionCompletion>[];
    if (r == TxResult.success) {
      done = dispatch(GameEvent.upgradePurchased(), save: false);
      commit();
    }
    return (r, done);
  }

  /// Feeds a gameplay event to the mission system.
  List<MissionCompletion> dispatch(GameEvent e, {bool save = true}) {
    final before = {..._data.unlockedRegions};
    final done = missions.handle(e);
    if (done.isNotEmpty) {
      progression.refreshRegionUnlocks();
      for (final id in _data.unlockedRegions.difference(before)) {
        pendingRegionUnlocks.add(regionById(id));
      }
      if (save) commit();
    }
    return done;
  }

  Future<void> resetProgress() async {
    final keepSettings = _data.settings;
    await saveService.wipe();
    _attach(PlayerSaveData.newGame()..settings = keepSettings);
    progression.sanitize();
    pendingRegionUnlocks.clear();
    await commit();
  }
}
