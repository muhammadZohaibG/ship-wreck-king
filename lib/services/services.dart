import 'package:flutter/services.dart';

import 'audio_manager.dart';
import 'dialogue_manager.dart';
import 'monetization/ad_service.dart';
import 'monetization/store_service.dart';
import 'profile_service.dart';
import 'save_service.dart';
import 'voice_service.dart';

/// Application-wide singletons, created once in `main` and initialised by
/// the loading screen.
class Services {
  Services({
    required this.profile,
    required this.audio,
    required this.dialogue,
    required this.voice,
    required this.ads,
    required this.store,
  });

  factory Services.create({
    SaveStorage? storage,
    bool autoTickDialogue = true,
    AdGateway? adGateway,
    StoreGateway? storeGateway,
  }) {
    final audio = AudioManager();
    final voice = VoiceService();
    final profile = ProfileService(
      SaveService(storage ?? SharedPrefsStorage()),
    );
    return Services(
      profile: profile,
      audio: audio,
      voice: voice,
      // Mock gateways until real ad and payment providers are connected.
      ads: AdService(
        gateway:
            adGateway ??
            MockAdGateway(enabled: () => profile.settings.mockAdsAvailable),
        profile: profile,
        audio: audio,
      ),
      store: StoreService(
        gateway:
            storeGateway ??
            MockStoreGateway(
              succeed: () => profile.settings.mockPurchasesSucceed,
            ),
        profile: profile,
      ),
      dialogue: DialogueManager(
        audio: audio,
        voice: voice,
        voiceLanguage: () => profile.settings.voiceLanguage,
        captainName: () => profile.data.captainName,
        speakName: () => profile.settings.speakName,
        autoTick: autoTickDialogue,
      ),
    );
  }

  static late Services instance;

  final ProfileService profile;
  final AudioManager audio;
  final DialogueManager dialogue;
  final VoiceService voice;

  /// Optional rewarded ads.
  final AdService ads;

  /// Shop purchases.
  final StoreService store;

  DateTime _lastHaptic = DateTime(2000);

  /// Haptic feedback that respects the vibration setting and never throws on
  /// devices without a vibrator.
  void vibrate({bool heavy = false}) {
    if (!profile.settings.vibration) return;
    final now = DateTime.now();
    if (now.difference(_lastHaptic).inMilliseconds < 120) return;
    _lastHaptic = now;
    try {
      heavy ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact();
    } catch (_) {}
  }

  void click() => audio.playSfx(Sfx.button, volume: 0.7);
}
