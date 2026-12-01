import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/app_theme.dart';
import '../app/game_routes.dart';
import '../art/palette.dart';
import '../data/missions_data.dart';
import '../game/progression/progression_manager.dart';
import '../services/audio_manager.dart';
import '../services/services.dart';
import '../data/ships_data.dart';
import '../models/mission_definition.dart';
import '../widgets/coach/coach_tour.dart';
import '../widgets/game_text.dart';
import '../widgets/home/home_components.dart';
import '../widgets/home/home_logo.dart';
import '../widgets/home/home_sea_background.dart';
import '../widgets/ui/game_style.dart';
import 'dockyard_screen.dart';
import 'missions_screen.dart';
import 'gameplay_screen.dart';
import '../data/regions_data.dart';
import 'settings_screen.dart';
import 'shop_screen.dart';
import 'story_screen.dart';
import '../data/story_data.dart';
import '../services/story_service.dart';
import 'ship_collection_screen.dart';
import 'treasure_screen.dart';

class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({super.key});

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen>
    with SingleTickerProviderStateMixin {
  Services get _s => Services.instance;

  /// Entrance: the logo settles in, then the menu rises.
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();

  @override
  void initState() {
    super.initState();
    _menuAudio();
    WidgetsBinding.instance.addPostFrameCallback((_) => _firstVisit());
  }

  // Targets the pirate points at during the first-visit tour.
  final _kCoins = GlobalKey(), _kLevel = GlobalKey(), _kShip = GlobalKey();
  final _kStart = GlobalKey(), _kFleet = GlobalKey(), _kDock = GlobalKey();
  final _kTreasure = GlobalKey(), _kMissions = GlobalKey();
  final _kShop = GlobalKey(), _kSettings = GlobalKey();

  /// A captain who has never heard how it all began hears it first, then
  /// the quartermaster shows the menu.
  Future<void> _firstVisit() async {
    if (StoryService.enabled && !StoryService.prologueSeen()) {
      await playPrologue(context);
      if (!mounted) return;
    }
    _tour();
  }

  void _tour() => CoachTour.maybeRun(context, 'home', [
    const CoachStep(
      'Welcome aboard, Captain! I\'m your quartermaster. Let me show you around the ship.',
    ),
    CoachStep(
      'These are your gold coins. Sink pirates and collect treasure to earn more. Tap the plus to visit the shop.',
      target: _kCoins,
    ),
    CoachStep(
      'Your captain level. Every battle earns experience; higher levels unlock better ships and cannons.',
      target: _kLevel,
    ),
    CoachStep(
      'Your ship\'s health, how many enemies you\'ve sunk, and your current mission.',
      target: _kShip,
    ),
    CoachStep(
      'When you\'re ready for battle, press Start Game and pick a sea to sail.',
      target: _kStart,
    ),
    CoachStep(
      'Your fleet! See every ship from the top and the side, and buy new ones.',
      target: _kFleet,
    ),
    CoachStep(
      'The Dockyard: repair your hull and upgrade armour, speed and cannons.',
      target: _kDock,
    ),
    CoachStep(
      'Trophies: claim gold rewards for your achievements here.',
      target: _kTreasure,
    ),
    CoachStep(
      'All your missions, with a hint for each one.',
      target: _kMissions,
    ),
    CoachStep(
      'The shop: coin packs and free coins for watching an optional ad.',
      target: _kShop,
    ),
    CoachStep(
      'Sound, language, your name and controls live in Settings. Now, set sail, Captain!',
      target: _kSettings,
    ),
  ]);

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  void _menuAudio() {
    _s.audio.playMusic(MusicTrack.menu);
    _s.audio.playAmbience(Ambience.ocean);
  }

  Future<void> _open(Widget page) async {
    await context.pushGame(page);
    if (mounted) _menuAudio();
  }

  /// Sets sail in the sea the captain was last in. Other seas are reached
  /// by sailing through the cloud gates at the edges of the sea, not by
  /// choosing them from a list.
  Future<void> _startGame() async {
    final prog = _s.profile.progression;
    var id = _s.profile.data.currentRegionId;
    if (!isKnownRegion(id) || !prog.isRegionUnlocked(id)) {
      id = kRegions.first.id;
    }
    final hp = prog.activeHealth, max = prog.activeStats.maxHealth;
    if (hp < max * 0.5) {
      // 1 = to the Dockyard, 2 = sail anyway.
      final pick = await showDialog<int>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: const Color(0xFF0C2638),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0x8016C8E5)),
          ),
          content: const GameText(
            'Your ship is badly damaged! Repair it at the Dockyard before you sail?',
            size: 17,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, 2),
              child: const GameText('Sail anyway', size: 16),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, 1),
              child: const GameText('Dockyard', size: 16, color: Palette.gold),
            ),
          ],
        ),
      );
      if (!mounted || pick == null) return;
      if (pick == 1) {
        await _open(const DockyardScreen());
        return;
      }
    }
    _s.profile.transact((p) => p.selectRegion(id));
    await _open(GameplayScreen(regionId: id));
  }

  Future<void> _exit() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF0C2638),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0x8016C8E5)),
        ),
        content: const GameText(
          'Do you really want to exit? Your progress is saved.',
          size: 17,
        ),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.pop(c, false),
            icon: const Icon(Icons.close, size: 18, color: Colors.white),
            label: const GameText('No', size: 16),
          ),
          TextButton.icon(
            onPressed: () => Navigator.pop(c, true),
            icon: const Icon(Icons.logout, size: 18, color: Palette.gold),
            label: const GameText('Yes, Exit', size: 16, color: Palette.gold),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _s.profile.save();
    await SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final profile = _s.profile;
    final logoIn = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0, 0.6, curve: Curves.easeOutBack),
    );
    final menuIn = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.25, 1, curve: Curves.easeOutCubic),
    );
    // System back on the main menu asks before leaving the game.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exit();
      },
      child: Scaffold(
        backgroundColor: GameColors.navy,
        body: HomeSeaBackground(
          child: SafeArea(
            child: ListenableBuilder(
              listenable: profile,
              builder: (context, _) => LayoutBuilder(
                builder: (context, c) {
                  final data = profile.data;
                  final missions = profile.missions;
                  final mission = missions.currentMission;
                  final width = math.min(c.maxWidth, 520.0);
                  // Logo takes about a fifth to a quarter of the height,
                  // limited by the width on narrow phones.
                  final logoH = math.min(
                    (c.maxHeight * 0.20).clamp(130.0, 220.0),
                    (width - GameStyle.gutter * 2) / 1.35,
                  );
                  // Open water at the bottom for the sailing galleon.
                  final shipRoom = (c.maxHeight * 0.13).clamp(24.0, 140.0);
                  final need = ProgressionManager.xpToNext(data.level);
                  return SingleChildScrollView(
                    child: Center(
                      child: SizedBox(
                        width: width,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: GameStyle.gutter,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment:
                                          AlignmentDirectional.centerStart,
                                      key: _kCoins,
                                      child: CurrencyCapsule(
                                        coins: data.coins,
                                        onAdd: () => _open(const ShopScreen()),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: AlignmentDirectional.centerEnd,
                                      key: _kLevel,
                                      child: CaptainCapsule(
                                        level: data.level,
                                        name: data.captainName,
                                        progress: need == 0
                                            ? 0
                                            : data.xp / need,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              FadeTransition(
                                opacity: logoIn,
                                child: ScaleTransition(
                                  scale: Tween(
                                    begin: 0.9,
                                    end: 1.0,
                                  ).animate(logoIn),
                                  child: Center(
                                    child: HomeLogo(
                                      height: logoH * 0.55,
                                      mascot: false,
                                    ),
                                  ),
                                ),
                              ),
                              if (data.flags['king'] == true)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: HomeText(
                                    'King of the Sea',
                                    align: TextAlign.center,
                                    style: GameStyle.label(
                                      17,
                                      color: GameColors.gold,
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 10),
                              FadeTransition(
                                opacity: menuIn,
                                child: SlideTransition(
                                  position: Tween(
                                    begin: const Offset(0, 0.06),
                                    end: Offset.zero,
                                  ).animate(menuIn),
                                  child: _menu(context, mission),
                                ),
                              ),
                              const SizedBox(height: 14),
                              HomeText(
                                'OFFLINE • ADS OPTIONAL',
                                align: TextAlign.center,
                                style: GameStyle.body(11)
                                    .copyWith(letterSpacing: 1.6),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Created by Zohaib',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: Fonts.pirate,
                                  color: GameColors.goldLight,
                                  fontSize: 18,
                                  letterSpacing: 0.6,
                                  shadows: [
                                    Shadow(color: Colors.black, blurRadius: 4),
                                  ],
                                ),
                              ),
                              SizedBox(height: shipRoom),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _menu(BuildContext context, MissionDefinition? mission) {
    final profile = _s.profile;
    final data = profile.data;
    final prog = profile.progression;
    final missions = profile.missions;
    Widget pair(Widget a, Widget b) => Row(
      children: [
        Expanded(child: a),
        const SizedBox(width: 12),
        Expanded(child: b),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PlayerProgressCard(
          key: _kShip,
          shipName: prog.activeShip.name,
          health: prog.activeHealth,
          maxHealth: prog.activeStats.maxHealth,
          sunk: data.totalKills,
          objective: mission?.title,
          objectiveProgress: mission == null ? 0 : missions.progressOf(mission),
          objectiveTarget: mission?.target ?? 1,
          missionsDone: missions.completedCount,
          missionsTotal: kMissions.length,
        ),
        const SizedBox(height: 14),
        PrimaryActionButton(
          key: _kStart,
          label: 'Start Game',
          onTap: () {
            _s.click();
            _startGame();
          },
        ),
        const SizedBox(height: 14),
        MenuCard(
          label: 'Story',
          subtitle:
              'Chapter ${kChapters.indexOf(StoryService.currentChapter(missions.currentMission)) + 1}: ${StoryService.currentChapter(missions.currentMission).title}',
          icon: Icons.menu_book_rounded,
          accent: GameColors.goldLight,
          onTap: () => _go(const StoryScreen()),
        ),
        const SizedBox(height: 12),
        pair(
          MenuCard(
            key: _kFleet,
            label: 'Ship Collection',
            subtitle: '${data.ownedShips.length}/${kShips.length} ships',
            icon: Icons.directions_boat_filled,
            accent: GameColors.cyan,
            onTap: () => _go(const ShipCollectionScreen()),
          ),
          MenuCard(
            key: _kDock,
            label: 'Dockyard',
            subtitle: 'Upgrade & repair',
            icon: Icons.anchor,
            accent: GameColors.teal,
            onTap: () => _go(const DockyardScreen()),
          ),
        ),
        const SizedBox(height: 12),
        pair(
          MenuCard(
            key: _kTreasure,
            label: 'Treasure',
            subtitle: 'Trophies & loot',
            icon: Icons.diamond,
            accent: GameColors.gold,
            onTap: () => _go(const TreasureScreen()),
          ),
          MenuCard(
            key: _kMissions,
            label: 'Missions',
            subtitle: '${missions.completedCount}/${kMissions.length} complete',
            icon: Icons.explore,
            accent: const Color(0xFF5B9DFF),
            onTap: () => _go(const MissionsScreen()),
          ),
        ),
        const SizedBox(height: 12),
        pair(
          MenuCard(
            key: _kShop,
            label: 'Shop',
            subtitle: 'Coins & packs',
            icon: Icons.storefront,
            accent: GameColors.emerald,
            onTap: () => _go(const ShopScreen()),
          ),
          MenuCard(
            key: _kSettings,
            label: 'Settings',
            subtitle: 'Sound & language',
            icon: Icons.settings,
            accent: GameColors.muted,
            onTap: () => _go(const SettingsScreen()),
          ),
        ),
        const SizedBox(height: 12),
        ExitButton(
          onTap: () {
            _s.click();
            _exit();
          },
        ),
      ],
    );
  }

  void _go(Widget page) {
    _s.click();
    _open(page);
  }
}
