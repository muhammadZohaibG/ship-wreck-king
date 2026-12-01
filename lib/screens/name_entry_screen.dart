import 'package:flutter/material.dart';

import '../app/game_routes.dart';
import '../services/captain_name.dart';
import '../services/services.dart';
import '../widgets/game_button.dart';
import '../widgets/game_text.dart';
import '../art/pirate_mascot_painter.dart';
import '../widgets/mascot_says.dart';
import '../widgets/ui/game_background.dart';
import '../widgets/ui/game_style.dart';
import '../services/story_service.dart';
import 'main_menu_screen.dart';
import 'story_screen.dart';
import 'tutorial_screen.dart';

/// Asked once, on first launch: what the crew should call the player.
/// The name replaces "Captain" in subtitles and spoken lines.
class NameEntryScreen extends StatefulWidget {
  const NameEntryScreen({super.key, this.next});

  /// Screen to open afterwards (the main menu by default).
  final Widget Function()? next;

  @override
  State<NameEntryScreen> createState() => _NameEntryScreenState();
}

class _NameEntryScreenState extends State<NameEntryScreen> {
  final TextEditingController _c = TextEditingController();

  bool get _valid => CaptainName.isValid(_c.text);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_valid) return;
    final s = Services.instance;
    s.profile.data.captainName = CaptainName.clean(_c.text);
    s.profile.commit();
    FocusScope.of(context).unfocus();
    // The story begins as soon as the crew knows who the captain is.
    if (StoryService.enabled && !StoryService.prologueSeen()) {
      await playPrologue(context);
      if (!mounted) return;
    }
    // New players are asked whether they want the tutorial.
    if (s.profile.data.flags[kTutorialFlag] != true) {
      context.replaceGame(TutorialOfferScreen(next: widget.next));
      return;
    }
    context.replaceGame(widget.next?.call() ?? const MainMenuScreen());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GameColors.navy,
      body: GameBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const MascotSays(
                      text: 'Ahoy there! Before we set sail, tell me: what should the crew call ye?',
                      gesture: MascotGesture.point,
                      size: 170,
                    ),
                    const SizedBox(height: 22),
                    TextField(
                      controller: _c,
                      autofocus: true,
                      maxLength: CaptainName.maxLength,
                      textCapitalization: TextCapitalization.words,
                      textAlign: TextAlign.center,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _save(),
                      style: const TextStyle(
                        fontFamily: 'Lilita',
                        fontSize: 26,
                        color: GameColors.white,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Your name',
                        hintStyle: const TextStyle(color: Color(0x66A9C1D1)),
                        counterStyle: const TextStyle(color: GameColors.muted),
                        filled: true,
                        fillColor: GameColors.surface,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 16,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: GameColors.cyan.withValues(alpha: 0.4),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: const BorderSide(
                            color: GameColors.gold,
                            width: 1.6,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    GameButton(
                      label: 'Set Sail',
                      icon: Icons.sailing,
                      tone: ButtonTone.gold,
                      enabled: _valid,
                      onPressed: _valid ? _save : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lets the player change their name later (from Settings).
Future<void> editCaptainName(BuildContext context) async {
  final s = Services.instance;
  final c = TextEditingController(text: s.profile.data.captainName);
  final name = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const GameText('Your name', size: 20, color: GameColors.goldLight),
      content: TextField(
        controller: c,
        autofocus: true,
        maxLength: CaptainName.maxLength,
        textCapitalization: TextCapitalization.words,
        style: const TextStyle(color: GameColors.white, fontSize: 18),
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const GameText('Cancel', size: 15, color: GameColors.muted),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, c.text),
          child: const GameText('Save', size: 15, color: GameColors.gold),
        ),
      ],
    ),
  );
  c.dispose();
  if (name == null || !CaptainName.isValid(name)) return;
  s.profile.data.captainName = CaptainName.clean(name);
  await s.profile.commit();
}
