import 'package:flutter/material.dart';

import '../app/game_routes.dart';
import '../art/pirate_mascot_painter.dart';
import '../services/captain_name.dart';
import '../services/services.dart';
import '../widgets/game_button.dart';
import '../widgets/coach/coach_tour.dart';
import '../widgets/mascot_says.dart';
import '../widgets/ui/game_background.dart';
import '../widgets/ui/game_style.dart';
import 'main_menu_screen.dart';

/// Save flag set once the player has been offered the tutorial.
const String kTutorialFlag = 'tutorial_offered';

/// Asked once for a new player: are you new, or do you already know how to
/// play? New players get the guided tour ([CoachTour]).
class TutorialOfferScreen extends StatelessWidget {
  const TutorialOfferScreen({super.key, this.next});

  final Widget Function()? next;

  void _done(BuildContext context, {required bool showTutorial}) {
    final s = Services.instance;
    s.profile.data.flags[kTutorialFlag] = true;
    // New players get the guided tour: on each screen the pirate points
    // at things and explains them, the first time they open it.
    s.profile.data.flags[kTourOnFlag] = showTutorial;
    s.profile.commit();
    context.replaceGame(next?.call() ?? const MainMenuScreen());
  }

  @override
  Widget build(BuildContext context) {
    final name = Services.instance.profile.data.captainName;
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
                    MascotSays(
                      text: CaptainName.apply(
                        'Ahoy, Captain! Is this your first voyage with the Ocean Outlaws?',
                        name,
                      ),
                      gesture: MascotGesture.wave,
                      size: 190,
                    ),
                    const SizedBox(height: 22),
                    GameButton(
                      label: 'I\'m new: show me how',
                      icon: Icons.school,
                      tone: ButtonTone.gold,
                      onPressed: () => _done(context, showTutorial: true),
                    ),
                    const SizedBox(height: 12),
                    GameButton(
                      label: 'I already know how to play',
                      icon: Icons.sailing,
                      height: 52,
                      fontSize: 16,
                      onPressed: () => _done(context, showTutorial: false),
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
