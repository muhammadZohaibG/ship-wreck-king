import 'package:flutter/material.dart';

import '../art/palette.dart';
import '../models/mission_definition.dart';
import 'game_button.dart';
import 'game_text.dart';

/// Pop-up explaining what to do for a mission.
Future<void> showMissionHint(BuildContext context, MissionDefinition m) {
  return showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: const Color(0xFF0C2638),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0x8016C8E5), width: 1.2),
      ),
      title: Row(
        children: [
          const Icon(Icons.lightbulb, color: Palette.gold),
          const SizedBox(width: 8),
          Expanded(
            child: GameText(
              m.title,
              size: 19,
              color: Palette.gold,
              weight: FontWeight.w800,
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GameText(m.description, size: 14, color: Colors.white70),
          const SizedBox(height: 10),
          const GameText(
            'How to do it',
            size: 14,
            color: Palette.turquoise,
            weight: FontWeight.w800,
          ),
          GameText(m.hint, size: 15),
        ],
      ),
      actions: [
        GameButton(
          label: 'Got it',
          icon: Icons.check,
          height: 42,
          fontSize: 15,
          expand: false,
          tone: ButtonTone.gold,
          onPressed: () => Navigator.pop(c),
        ),
      ],
    ),
  );
}
