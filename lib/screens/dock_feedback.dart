import 'package:flutter/material.dart';

import '../data/dialogue_data.dart';
import '../game/missions/mission_manager.dart';
import '../game/progression/progression_manager.dart';
import '../services/audio_manager.dart';
import '../services/services.dart';
import '../widgets/toast.dart';

/// Shared sound / dialogue / toast feedback for dockyard transactions.
class DockFeedback {
  static void report(
    BuildContext context,
    TxResult r, {
    required String successText,
    DialogueEvent? successLine,
    Sfx successSfx = Sfx.upgrade,
    List<MissionCompletion> completions = const [],
  }) {
    final s = Services.instance;
    if (r == TxResult.success) {
      s.audio.playSfx(successSfx);
      if (successLine != null) s.dialogue.say(successLine);
      showToast(context, successText);
    } else {
      if (r == TxResult.insufficientFunds) {
        s.dialogue.say(DialogueEvent.dockyardNoCoins);
      }
      s.audio.playSfx(Sfx.warning, volume: 0.5);
      showToast(context, kTxMessages[r]!, good: false);
    }
    if (completions.isNotEmpty) {
      s.audio.playSfx(Sfx.victory);
      s.dialogue.say(DialogueEvent.missionComplete);
      final names = completions
          .map((c) => '${c.mission.title} (+${c.coins})')
          .join(', ');
      Future.delayed(const Duration(milliseconds: 1900), () {
        if (context.mounted) showToast(context, 'Mission complete: $names');
      });
    }
    final regions = s.profile.pendingRegionUnlocks;
    if (regions.isNotEmpty) {
      final names = regions.map((r) => r.name).join(', ');
      regions.clear();
      s.dialogue.say(DialogueEvent.regionUnlocked);
      Future.delayed(const Duration(milliseconds: 3800), () {
        if (context.mounted) showToast(context, 'New region unlocked: $names');
      });
    }
  }
}
