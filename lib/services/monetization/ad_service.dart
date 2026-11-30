import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../widgets/monetization/mock_ad_view.dart';
import '../audio_manager.dart';
import '../profile_service.dart';

/// Where a rewarded ad is offered. Every placement is optional: the player
/// chooses to watch, and nothing in the game requires it.
enum AdPlacement {
  /// Defeat screen: continue the battle with half a hull.
  revive,

  /// Victory or defeat screen: earn this voyage's coins again.
  doubleLoot,

  /// Shop: a few free coins, every few minutes.
  freeCoins,

  /// Dockyard: a free partial repair.
  freeRepair,

  /// Upgrade cards: a discount on one upgrade.
  upgradeDiscount,
}

enum AdResult {
  /// Watched to the end: grant the reward.
  rewarded,

  /// Closed early: no reward.
  skipped,

  /// No ad could be loaded (no network, no fill, daily limit): no reward.
  unavailable,
}

/// The ad network. Replace [MockAdGateway] with a real SDK adapter (AdMob,
/// Unity Ads, ...) that implements the same two calls; nothing else in the
/// game needs to change.
abstract class AdGateway {
  /// Short name shown in Settings.
  String get name;

  /// Whether a rewarded ad for [placement] can be shown right now.
  Future<bool> isAvailable(AdPlacement placement);

  /// Shows the ad and reports how it ended.
  Future<AdResult> show(BuildContext context, AdPlacement placement);
}

/// Simulated ad network for development: fake loading delay, a fill rate
/// below 100% so "no ad available" happens, and a skippable mock advert.
class MockAdGateway implements AdGateway {
  MockAdGateway({
    required this.enabled,
    this.fillRate = 0.9,
    this.loadDelay = const Duration(milliseconds: 450),
    this.watchSeconds = 5,
    math.Random? random,
  }) : _rnd = random ?? math.Random();

  /// The Settings test switch "Mock ads available".
  final bool Function() enabled;
  final double fillRate;
  final Duration loadDelay;
  final int watchSeconds;
  final math.Random _rnd;

  @override
  String get name => 'Mock ads (test mode)';

  @override
  Future<bool> isAvailable(AdPlacement placement) async {
    await Future<void>.delayed(loadDelay);
    return enabled() && _rnd.nextDouble() < fillRate;
  }

  @override
  Future<AdResult> show(BuildContext context, AdPlacement placement) async {
    final watched = await showMockAd(context, seconds: watchSeconds);
    return watched ? AdResult.rewarded : AdResult.skipped;
  }
}

/// Rewarded-ad rules on top of the gateway: the player's "show ad offers"
/// choice, a daily limit and the free-coins cooldown.
class AdService {
  AdService({
    required this.gateway,
    required this.profile,
    this.audio,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  final AdGateway gateway;
  final ProfileService profile;
  final AudioManager? audio;
  final DateTime Function() _now;

  static const int dailyLimit = 20;
  static const Duration freeCoinsCooldown = Duration(minutes: 5);

  bool get offersEnabled => profile.settings.adOffers;

  int get _today {
    final d = _now();
    return d.year * 10000 + d.month * 100 + d.day;
  }

  int get watchedToday =>
      profile.data.adDay == _today ? profile.data.adCount : 0;

  bool get underDailyLimit => watchedToday < dailyLimit;

  /// Whether an ad for [p] can be offered now. Never throws.
  Future<bool> check(AdPlacement p) async {
    if (!offersEnabled || !underDailyLimit) return false;
    try {
      return await gateway.isAvailable(p);
    } catch (_) {
      return false;
    }
  }

  /// Checks availability again, shows the ad and counts it if it was
  /// watched. The caller grants the reward only on [AdResult.rewarded].
  Future<AdResult> watch(BuildContext context, AdPlacement p) async {
    if (!await check(p)) return AdResult.unavailable;
    if (!context.mounted) return AdResult.skipped;
    audio?.duck(true);
    AdResult result;
    try {
      result = await gateway.show(context, p);
    } catch (_) {
      result = AdResult.unavailable;
    } finally {
      audio?.duck(false);
    }
    if (result == AdResult.rewarded) {
      final d = profile.data;
      if (d.adDay != _today) {
        d.adDay = _today;
        d.adCount = 0;
      }
      d.adCount++;
      profile.commit();
    }
    return result;
  }

  // ---------------------------------------------------------- free coins

  int get freeCoinsAmount => 100 + profile.data.level * 25;

  /// Time left before the free-coins ad can be claimed again.
  Duration get freeCoinsWait {
    final next = DateTime.fromMillisecondsSinceEpoch(profile.data.freeCoinsAt)
        .add(freeCoinsCooldown);
    final left = next.difference(_now());
    return left.isNegative ? Duration.zero : left;
  }

  /// Grants the free coins after a watched ad. Returns the coins added, or
  /// 0 while the cooldown is running.
  int claimFreeCoins() {
    if (freeCoinsWait > Duration.zero) return 0;
    profile.data.freeCoinsAt = _now().millisecondsSinceEpoch;
    final got = profile.progression.currency.earn(freeCoinsAmount);
    profile.commit();
    return got;
  }
}
