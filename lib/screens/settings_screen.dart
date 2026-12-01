import 'package:flutter/material.dart';

import '../art/palette.dart';
import '../data/dialogue_data.dart';
import '../models/player_save_data.dart';
import '../services/audio_manager.dart';
import '../services/localization.dart';
import '../services/services.dart';
import '../widgets/game_button.dart';
import '../widgets/screen_frame.dart';
import '../widgets/toast.dart';
import '../widgets/game_text.dart';
import '../widgets/wood_panel.dart';
import '../widgets/ui/game_style.dart';
import 'name_entry_screen.dart';
import '../widgets/coach/coach_tour.dart';

/// Audio, gameplay and data settings, saved locally.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  void _change(void Function(GameSettings s) edit) {
    final s = Services.instance;
    edit(s.profile.settings);
    s.audio.applySettings(s.profile.settings);
    s.profile.commit();
  }

  Future<void> _reset(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF2A1010),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Palette.danger),
        ),
        title: const GameText('Warning!', size: 22, color: Palette.danger),
        content: const GameText(
          'Do you really want to erase all progress? Coins, ships, cannons and missions will be lost. This cannot be undone.',
          size: 16,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const GameText('Cancel', size: 16),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const GameText(
              'Yes, erase everything',
              size: 16,
              color: Palette.danger,
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await Services.instance.profile.resetProgress();
    if (context.mounted) {
      showToast(context, 'New game started! Your starter ship is ready.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = Services.instance.profile;
    return CoachOnFirstVisit(
      id: 'settings',
      steps: [
        CoachStep(
          'Change your name here; the crew will call you by it. You can also replay this tour any time.',
          target: _kName,
        ),
        CoachStep(
          'Choose English or Urdu, separately for text and for voices.',
          target: _kLang,
        ),
      ],
      child: ScreenFrame(
        title: 'Settings',
        showSubtitles: true,
        child: ListenableBuilder(
          listenable: profile,
          builder: (context, _) {
            final st = profile.settings;
            return ListView(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 70),
              children: [
                WoodPanel(
                  key: _kName,
                  title: 'Your Name',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.person, color: GameColors.cyan),
                          const SizedBox(width: 10),
                          Expanded(
                            child: GameText(
                              profile.data.captainName.isEmpty
                                  ? 'Not set'
                                  : profile.data.captainName,
                              size: 20,
                              display: true,
                              color: GameColors.goldLight,
                            ),
                          ),
                          GameButton(
                            label: 'Change',
                            icon: Icons.edit,
                            height: 44,
                            fontSize: 15,
                            expand: false,
                            onPressed: () => editCaptainName(context),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      GameButton(
                        label: 'Replay tutorial',
                        icon: Icons.school,
                        height: 46,
                        fontSize: 15,
                        onPressed: () async {
                          await CoachTour.replay();
                          if (context.mounted) {
                            showToast(
                              context,
                              'The pirate will guide you again on every screen.',
                            );
                          }
                        },
                      ),
                      _switch(
                        'Say my name in voice lines (phone voice)',
                        st.speakName,
                        (v) => _change((s) => s.speakName = v),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                WoodPanel(
                  key: _kLang,
                  title: 'Language',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _Label(Icons.translate, 'Text language'),
                      _choice<String>(
                        selected: st.textLanguage,
                        options: const {'en': 'English', 'ur': 'Urdu'},
                        onChanged: (v) {
                          _change((s) => s.textLanguage = v);
                          L.language.value = v;
                        },
                      ),
                      const SizedBox(height: 10),
                      const _Label(Icons.record_voice_over, 'Voice language'),
                      _choice<String>(
                        selected: st.voiceLanguage,
                        options: const {'ur': 'Urdu', 'en': 'English'},
                        onChanged: (v) {
                          _change((s) => s.voiceLanguage = v);
                          Services.instance.dialogue.clear();
                          Services.instance.dialogue.say(
                            DialogueEvent.enemySpotted,
                            ignoreCooldown: true,
                          );
                        },
                      ),
                      const SizedBox(height: 6),
                      _VoiceStatus(lang: st.voiceLanguage),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                WoodPanel(
                  title: 'Audio',
                  child: Column(
                    children: [
                      _slider(
                        'Master volume',
                        st.masterVolume,
                        (v) => _change((s) => s.masterVolume = v),
                      ),
                      _slider(
                        'Music',
                        st.musicVolume,
                        (v) => _change((s) => s.musicVolume = v),
                      ),
                      _slider(
                        'Sound effects',
                        st.sfxVolume,
                        (v) => _change((s) => s.sfxVolume = v),
                        onEnd: () =>
                            Services.instance.audio.playSfx(Sfx.cannonFire),
                      ),
                      _slider(
                        'Voice volume',
                        st.voiceVolume,
                        (v) => _change((s) => s.voiceVolume = v),
                      ),
                      _switch(
                        'Mute all',
                        st.muteAll,
                        (v) => _change((s) => s.muteAll = v),
                      ),
                      _switch(
                        'Music on',
                        st.musicEnabled,
                        (v) => _change((s) => s.musicEnabled = v),
                      ),
                      _switch(
                        'Voice on',
                        st.voiceEnabled,
                        (v) => _change((s) => s.voiceEnabled = v),
                      ),
                      const SizedBox(height: 4),
                      GameButton(
                        label: 'Test voice line',
                        icon: Icons.record_voice_over,
                        height: 44,
                        fontSize: 15,
                        onPressed: () => Services.instance.dialogue.say(
                          DialogueEvent.enemySpotted,
                          ignoreCooldown: true,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                WoodPanel(
                  title: 'Gameplay',
                  child: Column(
                    children: [
                      _switch(
                        'Auto-fire (cannons shoot at ships in their direction)',
                        st.autoFire,
                        (v) => _change((s) => s.autoFire = v),
                      ),
                      _switch(
                        'Smart fire (only cannons facing an enemy)',
                        st.aimAssist,
                        (v) => _change((s) => s.aimAssist = v),
                      ),
                      _switch(
                        'Story scenes (tell the story as you play)',
                        st.storyScenes,
                        (v) => _change((s) => s.storyScenes = v),
                      ),
                      _switch('Vibration', st.vibration, (v) {
                        _change((s) => s.vibration = v);
                        if (v) Services.instance.vibrate(heavy: true);
                      }),
                      const SizedBox(height: 6),
                      const Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: GameText('Graphics quality', size: 15),
                      ),
                      const SizedBox(height: 4),
                      _choice<int>(
                        selected: st.graphicsQuality,
                        options: const {2: 'High', 1: 'Medium', 0: 'Low'},
                        onChanged: (v) => _change((s) => s.graphicsQuality = v),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                WoodPanel(
                  title: 'Ads & Shop',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const GameText(
                        'Ads are always optional. Watch one only if you want a bonus: revive, double loot, free coins, a free repair or a cheaper upgrade.',
                        size: 13,
                        color: Colors.white70,
                      ),
                      _switch(
                        'Show optional ad offers',
                        st.adOffers,
                        (v) => _change((s) => s.adOffers = v),
                      ),
                      const SizedBox(height: 6),
                      GameText(
                        'Test mode: ${Services.instance.ads.gateway.name}, ${Services.instance.store.gateway.name}',
                        size: 13,
                        color: const Color(0xFFFFE082),
                      ),
                      _switch(
                        'Mock: ads available',
                        st.mockAdsAvailable,
                        (v) => _change((s) => s.mockAdsAvailable = v),
                      ),
                      _switch(
                        'Mock: purchases succeed',
                        st.mockPurchasesSucceed,
                        (v) => _change((s) => s.mockPurchasesSucceed = v),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                WoodPanel(
                  title: 'Data',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const GameText(
                        'Your progress is saved on this phone only. No account or internet needed.',
                        size: 13,
                        color: Colors.white70,
                      ),
                      const SizedBox(height: 8),
                      GameButton(
                        label: 'Reset Progress',
                        icon: Icons.delete_forever,
                        tone: ButtonTone.red,
                        height: 50,
                        fontSize: 16,
                        onPressed: () => _reset(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                GameButton(
                  label: 'Back',
                  icon: Icons.arrow_forward,
                  tone: ButtonTone.gold,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _slider(
    String label,
    double value,
    ValueChanged<double> onChanged, {
    VoidCallback? onEnd,
  }) {
    return Row(
      children: [
        SizedBox(width: 120, child: GameText(label, size: 14)),
        Expanded(
          child: Slider(
            value: value,
            onChanged: onChanged,
            onChangeEnd: onEnd == null ? null : (_) => onEnd(),
          ),
        ),
        SizedBox(
          width: 36,
          child: Text(
            '${(value * 100).round()}',
            style: const TextStyle(color: Palette.parchment),
          ),
        ),
      ],
    );
  }

  Widget _switch(String label, bool value, ValueChanged<bool> onChanged) {
    return Row(
      children: [
        Expanded(child: GameText(label, size: 15)),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }

  Widget _choice<T>({
    required T selected,
    required Map<T, String> options,
    required ValueChanged<T> onChanged,
  }) {
    return Row(
      children: [
        for (final e in options.entries)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: GameButton(
                label: e.value,
                height: 42,
                fontSize: 15,
                tone: e.key == selected ? ButtonTone.gold : ButtonTone.wood,
                onPressed: () => onChanged(e.key),
              ),
            ),
          ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        Icon(icon, color: Palette.turquoise, size: 20),
        const SizedBox(width: 8),
        Expanded(child: GameText(text, size: 15)),
      ],
    ),
  );
}

/// Explains where the chosen voice language's audio comes from.
class _VoiceStatus extends StatelessWidget {
  const _VoiceStatus({required this.lang});

  final String lang;

  @override
  Widget build(BuildContext context) {
    final s = Services.instance;
    final recorded = allDialogueLines.any(
      (l) => s.audio.hasAsset(l.voiceAsset(lang)),
    );
    final String text;
    final Color color;
    if (recorded) {
      text = 'Voice source: recording';
      color = Palette.health;
    } else if (s.voice.canSpeak(lang)) {
      text = 'Voice source: phone text-to-speech';
      color = Palette.turquoise;
    } else {
      text = 'This voice language is not installed on this phone. Subtitles will be shown instead. Install it in Android Settings › Text-to-speech.';
      color = const Color(0xFFFFAB91);
    }
    return GameText(text, size: 12, color: color);
  }
}

final GlobalKey _kName = GlobalKey(), _kLang = GlobalKey();
