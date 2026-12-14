import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/data/missions_data.dart';
import 'package:ship_wreck_king/game/progression/progression_manager.dart';
import 'package:ship_wreck_king/models/player_save_data.dart';
import 'package:ship_wreck_king/services/profile_service.dart';
import 'package:ship_wreck_king/services/save_service.dart';

void main() {
  group('SaveService', () {
    test('new player gets a fresh save with starter ship', () async {
      final s = SaveService(MemoryStorage());
      final d = await s.load();
      expect(s.lastLoadSource, SaveLoadSource.fresh);
      expect(d.ownedShips, {'skiff'});
      expect(d.currentRegionId, 'beginners_bay');
    });

    test('round-trips all progression fields', () async {
      final storage = MemoryStorage();
      final s = SaveService(storage);
      final d = PlayerSaveData.newGame()
        ..coins = 1234
        ..level = 4
        ..xp = 17
        ..totalKills = 9
        ..ownedShips.add('corsair')
        ..selectedShipId = 'corsair'
        ..shipUpgrades['corsair'] = {'hull': 2}
        ..shipHealth['corsair'] = 55.5
        ..unlockedWeapons.add('heavy')
        ..equippedWeaponId = 'heavy'
        ..weaponUpgrades['heavy'] = {'damage': 3}
        ..missionProgress['m2'] = 2
        ..completedMissions.add('m1')
        ..settings.musicVolume = 0.2
        ..settings.aimAssist = false
        ..flags['king'] = true;
      await s.save(d);
      final loaded = await SaveService(storage).load();
      expect(loaded.coins, 1234);
      expect(loaded.level, 4);
      expect(loaded.selectedShipId, 'corsair');
      expect(loaded.shipUpgrades['corsair'], {'hull': 2});
      expect(loaded.shipHealth['corsair'], 55.5);
      expect(loaded.equippedWeaponId, 'heavy');
      expect(loaded.weaponUpgrades['heavy'], {'damage': 3});
      expect(loaded.missionProgress['m2'], 2);
      expect(loaded.completedMissions, {'m1'});
      expect(loaded.settings.musicVolume, 0.2);
      expect(loaded.settings.aimAssist, isFalse);
      expect(loaded.flags['king'], isTrue);
    });

    test('corrupt primary falls back to the last good backup', () async {
      final storage = MemoryStorage();
      final s = SaveService(storage);
      await s.save(PlayerSaveData.newGame()..coins = 10);
      await s.save(PlayerSaveData.newGame()..coins = 20);
      storage.values[SaveService.primaryKey] = '{not json';
      final s2 = SaveService(storage);
      final d = await s2.load();
      expect(s2.lastLoadSource, SaveLoadSource.backup);
      expect(d.coins, 10);
    });

    test(
      'garbage everywhere yields a fresh game instead of crashing',
      () async {
        final storage = MemoryStorage()
          ..values[SaveService.primaryKey] = '[1,2,3]'
          ..values[SaveService.backupKey] = 'null';
        final s = SaveService(storage);
        final d = await s.load();
        expect(s.lastLoadSource, SaveLoadSource.fresh);
        expect(d.coins, PlayerSaveData.newGame().coins);
      },
    );

    test('wrong field types fall back to defaults', () {
      final d = SaveService.decode(
        jsonEncode({
          'coins': 'lots',
          'level': -5,
          'ownedShips': 'skiff',
          'settings': {'musicVolume': 7, 'graphicsQuality': 99},
          'shipHealth': {'skiff': 'full'},
        }),
      )!;
      expect(d.coins, PlayerSaveData.newGame().coins);
      expect(d.level, 1);
      expect(d.ownedShips, {'skiff'});
      expect(d.settings.musicVolume, 1.0);
      expect(d.settings.graphicsQuality, 2);
      expect(d.shipHealth, isEmpty);
    });

    test('older save versions are migrated', () {
      final d = SaveService.decode(
        jsonEncode({'selectedShipId': 'skiff', 'health': 42}),
      )!;
      expect(d.version, PlayerSaveData.currentVersion);
      expect(d.shipHealth['skiff'], 42);
    });

    test('a version 2 save keeps all progress when upgraded', () {
      final old = PlayerSaveData.newGame().toJson()
        ..['version'] = 2
        ..['coins'] = 1234
        ..['ownedShips'] = ['skiff', 'corsair']
        ..['selectedShipId'] = 'corsair';
      final d = SaveService.decode(jsonEncode(old))!;
      expect(d.version, PlayerSaveData.currentVersion);
      expect(d.coins, 1234);
      expect(d.ownedShips, {'skiff', 'corsair'});
      expect(d.selectedShipId, 'corsair');
    });

    test('new missions are credited to captains who are already past them', () {
      // Finished Captain Black Storm (m10) and the Elite Hunt (m12) in the
      // old 19-mission game: the new prep tasks before them must not return.
      final old = PlayerSaveData.newGame().toJson()
        ..['version'] = 3
        ..['completedMissions'] = [
          for (final id in [
            'm1', 'm2', 'm3', 'm4', 'm5', 'm6', 'm7', 'm8', 'm9', //
            'm10', 'm11', 'm12',
          ])
            id,
        ];
      final d = SaveService.decode(jsonEncode(old))!;
      expect(d.completedMissions, containsAll(['m20', 'm21', 'm22']));
      // ...but ones further on are still ahead of them.
      expect(d.completedMissions, isNot(contains('m23')));
      expect(d.completedMissions, isNot(contains('m30')));
    });

    test('a version 4 save gets the new missions and loses stale wrecks', () {
      // Finished the first seven missions of the 32-mission game.
      final old = PlayerSaveData.newGame().toJson()
        ..['version'] = 4
        ..['completedMissions'] = ['m1', 'm2', 'm3', 'm4', 'm5', 'm6', 'm7']
        ..['coins'] = 777
        ..['wreckLoot'] = {
          'beginners_bay': [
            [100.0, 200.0, 30.0],
          ],
        };
      final d = SaveService.decode(jsonEncode(old))!;
      // The whale and wreck missions sit before m4 and m7: already past.
      expect(d.completedMissions, containsAll(['m33', 'm34']));
      expect(d.completedMissions, isNot(contains('m36')));
      expect(d.coins, 777);
      // The seas were re-laid, so saved wreck spots no longer mean anything.
      expect(d.wreckLoot, isEmpty);
    });

    test('a captain stuck at the first boss must do the new gates', () {
      // At the old Captain Black Storm fight: ready for the boss, with the
      // old cannon and ship tasks done, but none of the new gates.
      final old = PlayerSaveData.newGame().toJson()
        ..['version'] = 5
        ..['completedMissions'] = [
          for (final m in kMissions.takeWhile((m) => m.id != 'm10'))
            if (!{'m44', 'm53', 'm45', 'm46'}.contains(m.id)) m.id,
        ];
      final d = SaveService.decode(jsonEncode(old))!;
      expect(d.version, PlayerSaveData.currentVersion);
      for (final gate in ['m44', 'm53', 'm45', 'm46']) {
        expect(d.completedMissions, isNot(contains(gate)), reason: gate);
      }
      // Nothing else was lost.
      expect(d.completedMissions, containsAll(['m9', 'm20', 'm21']));
    });

    test('a captain who already beat the boss is credited the new gates', () {
      final old = PlayerSaveData.newGame().toJson()
        ..['version'] = 5
        ..['completedMissions'] = [
          for (final m in kMissions.takeWhile((m) => m.id != 'm11'))
            if (!{'m44', 'm53', 'm45', 'm46'}.contains(m.id)) m.id,
        ];
      final d = SaveService.decode(jsonEncode(old))!;
      expect(
        d.completedMissions,
        containsAll(['m10', 'm44', 'm53', 'm45', 'm46']),
      );
    });

    test('a finished game is credited with every new mission', () {
      final old = PlayerSaveData.newGame().toJson()
        ..['version'] = 3
        ..['completedMissions'] = [
          for (final m in kMissions)
            if (int.parse(m.id.substring(1)) <= 19) m.id,
          'm13',
        ];
      final d = SaveService.decode(jsonEncode(old))!;
      // Only the missions that existed then; those added after the crown are
      // still to be played.
      expect(d.completedMissions, {
        for (final m in kMissions)
          if (m.order <= 69) m.id,
      });
    });

    test('sanitize repairs impossible cross references', () {
      final d = PlayerSaveData.newGame()
        ..selectedShipId = 'ghost_ship'
        ..ownedShips = {'ghost_ship'}
        ..equippedWeaponId = 'laser'
        ..unlockedWeapons = {}
        ..shipUpgrades['skiff'] = {'hull': 99, 'bogus': 1}
        ..shipHealth['skiff'] = 1e9
        ..unlockedRegions = {}
        ..currentRegionId = 'atlantis'
        ..coins = -50;
      ProgressionManager(d).sanitize();
      expect(d.selectedShipId, 'skiff');
      expect(d.ownedShips, {'skiff'});
      expect(d.equippedWeaponId, 'basic');
      expect(d.shipUpgrades['skiff'], {'hull': 6});
      expect(
        d.shipHealth['skiff'],
        ProgressionManager(d).statsFor('skiff').maxHealth,
      );
      expect(d.currentRegionId, 'beginners_bay');
      expect(d.coins, 0);
    });
  });

  group('ProfileService', () {
    test('transactions persist and survive a restart', () async {
      final storage = MemoryStorage();
      final p = ProfileService(SaveService(storage));
      await p.load();
      p.data.coins = 5000;
      p.data.level = 3;
      final (r, _) = p.upgrade((m) => m.upgradeShip('skiff', 'hull'));
      expect(r, TxResult.success);
      expect(p.transact((m) => m.unlockShip('corsair')), TxResult.success);
      await p.save();

      final again = ProfileService(SaveService(storage));
      await again.load();
      expect(again.progression.shipUpgradeLevel('skiff', 'hull'), 1);
      expect(again.data.ownedShips, contains('corsair'));
      expect(again.data.upgradesPurchased, 1);
    });

    test('reset wipes progress but keeps settings', () async {
      final storage = MemoryStorage();
      final p = ProfileService(SaveService(storage));
      await p.load();
      p.data.coins = 999;
      p.settings.musicVolume = 0.1;
      await p.resetProgress();
      expect(p.data.coins, PlayerSaveData.newGame().coins);
      expect(p.settings.musicVolume, 0.1);
      final again = ProfileService(SaveService(storage));
      await again.load();
      expect(again.data.coins, PlayerSaveData.newGame().coins);
    });
  });
}
