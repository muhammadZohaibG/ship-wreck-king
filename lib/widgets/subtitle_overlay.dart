import 'package:flutter/material.dart';

import '../art/palette.dart';
import '../data/dialogue_data.dart';
import '../services/dialogue_manager.dart';
import '../services/localization.dart';
import 'game_text.dart';

/// Shows the line currently spoken by the [DialogueManager] as an Urdu
/// subtitle with the speaker's name. Tapping skips the line.
class SubtitleOverlay extends StatelessWidget {
  const SubtitleOverlay({
    super.key,
    required this.dialogue,
    this.compact = false,
  });

  final DialogueManager dialogue;
  final bool compact;

  static Color speakerColor(Speaker s) => switch (s) {
    Speaker.captainRed => const Color(0xFFFF8A65),
    Speaker.captainRival => const Color(0xFFCE93D8),
    Speaker.firstMate => Palette.turquoise,
    Speaker.enemy => const Color(0xFFEF5350),
    Speaker.boss => const Color(0xFFFF5252),
    Speaker.dockmaster => Palette.gold,
  };

  static IconData speakerIcon(Speaker s) => switch (s) {
    Speaker.dockmaster => Icons.anchor,
    Speaker.enemy || Speaker.boss => Icons.dangerous,
    _ => Icons.sailing,
  };

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ActiveLine?>(
      valueListenable: dialogue.current,
      builder: (context, active, _) {
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          transitionBuilder: (c, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0, 0.3),
                end: Offset.zero,
              ).animate(a),
              child: c,
            ),
          ),
          child: active == null
              ? const SizedBox.shrink()
              : GestureDetector(
                  key: ValueKey(active.line.id),
                  onTap: dialogue.skip,
                  child: _bubble(active),
                ),
        );
      },
    );
  }

  Widget _bubble(ActiveLine active) {
    final color = speakerColor(active.line.speaker);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: EdgeInsets.fromLTRB(12, compact ? 4 : 6, 12, compact ? 6 : 10),
      decoration: BoxDecoration(
        color: const Color(0xE6101A26),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.85), width: 2),
        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 8)],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: compact ? 15 : 19,
            backgroundColor: color.withValues(alpha: 0.25),
            child: Icon(
              speakerIcon(active.line.speaker),
              color: color,
              size: compact ? 17 : 21,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    if (active.hasVoice)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 4),
                        child: Icon(Icons.volume_up, size: 14, color: color),
                      ),
                    Flexible(
                      child: GameText(
                        kSpeakerNames[active.line.speaker]!,
                        size: compact ? 11 : 12,
                        color: color,
                        weight: FontWeight.w800,
                        maxLines: 1,
                      ),
                    ),
                  ],
                ),
                GameText(
                  // Subtitles follow the text language, not the voice.
                  active.line.subtitleFor(L.isUrdu, dialogue.captainName()),
                  size: compact ? 15 : 17,
                  display: true,
                  color: Colors.white,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
