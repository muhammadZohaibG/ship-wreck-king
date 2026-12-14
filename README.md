# Ship Wreck King

Offline pirate naval-combat game for Android (Flutter 3.47 + Flame 1.38), with English/Urdu voice and text and a full dockyard progression system. No account or internet needed. Ads are optional (never forced) and the Shop runs in test mode until real gateways are connected.

## Run
```
flutter pub get
flutter run                # device connected via USB debugging
flutter build apk --debug  # → build/app/outputs/flutter-apk/app-debug.apk
```
USB: enable Developer options → USB debugging on the phone, connect, accept the prompt, check `flutter devices`, then `flutter run` (or `adb install -r build/app/outputs/flutter-apk/app-debug.apk`).

## Test
```
flutter test                                  # unit + widget tests
flutter test integration_test -d <device-id>  # launch → menu → battle
```

## Layout
- `lib/models`, `lib/data` — immutable definitions (ships, weapons, enemies, regions, missions, Urdu dialogue)
- `lib/game` — Flame game: world, ships, AI state machine, pooled projectiles/particles, spawner, economy, missions, progression
- `lib/services` — save (versioned + backup), profile, audio, dialogue queue
- `lib/screens`, `lib/widgets` — Flutter UI; `lib/art` — procedural artwork
- `tool/generate_audio.py` — synthesises all bundled audio

Missing assets (Urdu voice recordings) are listed in `docs/ASSET_MANIFEST.md`.

Created by Muhammad Zohaib.

## Factions and the open sea

Each region has faction waters (`WorldMap.territories`): the allied Harbour Guard around the port, the Crimson Fleet (fire shot) and the Black Tide (chain shot) gangs, a dreadnought lair, plus lone rogues roaming anywhere. Ships pick the nearest hostile ship as their target (`factionsHostile` in `lib/data/factions_data.dart`), so they fight each other as well as the player. A cannonball hits the first ship it touches, friend or foe; an ally hit three times by the same ship turns on it. Every sunk ship leaves floating wreck treasure, saved per region until collected.

## Story mode

The game opens with a painted prologue (`kPrologue` in `lib/data/story_data.dart`) right after the captain enters a name, then tells eight chapters, one per ocean, as the missions are played. Each story part (`kStoryBeats`) fires when a mission is reached or finished and can end with the next task. Played parts are saved in the save's flags, and the Story book (main menu) lists every chapter with its tasks and lets finished parts be read again. Scenes are drawn in `lib/art/story_scene_painter.dart`. Settings › Gameplay › Story scenes turns the automatic scenes off.

## Ads and payments (test mode)

Both run through mock gateways today:

- Ads: `lib/services/monetization/ad_service.dart`. `AdGateway` has two calls, `isAvailable` and `show`. To go live, write an adapter for your ad SDK (for example AdMob rewarded ads) and pass it as `adGateway:` in `Services.create`. The game only grants a reward when `show` returns `AdResult.rewarded`, and it checks availability before every offer. Placements: revive, double loot, free coins (every 5 minutes), free repair, and 30% off an upgrade. There is a daily limit of 20.
- Store: `lib/services/monetization/store_service.dart`. `StoreGateway.purchase` must return `success` only once the payment is confirmed. Write an adapter (for example Google Play Billing via `in_app_purchase`) and pass it as `storeGateway:`. Product ids and prices are in `kStoreProducts`; a real store should report localised prices.
- Settings › Ads & Shop has "Show optional ad offers", plus test switches to simulate "no ad available" and failed payments.

## Legends of the Deep (missions 70-100)

After the crown: castles on the coasts that fire cannons, sharks, the Ember
Dragon of the volcano, enemy captains who surrender and can be taken
prisoner, and prison ships to break open. Ships, cannons and upgrades cost
about six times more, and enemies keep growing in health and damage with
every mission completed.
