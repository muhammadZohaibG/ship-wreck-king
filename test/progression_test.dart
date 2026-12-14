import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/data/missions_data.dart';
import 'package:ship_wreck_king/data/ships_data.dart';
import 'package:ship_wreck_king/data/upgrades_data.dart';
import 'package:ship_wreck_king/data/weapons_data.dart';
import 'package:ship_wreck_king/game/economy/currency_manager.dart';
import 'package:ship_wreck_king/game/economy/reward_manager.dart';
import 'package:ship_wreck_king/game/missions/game_event.dart';
import 'package:ship_wreck_king/game/missions/mission_manager.dart';
import 'package:ship_wreck_king/game/progression/progression_manager.dart';
import 'package:ship_wreck_king/models/enemy_definition.dart';
import 'package:ship_wreck_king/models/mission_definition.dart';
import 'package:ship_wreck_king/models/player_save_data.dart';

void main() {
  late PlayerSaveData data;
  late ProgressionManager prog;

  setUp(() {
    data = PlayerSaveData.newGame();
    prog = ProgressionManager(data);
  });

  group('CurrencyManager', () {
    test('spend fails without enough coins and never goes negative', () {
      final c = CurrencyManager(data);
      data.coins = 50;
      expect(c.spend(80), isFalse);
      expect(data.coins, 50);
      expect(c.spend(50), isTrue);
      expect(data.coins, 0);
      expect(c.spend(-10), isFalse);
      expect(c.earn(-10), 0);
      expect(data.coins, 0);
    });
  });

  group('RewardManager', () {
    test('an enemy pays out exactly once', () {
      var coins = 0, xp = 0;
      final r = RewardManager(
        grantCoins: (c) => coins += c,
        grantXp: (x) => xp += x,
      );
      expect(r.rewardEnemyKill(7, coins: 30, xp: 10), isNotNull);
      expect(r.rewardEnemyKill(7, coins: 30, xp: 10), isNull);
      expect(coins, 30);
      expect(xp, 10);
      expect(r.sessionKills, 1);
    });

    test('treasure pays out once', () {
      var coins = 0;
      final r = RewardManager(grantCoins: (c) => coins += c, grantXp: (_) {});
      r.rewardTreasure(3, 40);
      r.rewardTreasure(3, 40);
      expect(coins, 40);
      expect(r.sessionTreasures, 1);
    });
  });

  group('Repairs', () {
    test('full health costs nothing and is rejected', () {
      expect(prog.repairCost('skiff'), 0);
      expect(prog.repair('skiff'), TxResult.notNeeded);
    });

    test('cost scales with missing health; coins deducted only on success', () {
      prog.setHealth('skiff', 40);
      final cost = prog.repairCost('skiff');
      expect(cost, (60 * ProgressionManager.repairCoinsPerHp).ceil());
      data.coins = cost - 1;
      expect(prog.repair('skiff'), TxResult.insufficientFunds);
      expect(data.coins, cost - 1);
      expect(prog.healthOf('skiff'), 40);
      data.coins = cost;
      expect(prog.repair('skiff'), TxResult.success);
      expect(data.coins, 0);
      expect(prog.healthOf('skiff'), 100);
    });

    test('partial repair heals only the requested amount', () {
      prog.setHealth('skiff', 10);
      data.coins = 1000;
      expect(prog.repair('skiff', amount: 25), TxResult.success);
      expect(prog.healthOf('skiff'), 35);
    });

    test('defeat salvages a minimum hull so the player can sail again', () {
      prog.setHealth('skiff', 0);
      prog.salvageAfterDefeat('skiff');
      expect(prog.healthOf('skiff'), 25);
    });
  });

  group('Upgrades', () {
    test('cost rises with level, max level enforced, coins validated', () {
      data.coins = 1 << 20;
      final c0 = prog.shipUpgradeCost('skiff', kRudder);
      expect(prog.upgradeShip('skiff', 'rudder'), TxResult.success);
      expect(prog.shipUpgradeCost('skiff', kRudder), greaterThan(c0));
      for (var i = 1; i < kRudder.maxLevel; i++) {
        expect(prog.upgradeShip('skiff', 'rudder'), TxResult.success);
      }
      final before = data.coins;
      expect(prog.upgradeShip('skiff', 'rudder'), TxResult.maxLevel);
      expect(data.coins, before);
      expect(prog.shipUpgradeLevel('skiff', 'rudder'), kRudder.maxLevel);
    });

    test('insufficient funds leaves level and coins unchanged', () {
      data.coins = 0;
      expect(prog.upgradeShip('skiff', 'hull'), TxResult.insufficientFunds);
      expect(prog.shipUpgradeLevel('skiff', 'hull'), 0);
    });

    test('upgrades apply only to their own ship', () {
      data.coins = 1 << 20;
      data.level = 20;
      prog.unlockShip('corsair');
      prog.upgradeShip('skiff', 'hull');
      expect(prog.shipUpgradeLevel('corsair', 'hull'), 0);
      expect(
        prog.statsFor('corsair').maxHealth,
        shipById('corsair').baseHealth,
      );
    });

    test('hull upgrade keeps the same damage taken', () {
      data.coins = 1 << 20;
      prog.setHealth('skiff', 70); // 30 damage
      prog.upgradeShip('skiff', 'hull');
      expect(
        prog.healthOf('skiff'),
        closeTo(prog.statsFor('skiff').maxHealth - 30, 1e-9),
      );
    });

    test('cannot upgrade a ship you do not own or an unknown track', () {
      data.coins = 1 << 20;
      expect(prog.upgradeShip('corsair', 'hull'), TxResult.notOwned);
      expect(prog.upgradeShip('skiff', 'warp_drive'), TxResult.invalid);
    });

    test('weapon upgrades require the weapon to be unlocked', () {
      data.coins = 1 << 20;
      expect(prog.upgradeWeapon('heavy', 'damage'), TxResult.locked);
      expect(prog.upgradeWeapon('basic', 'damage'), TxResult.success);
      expect(prog.weaponUpgradeLevel('basic', 'damage'), 1);
    });
  });

  group('Ships and weapons', () {
    test('starter ship is owned and selected for free', () {
      expect(data.ownedShips, contains('skiff'));
      expect(data.selectedShipId, 'skiff');
      expect(data.coins, greaterThanOrEqualTo(0));
    });

    test('locked ship cannot be selected', () {
      expect(prog.selectShip('corsair'), TxResult.locked);
      expect(data.selectedShipId, 'skiff');
    });

    test('unlock checks level, mission and coins', () {
      final corsair = shipById('corsair');
      data.coins = corsair.unlockCost;
      expect(prog.unlockShip('corsair'), TxResult.levelTooLow);
      data.level = corsair.requiredLevel;
      data.coins = corsair.unlockCost - 1;
      expect(prog.unlockShip('corsair'), TxResult.insufficientFunds);
      data.coins = corsair.unlockCost;
      expect(prog.unlockShip('corsair'), TxResult.success);
      expect(data.coins, 0);
      expect(prog.unlockShip('corsair'), TxResult.alreadyOwned);
      // Owning does not switch the active ship.
      expect(data.selectedShipId, 'skiff');
      expect(prog.selectShip('corsair'), TxResult.success);
    });

    test('legendary ship needs its mission', () {
      data.level = 30;
      data.coins = 1 << 20;
      expect(prog.unlockShip('wreck_king'), TxResult.missionRequired);
      data.completedMissions.add('m12');
      expect(prog.unlockShip('wreck_king'), TxResult.success);
    });

    test('locked weapon cannot be equipped; unlocking deducts coins', () {
      expect(prog.equipWeapon('heavy'), TxResult.locked);
      data.level = 5;
      data.coins = weaponById('heavy').unlockCost;
      expect(prog.unlockWeapon('heavy'), TxResult.success);
      expect(data.coins, 0);
      expect(prog.equipWeapon('heavy'), TxResult.success);
      expect(data.equippedWeaponId, 'heavy');
    });
  });

  group('Levels', () {
    test('xp levels the captain up', () {
      final need = ProgressionManager.xpToNext(1);
      expect(prog.addXp(need), 1);
      expect(data.level, 2);
      expect(data.xp, 0);
      expect(prog.addXp(0), 0);
    });
  });

  group('MissionManager', () {
    late MissionManager missions;
    setUp(() => missions = MissionManager(data, prog));

    test('first mission is active, later ones locked', () {
      expect(missions.currentMission!.id, 'm1');
      expect(missions.isActive(missionById('m2')!), isFalse);
    });

    test('events advance only matching active missions', () {
      missions.handle(GameEvent.enemyDestroyed(EnemyType.scout));
      expect(data.missionProgress['m2'], isNull); // m2 still locked
      final done = missions.handle(GameEvent.distanceSailed(5000));
      expect(done.single.mission.id, 'm1');
      expect(missions.currentMission!.id, 'm2');
      missions.handle(GameEvent.enemyDestroyed(EnemyType.raider));
      expect(missions.progressOf(missionById('m2')!), 0);
      missions.handle(GameEvent.enemyDestroyed(EnemyType.scout));
      expect(missions.progressOf(missionById('m2')!), 1);
    });

    test('mission reward is granted exactly once', () {
      final coins = data.coins;
      final m1 = missionById('m1')!;
      missions.handle(GameEvent.distanceSailed(m1.target.toDouble()));
      missions.handle(GameEvent.distanceSailed(m1.target.toDouble()));
      expect(data.coins, coins + m1.coinReward);
      expect(data.completedMissions.where((m) => m == 'm1').length, 1);
    });

    test('completing m5 unlocks the second region', () {
      data.completedMissions.addAll([
        for (final m in kMissions.takeWhile((m) => m.id != 'm5')) m.id,
      ]);
      expect(prog.isRegionUnlocked('pirate_coast'), isFalse);
      final done = missions.handle(GameEvent.upgradePurchased());
      expect(done.single.mission.id, 'm5');
      expect(prog.isRegionUnlocked('pirate_coast'), isTrue);
    });

    test('harbor defence counts only kills near the harbor', () {
      data.completedMissions.addAll([
        for (final m in kMissions.takeWhile((m) => m.id != 'm8')) m.id,
      ]);
      missions.handle(GameEvent.enemyDestroyed(EnemyType.raider));
      expect(missions.progressOf(missionById('m8')!), 0);
      missions.handle(
        GameEvent.enemyDestroyed(EnemyType.raider, nearHarbor: true),
      );
      expect(missions.progressOf(missionById('m8')!), 1);
    });

    test('boss mission needs the right boss', () {
      data.completedMissions.addAll([
        for (final m in kMissions.takeWhile((m) => m.id != 'm10')) m.id,
      ]);
      missions.handle(
        GameEvent.enemyDestroyed(EnemyType.boss, bossId: 'boss_king'),
      );
      expect(missions.isCompleted('m10'), isFalse);
      missions.handle(
        GameEvent.enemyDestroyed(EnemyType.boss, bossId: 'boss_storm'),
      );
      expect(missions.isCompleted('m10'), isTrue);
    });

    test('every boss comes after a cannon task and a ship task', () {
      final met = <String>{};
      for (final b in kMissions.where(
        (m) => m.objective == MissionObjective.defeatBoss && met.add(m.bossId!),
      )) {
        final i = kMissions.indexOf(b);
        expect(
          kMissions[i - 2].objective,
          MissionObjective.upgradeCannon,
          reason: b.id,
        );
        expect(
          kMissions[i - 1].objective,
          MissionObjective.upgradeShip,
          reason: b.id,
        );
      }
    });

    test('upgrade tasks read the saved upgrades, even ones bought earlier', () {
      data.completedMissions.addAll([
        for (final m in kMissions.takeWhile((m) => m.id != 'm20')) m.id,
      ]);
      expect(missions.currentMission!.id, 'm20'); // cannons first
      expect(missions.progressOf(missionById('m20')!), 0);
      data.coins = 100000;
      data.level = 30;
      // Five cannon levels are asked for before the first boss.
      for (var i = 0; i < 5; i++) {
        expect(prog.upgradeShip('skiff', 'gunnery'), TxResult.success);
      }
      final done = missions.handle(GameEvent.upgradePurchased());
      expect(done.map((c) => c.mission.id), ['m20']);
      expect(missions.currentMission!.id, 'm21'); // now the ship
      // Hull and sails count for the ship; a cannon upgrade does not.
      expect(missions.progressOf(missionById('m21')!), 0);
      // ...and six ship levels.
      for (final t in ['hull', 'armor']) {
        for (var i = 0; i < 3; i++) {
          expect(prog.upgradeShip('skiff', t), TxResult.success);
        }
      }
      final next = missions.handle(GameEvent.upgradePurchased());
      expect(next.map((c) => c.mission.id), ['m21']);
      expect(missions.currentMission!.id, 'm10'); // the boss
    });

    test('upgrades done ahead of time finish the task as it unlocks', () {
      data.coins = 100000;
      data.level = 30;
      for (var i = 0; i < 5; i++) {
        prog.upgradeShip('skiff', 'gunnery');
      }
      for (final t in ['hull', 'armor']) {
        for (var i = 0; i < 3; i++) {
          prog.upgradeShip('skiff', t);
        }
      }
      data.completedMissions.addAll([
        for (final m in kMissions.takeWhile((m) => m.id != 'm20')) m.id,
      ]);
      final done = missions.refresh();
      expect(done.map((c) => c.mission.id), ['m20', 'm21']);
      expect(missions.currentMission!.id, 'm10');
      expect(missions.refresh(), isEmpty); // paid once
    });

    test(
      'the first boss is guarded by experience, a big ship and upgrades',
      () {
        final ids = kMissions.map((m) => m.id).toList();
        final boss = ids.indexOf('m10');
        // The six missions right before Captain Black Storm.
        expect(ids.sublist(boss - 6, boss), [
          'm53', // hunt three heavy warships
          'm45', // captain level 7
          'm46', // own a Raider Brig or bigger
          'm59', // carry supplies through the storm
          'm20', // cannon upgrades
          'm21', // ship upgrades
        ]);
        expect(kMissions[boss].objective, MissionObjective.defeatBoss);
        // He is later in the story than before: past the 14th mission.
        expect(boss + 1, greaterThan(14));
      },
    );

    test('reaching captain level 7 completes Rise in Rank, and only then', () {
      data.completedMissions.addAll([
        for (final m in kMissions.takeWhile((m) => m.id != 'm45')) m.id,
      ]);
      expect(missions.currentMission!.id, 'm45');
      data.level = 6;
      expect(missions.refresh(), isEmpty);
      expect(missions.progressOf(missionById('m45')!), 6);
      data.level = 7;
      final done = missions.refresh();
      expect(done.map((c) => c.mission.id), ['m45']);
      expect(missions.currentMission!.id, 'm46');
    });

    test('owning a Raider Brig (or bigger) completes A Bigger Ship', () {
      data.completedMissions.addAll([
        for (final m in kMissions.takeWhile((m) => m.id != 'm46')) m.id,
      ]);
      expect(missions.currentMission!.id, 'm46');
      data.ownedShips.add('corsair'); // tier 1: not big enough
      expect(missions.refresh(), isEmpty);
      data.ownedShips.add('brig'); // tier 2
      expect(missions.refresh().map((c) => c.mission.id), ['m46']);
      expect(missions.currentMission!.id, 'm59');
    });

    test('meeting the ally and dropping the cargo complete their missions', () {
      data.completedMissions.addAll([
        for (final m in kMissions.takeWhile((m) => m.id != 'm47')) m.id,
      ]);
      expect(missions.currentMission!.id, 'm47');
      missions.handle(GameEvent.cargoDelivered()); // the wrong kind
      expect(missions.isCompleted('m47'), isFalse);
      missions.handle(GameEvent.allyMet());
      expect(missions.isCompleted('m47'), isTrue);
      data.completedMissions.addAll([
        for (final m in kMissions.takeWhile((m) => m.id != 'm48')) m.id,
      ]);
      expect(missions.currentMission!.id, 'm48');
      missions.handle(GameEvent.allyMet());
      expect(missions.isCompleted('m48'), isFalse);
      missions.handle(GameEvent.cargoDelivered());
      expect(missions.isCompleted('m48'), isTrue);
    });

    test('there are at least ten missions forming one chain', () {
      expect(kMissions.length, greaterThanOrEqualTo(10));
      for (var i = 1; i < kMissions.length; i++) {
        expect(kMissions[i].requiresMissionId, kMissions[i - 1].id);
      }
    });
  });
}
