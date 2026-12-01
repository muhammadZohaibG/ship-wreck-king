import 'package:ship_wreck_king/services/monetization/ad_service.dart';
import 'package:ship_wreck_king/services/monetization/store_service.dart';
import 'package:ship_wreck_king/services/save_service.dart';
import 'package:ship_wreck_king/services/services.dart';

/// Installs in-memory services (no audio plugin, no real storage). The
/// mock ad network always has an ad, and ads last one second.
Future<Services> setUpServices({MemoryStorage? storage}) async {
  late final Services s;
  s = Services.create(
    storage: storage ?? MemoryStorage(),
    autoTickDialogue: false,
    adGateway: MockAdGateway(
      enabled: () => s.profile.settings.mockAdsAvailable,
      fillRate: 1,
      loadDelay: const Duration(milliseconds: 20),
      watchSeconds: 1,
    ),
    storeGateway: MockStoreGateway(
      succeed: () => s.profile.settings.mockPurchasesSucceed,
      delay: const Duration(milliseconds: 50),
    ),
  );
  Services.instance = s;
  await s.profile.load();
  // Tests that are not about the story run without its scenes.
  s.profile.settings.storyScenes = false;
  return s;
}

/// Removes every computer ship and stops respawns, so a test controls
/// exactly which ships are at sea.
void calmSea(dynamic game) {
  game.weather.stormsEnabled = false;
  game.weather.storms.clear();
  game.spawner.squads.clear();
  for (final n in [...game.npcs]) {
    n.removeFromParent();
  }
  game.npcs.clear();
}
