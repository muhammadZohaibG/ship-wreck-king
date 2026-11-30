import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/game/progression/progression_manager.dart';
import 'package:ship_wreck_king/models/player_save_data.dart';
import 'package:ship_wreck_king/screens/shop_screen.dart';
import 'package:ship_wreck_king/services/monetization/ad_service.dart';
import 'package:ship_wreck_king/services/monetization/store_service.dart';
import 'package:ship_wreck_king/services/save_service.dart';

import 'test_helpers.dart';

/// Lets a bottom sheet finish sliding up.
Future<void> openSheet(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  group('Ads', () {
    test('no ad is offered when turned off or unavailable', () async {
      final s = await setUpServices();
      expect(await s.ads.check(AdPlacement.revive), isTrue);
      s.profile.settings.mockAdsAvailable = false;
      expect(await s.ads.check(AdPlacement.revive), isFalse);
      s.profile.settings
        ..mockAdsAvailable = true
        ..adOffers = false;
      expect(await s.ads.check(AdPlacement.revive), isFalse);
    });

    test('daily limit', () async {
      final s = await setUpServices();
      final d = s.profile.data;
      final now = DateTime.now();
      d
        ..adDay = now.year * 10000 + now.month * 100 + now.day
        ..adCount = AdService.dailyLimit;
      expect(await s.ads.check(AdPlacement.freeCoins), isFalse);
      d.adDay = 20000101; // a new day resets the count
      expect(s.ads.watchedToday, 0);
      expect(await s.ads.check(AdPlacement.freeCoins), isTrue);
    });

    test('free coins have a cooldown', () async {
      final s = await setUpServices();
      var now = DateTime(2026, 11, 3, 12);
      final ads = AdService(
        gateway: s.ads.gateway,
        profile: s.profile,
        clock: () => now,
      );
      final c0 = s.profile.data.coins;
      expect(ads.claimFreeCoins(), ads.freeCoinsAmount);
      expect(s.profile.data.coins, c0 + ads.freeCoinsAmount);
      expect(ads.claimFreeCoins(), 0);
      expect(ads.freeCoinsWait, AdService.freeCoinsCooldown);
      now = now.add(AdService.freeCoinsCooldown);
      expect(ads.claimFreeCoins(), ads.freeCoinsAmount);
    });

    test('ad discount makes an upgrade 30% cheaper', () async {
      final s = await setUpServices();
      final p = s.profile.progression;
      final d = s.profile.data;
      const ship = PlayerSaveData.starterShipId;
      d.coins = 100000;
      final before = d.coins;
      expect(p.upgradeShip(ship, 'hull', discount: 0.3), TxResult.success);
      // Level 0 price, discounted.
      final full = before - d.coins;
      d.shipUpgrades[ship]!['hull'] = 0;
      final c = d.coins;
      expect(p.upgradeShip(ship, 'hull'), TxResult.success);
      expect(full, ProgressionManager.discounted(c - d.coins, 0.3));
    });

    test('free repair restores part of the hull', () async {
      final s = await setUpServices();
      final p = s.profile.progression;
      const ship = PlayerSaveData.starterShipId;
      final max = p.statsFor(ship).maxHealth;
      p.setHealth(ship, max * 0.2);
      expect(p.freeRepair(ship, 0.4), TxResult.success);
      expect(p.healthOf(ship), closeTo(max * 0.6, 1e-6));
      p.setHealth(ship, max);
      expect(p.freeRepair(ship, 0.4), TxResult.notNeeded);
    });
  });

  group('Store', () {
    test('a pack delivers its coins and cannons; bundles only once', () async {
      final s = await setUpServices();
      final pack = productById('starter_pack')!;
      final c0 = s.profile.data.coins;
      expect(s.store.canBuy(pack), isTrue);
      s.store.grant(pack);
      expect(s.profile.data.coins, c0 + pack.coins);
      expect(s.profile.data.unlockedWeapons, contains('fire'));
      expect(s.store.canBuy(pack), isFalse);
      // Coin packs can be bought again.
      final coins = productById('coins_small')!;
      s.store.grant(coins);
      expect(s.store.canBuy(coins), isTrue);
    });

    testWidgets('buying in the Shop through the mock payment sheet', (
      tester,
    ) async {
      final s = await setUpServices();
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: ShopScreen()));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Shop'), findsWidgets);
      expect(find.textContaining('No real money'), findsOneWidget);
      final c0 = s.profile.data.coins;
      await tester.tap(find.text('\$0.99'));
      await openSheet(tester);
      expect(
        find.text('TEST STORE — no real money will be charged.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Buy (test)'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(s.profile.data.coins, c0 + 1200);
      expect(s.profile.data.purchases, contains('coins_small'));
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('a failed or cancelled payment gives nothing', (tester) async {
      final s = await setUpServices();
      s.profile.settings.mockPurchasesSucceed = false;
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: ShopScreen()));
      await tester.pump(const Duration(milliseconds: 100));
      final c0 = s.profile.data.coins;
      await tester.tap(find.text('\$0.99'));
      await openSheet(tester);
      await tester.tap(find.text('Buy (test)'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(s.profile.data.coins, c0);
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.text('Payment failed. You were not charged.'),
        findsOneWidget,
      );
      // Cancel.
      s.profile.settings.mockPurchasesSucceed = true;
      await tester.pump(const Duration(seconds: 3));
      await tester.tap(find.text('\$0.99'));
      await openSheet(tester);
      await tester.tap(find.text('Cancel'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(s.profile.data.coins, c0);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('free coins in the Shop after a watched ad', (tester) async {
      final s = await setUpServices();
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: ShopScreen()));
      await tester.pump(const Duration(milliseconds: 100));
      final c0 = s.profile.data.coins;
      await tester.tap(find.text('Get +${s.ads.freeCoinsAmount} coins'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('TEST AD'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1100));
      await tester.tap(find.text('Reward earned! Close'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.profile.data.coins, c0 + s.ads.freeCoinsAmount);
      expect(find.textContaining('Next free coins in'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });
  });

  group('Save v2', () {
    test('new fields survive a save and load', () async {
      final storage = MemoryStorage();
      final d = PlayerSaveData.newGame()
        ..purchases.add('starter_pack')
        ..wreckLoot['pirate_coast'] = [
          [10, 20, 30],
        ]
        ..adDay = 20261103
        ..adCount = 4
        ..settings.autoFire = false
        ..settings.adOffers = false;
      await SaveService(storage).save(d);
      final b = await SaveService(storage).load();
      expect(b.purchases, {'starter_pack'});
      expect(b.wreckLoot['pirate_coast'], [
        [10.0, 20.0, 30.0],
      ]);
      expect(b.adCount, 4);
      expect(b.settings.autoFire, isFalse);
      expect(b.settings.adOffers, isFalse);
    });

    test('defaults: English voice, auto-fire and ad offers on', () {
      final d = PlayerSaveData.newGame();
      expect(d.settings.textLanguage, 'en');
      expect(d.settings.voiceLanguage, 'en');
      expect(d.settings.autoFire, isTrue);
      expect(d.settings.adOffers, isTrue);
    });

    test('a version 1 save switches its voice to English', () {
      final d = SaveService.decode(
        '{"version":1,"settings":{"voiceLanguage":"ur","textLanguage":"en"}}',
      )!;
      expect(d.settings.voiceLanguage, 'en');
      expect(d.version, PlayerSaveData.currentVersion);
    });

    test('malformed wreck loot is dropped', () {
      final d = SaveService.decode(
        '{"version":${PlayerSaveData.currentVersion},'
        '"wreckLoot":{"a":[[1,2],[1,2,"x"],[1,2,-5],[5,6,7]],"b":"bad"}}',
      )!;
      expect(d.wreckLoot['a'], [
        [5.0, 6.0, 7.0],
      ]);
      expect(d.wreckLoot.containsKey('b'), isFalse);
    });
  });
}
