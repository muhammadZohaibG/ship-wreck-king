import 'package:flutter/material.dart';

import '../../widgets/monetization/mock_payment_sheet.dart';
import '../profile_service.dart';

/// Something for sale in the Shop.
class StoreProduct {
  const StoreProduct({
    required this.id,
    required this.title,
    required this.description,
    required this.price,
    this.coins = 0,
    this.weaponIds = const [],
    this.oneTime = false,
    this.badge,
  });

  final String id;
  final String title;
  final String description;

  /// Display price. A real store reports the localised price instead.
  final String price;
  final int coins;

  /// Cannons unlocked by the purchase, whatever the captain level.
  final List<String> weaponIds;

  /// Bundles can be bought only once.
  final bool oneTime;
  final String? badge;
}

const List<StoreProduct> kStoreProducts = [
  StoreProduct(
    id: 'starter_pack',
    title: 'Captain\'s Starter Pack',
    description: '2,500 coins and the Fire Cannon. Once per captain.',
    price: '\$2.99',
    coins: 2500,
    weaponIds: ['fire'],
    oneTime: true,
    badge: 'Best start',
  ),
  StoreProduct(
    id: 'coins_small',
    title: 'Pouch of Doubloons',
    description: '1,200 coins.',
    price: '\$0.99',
    coins: 1200,
  ),
  StoreProduct(
    id: 'coins_medium',
    title: 'Chest of Doubloons',
    description: '7,000 coins.',
    price: '\$4.99',
    coins: 7000,
    badge: 'Popular',
  ),
  StoreProduct(
    id: 'coins_large',
    title: 'Royal Treasury',
    description: '16,000 coins.',
    price: '\$9.99',
    coins: 16000,
    badge: 'Best value',
  ),
  StoreProduct(
    id: 'inferno_pack',
    title: 'Inferno Bundle',
    description:
        'Dragon Fire Cannon, Chain Shot and 3,000 coins. Once per captain.',
    price: '\$6.99',
    coins: 3000,
    weaponIds: ['dragon', 'chain'],
    oneTime: true,
  ),
];

StoreProduct? productById(String id) {
  for (final p in kStoreProducts) {
    if (p.id == id) return p;
  }
  return null;
}

enum PurchaseResult { success, cancelled, failed, unavailable, alreadyOwned }

const Map<PurchaseResult, String> kPurchaseMessages = {
  PurchaseResult.success: 'Purchase complete!',
  PurchaseResult.cancelled: 'Purchase cancelled.',
  PurchaseResult.failed: 'Payment failed. You were not charged.',
  PurchaseResult.unavailable: 'The store is not available right now.',
  PurchaseResult.alreadyOwned: 'You already own this pack.',
};

/// The payment gateway. Replace [MockStoreGateway] with a real adapter
/// (Google Play Billing via in_app_purchase, a payment provider, ...) that
/// implements the same calls; the Shop and the rewards stay the same.
abstract class StoreGateway {
  String get name;
  Future<bool> isAvailable();

  /// Charges the player for [product]. Must only return success once the
  /// payment is confirmed.
  Future<PurchaseResult> purchase(BuildContext context, StoreProduct product);
}

/// Simulated store: a confirmation sheet clearly marked as a test, a short
/// "processing" delay, and no real money involved.
class MockStoreGateway implements StoreGateway {
  MockStoreGateway({
    required this.succeed,
    this.delay = const Duration(milliseconds: 900),
  });

  /// The Settings test switch "Mock purchases succeed".
  final bool Function() succeed;
  final Duration delay;

  @override
  String get name => 'Mock store (test mode)';

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<PurchaseResult> purchase(
    BuildContext context,
    StoreProduct product,
  ) async {
    final ok = await showMockPaymentSheet(context, product, processing: delay);
    if (!ok) return PurchaseResult.cancelled;
    return succeed() ? PurchaseResult.success : PurchaseResult.failed;
  }
}

class StoreService {
  StoreService({required this.gateway, required this.profile});

  final StoreGateway gateway;
  final ProfileService profile;

  bool owns(StoreProduct p) => profile.data.purchases.contains(p.id);

  bool canBuy(StoreProduct p) => !(p.oneTime && owns(p));

  Future<PurchaseResult> buy(BuildContext context, StoreProduct p) async {
    if (!canBuy(p)) return PurchaseResult.alreadyOwned;
    bool available;
    try {
      available = await gateway.isAvailable();
    } catch (_) {
      available = false;
    }
    if (!available) return PurchaseResult.unavailable;
    if (!context.mounted) return PurchaseResult.cancelled;
    PurchaseResult r;
    try {
      r = await gateway.purchase(context, p);
    } catch (_) {
      r = PurchaseResult.failed;
    }
    if (r == PurchaseResult.success) grant(p);
    return r;
  }

  /// Delivers what [p] contains and records the purchase.
  void grant(StoreProduct p) {
    final d = profile.data;
    if (p.coins > 0) profile.progression.currency.earn(p.coins);
    d.unlockedWeapons.addAll(p.weaponIds);
    d.purchases.add(p.id);
    profile.commit();
  }
}
