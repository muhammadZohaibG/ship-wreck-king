import 'dart:async';
import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../app/game_routes.dart';
import '../art/palette.dart';
import '../data/ocean_graph.dart';
import '../data/regions_data.dart';
import '../data/factions_data.dart';

import 'package:flutter/foundation.dart' show ValueListenable;

import '../game/game_hud_state.dart';
import '../game/mission_guide.dart' show GuideToast;
import '../game/world/treasure_component.dart';
import '../hud/modern_hud.dart';
import '../game/ship_wreck_game.dart';
import '../services/monetization/ad_service.dart';
import '../services/localization.dart';
import '../services/services.dart';
import '../services/story_service.dart';
import '../widgets/coach/coach_tour.dart';
import '../widgets/game_button.dart';
import '../widgets/monetization/ad_offer_button.dart';
import '../widgets/subtitle_overlay.dart';
import '../widgets/toast.dart';
import '../widgets/game_text.dart';
import '../widgets/wood_panel.dart';
import 'defeat_screen.dart';
import 'dockyard_screen.dart';
import 'story_screen.dart';
import 'victory_screen.dart';

/// Hosts one [ShipWreckGame] sortie plus its Flutter HUD and overlays.
class GameplayScreen extends StatefulWidget {
  const GameplayScreen({super.key, required this.regionId, this.arrivedBy});

  final String regionId;

  /// The edge of the sea the captain came in through, after sailing through
  /// a cloud gate.
  final Compass? arrivedBy;

  @override
  State<GameplayScreen> createState() => _GameplayScreenState();
}

class _GameplayScreenState extends State<GameplayScreen>
    with WidgetsBindingObserver {
  late final ShipWreckGame _game;
  Services get _s => Services.instance;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _game = ShipWreckGame(
      services: _s,
      region: regionById(widget.regionId),
      arrivedBy: widget.arrivedBy,
    );
    _game.hud.gateTravel.addListener(_onGate);
    _game.hud.missionTitle.addListener(_onMissionChanged);
    // Frosted panels cost a little each frame; skip them on low graphics.
    HudTheme.enableBlur = _s.profile.settings.graphicsQuality >= 1;
    _intro = _openingStory();
    _waitForBattle();
  }

  // ------------------------------------------------------------- story

  Future<void> _intro = Future.value();
  bool _storyBusy = false;

  /// The story part due when the sortie begins is told before anything else.
  Future<void> _openingStory() async {
    if (!StoryService.enabled) return;
    for (var i = 0; i < 60 && !_game.isReady; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    await _storyCheck();
  }

  /// A mission was finished (or begun): tell the next part of the story if
  /// one is due, once the "mission complete" banner has had its moment.
  void _onMissionChanged() {
    if (!StoryService.enabled || !_game.isReady) return;
    Future<void>.delayed(const Duration(milliseconds: 1600), () {
      if (mounted) _storyCheck();
    });
  }

  /// Tells every story part that is due, one after another, with the sea
  /// held still.
  Future<void> _storyCheck() async {
    if (_storyBusy || !mounted || _leaving || !_game.isReady) return;
    while (mounted && !_leaving && _game.hud.phase.value == GamePhase.playing) {
      final beat = StoryService.pending();
      if (beat == null) return;
      _storyBusy = true;
      _game.input.reset();
      _game.pauseEngine();
      await playBeat(context, beat);
      _storyBusy = false;
      if (!mounted || _leaving) return;
      if (_game.hud.phase.value == GamePhase.playing) _game.resumeEngine();
    }
  }

  /// The ship sailed through a cloud gate: carry on in the next ocean.
  void _onGate() {
    final g = _game.hud.gateTravel.value;
    if (g == null || !mounted) return;
    _leave(() {
      Services.instance.profile.transact((p) => p.selectRegion(g.toRegionId));
      context.replaceGame(
        GameplayScreen(regionId: g.toRegionId, arrivedBy: g.arrivalSide),
      );
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _game.pauseGame();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _game.hud.gateTravel.removeListener(_onGate);
    _game.hud.missionTitle.removeListener(_onMissionChanged);
    _game.persist();
    _game.hud.dispose();
    super.dispose();
  }

  // ------------------------------------------------------- guided tour

  final _kStick = GlobalKey(), _kFire = GlobalKey(), _kSpecial = GlobalKey();
  final _kMission = GlobalKey(), _kRadar = GlobalKey(), _kHealth = GlobalKey();

  /// The pirate explains the battle controls the first time, with the
  /// fight paused.
  Future<void> _waitForBattle() async {
    await _intro;
    if (!CoachTour.enabled || CoachTour.seen('battle')) return;
    for (var i = 0; i < 60 && !_game.isReady; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (!mounted || !_game.isReady) return;
    await CoachTour.maybeRun(
      context,
      'battle',
      [
        CoachStep(
          'This is your ship\'s wheel. Drag it to steer; push further to sail faster.',
          target: _kStick,
        ),
        CoachStep(
          'Your cannons fire by themselves at ships on their side. Hold this button to fire toward the nearest enemies.',
          target: _kFire,
        ),
        CoachStep(
          'The storm barrage fires a ring of shot in every direction. Wait for it to recharge.',
          target: _kSpecial,
        ),
        CoachStep(
          'Your mission. Tap it to see the golden arrow, the direction and the hint.',
          target: _kMission,
        ),
        CoachStep(
          'The radar: blue are allies, red and purple are pirates, gold is treasure, purple rings are whirlpools, grey patches on the rim are storms, green dots are harbours.',
          target: _kRadar,
        ),
        CoachStep(
          'Your hull. If it runs low, sail back to the harbour and enter the Dockyard to repair.',
          target: _kHealth,
        ),
        const CoachStep(
          'Sunk ships leave treasure in the water: sail over it to collect. Good hunting, Captain!',
        ),
      ],
      delay: const Duration(milliseconds: 900),
      onStart: () {
        _game.input.reset();
        _game.pauseEngine();
      },
      onEnd: () {
        if (_game.hud.phase.value == GamePhase.playing) _game.resumeEngine();
      },
    );
  }

  // --------------------------------------------------------- navigation

  void _leave(VoidCallback go) {
    if (_leaving) return;
    _leaving = true;
    _game.pauseEngine();
    _game.input.reset();
    _game.persist();
    _s.dialogue.clear();
    go();
  }

  void _toMenu() =>
      _leave(() => Navigator.of(context).popUntil((r) => r.isFirst));

  /// Straight to another sea, saving this one first.
  void _sailTo(String regionId) => _leave(() {
    Services.instance.profile.transact((p) => p.selectRegion(regionId));
    context.replaceGame(GameplayScreen(regionId: regionId));
  });

  void _toDockyard() => _leave(
    () => context.replaceGame(DockyardScreen(returnRegionId: widget.regionId)),
  );

  /// Optional ads on the defeat and victory screens.
  List<Widget> _adOffers({required bool defeat}) {
    final hud = _game.hud;
    return [
      if (defeat && !_game.revived)
        AdOfferButton(
          placement: AdPlacement.revive,
          label: 'Revive & Continue',
          icon: Icons.favorite,
          tone: ButtonTone.green,
          circular: true,
          onRewarded: () {
            if (_game.revivePlayer()) {
              showToast(context, 'Revived! Back into battle!');
            }
          },
        ),
      if (!defeat && !_game.lootDoubled && (hud.summary?.coins ?? 0) > 0)
        AdOfferButton(
          placement: AdPlacement.doubleLoot,
          label: 'Double Your Loot (+${hud.summary!.coins})',
          icon: Icons.monetization_on,
          tone: ButtonTone.gold,
          onRewarded: () {
            final got = _game.doubleLoot();
            if (!mounted) return;
            setState(() {
              hud.summary = hud.summary!.withCoins(_game.rewards.sessionCoins);
            });
            showToast(context, 'Loot doubled! +$got coins');
          },
        ),
    ];
  }

  // ---------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final hud = _game.hud;
    final pad = MediaQuery.paddingOf(context);
    final size = MediaQuery.sizeOf(context);
    final controlScale = (size.shortestSide / 400).clamp(0.85, 1.3);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && hud.phase.value == GamePhase.playing) _game.pauseGame();
      },
      child: Scaffold(
        backgroundColor: Palette.night,
        body: Stack(
          fit: StackFit.expand,
          children: [
            GameWidget(game: _game),
            _DamageVignette(hud: hud),
            // Top HUD.
            Positioned(
              top: pad.top + 6,
              left: 8 + pad.left,
              right: 8 + pad.right,
              child: _TopHud(
                game: _game,
                onPause: _game.pauseGame,
                onTravel: _sailTo,
                missionKey: _kMission,
                radarKey: _kRadar,
                healthKey: _kHealth,
              ),
            ),
            // Faction waters and other announcements.
            Positioned(
              top: pad.top + 170,
              left: 24,
              right: 24,
              child: _Banner(banner: hud.banner),
            ),
            // Mission hint toast, only after the mission card is tapped.
            Positioned(
              top: pad.top + 6,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Center(child: _GuideToastView(toast: hud.guideToast)),
              ),
            ),
            // Subtitles.
            Positioned(
              left: 0,
              right: 0,
              bottom: pad.bottom + 240 * controlScale,
              child: SubtitleOverlay(dialogue: _s.dialogue, compact: true),
            ),
            // Controls: brass joystick, and fire / barrage in an arc.
            Positioned(
              left: 10 + pad.left,
              bottom: pad.bottom + 14,
              key: _kStick,
              child: VirtualJoystick(
                input: _game.input,
                size: 150 * controlScale,
              ),
            ),
            Positioned(
              right: 14 + pad.right,
              bottom: pad.bottom + 18,
              key: _kFire,
              child: HudActionButton(
                icon: Icons.local_fire_department_rounded,
                size: 92 * controlScale,
                readiness: hud.reload,
                semanticLabel: 'Fire cannons',
                onDown: () => _game.input.fireHeld = true,
                onUp: () => _game.input.fireHeld = false,
              ),
            ),
            Positioned(
              right: 14 + pad.right + 104 * controlScale,
              bottom: pad.bottom + 24,
              key: _kSpecial,
              child: HudActionButton(
                icon: Icons.cyclone_rounded,
                size: 62 * controlScale,
                readiness: hud.special,
                colors: const [Color(0xFF4FD1E8), Color(0xFF1B6E99)],
                semanticLabel: 'Storm barrage',
                onDown: () => _game.input.specialRequested = true,
              ),
            ),
            // Dock button appears only near the friendly harbour.
            Positioned(
              left: 0,
              right: 0,
              bottom: pad.bottom + 178 * controlScale,
              child: ValueListenableBuilder<bool>(
                valueListenable: hud.canDock,
                builder: (_, can, _) => AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: !can
                      ? const SizedBox.shrink()
                      : Center(child: _DockButton(onPressed: _toDockyard)),
                ),
              ),
            ),
            // Overlays.
            ValueListenableBuilder<GamePhase>(
              valueListenable: hud.phase,
              builder: (context, phase, _) {
                switch (phase) {
                  case GamePhase.playing:
                    return const SizedBox.shrink();
                  case GamePhase.paused:
                    return _PauseMenu(
                      onResume: _game.resumeGame,
                      onMenu: _toMenu,
                    );
                  case GamePhase.victory:
                    return VictoryOverlay(
                      summary: hud.summary!,
                      becameKing: hud.summary!.completions.any(
                        (c) => c.mission.id == 'm13',
                      ),
                      onContinue: _game.resumeGame,
                      onDockyard: _toDockyard,
                      onMenu: _toMenu,
                      offers: _adOffers(defeat: false),
                    );
                  case GamePhase.defeat:
                    return DefeatOverlay(
                      summary: hud.summary!,
                      onDockyard: _toDockyard,
                      offers: _adOffers(defeat: true),
                    );
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _TopHud extends StatelessWidget {
  const _TopHud({
    required this.game,
    required this.onPause,
    required this.onTravel,
    this.missionKey,
    this.radarKey,
    this.healthKey,
  });

  final Key? missionKey, radarKey, healthKey;

  final ShipWreckGame game;
  final VoidCallback onPause;

  /// Sail straight to the sea of the current mission.
  final void Function(String regionId) onTravel;

  static IconData _guideIcon(GuideKind k) => switch (k) {
    GuideKind.sail => Icons.sailing_rounded,
    GuideKind.enemy => Icons.gps_fixed_rounded,
    GuideKind.treasure => Icons.diamond_rounded,
    GuideKind.harbor => Icons.anchor_rounded,
    GuideKind.boss => Icons.whatshot_rounded,
  };

  /// Shows the golden arrow and a toast, and speaks the directions.
  void _guideMe() {
    if (!game.isReady || game.hud.phase.value != GamePhase.playing) return;
    game.guide.show();
  }

  /// Radar blips relative to the player; 1.0 is the radar's edge.
  List<MapBlip> _blips() {
    if (!game.isReady) return const [];
    const range = 1500.0;
    final px = game.player.motion.x, py = game.player.motion.y;
    final out = <MapBlip>[];
    void add(double x, double y, Color c, BlipKind k, {bool pin = false}) {
      final o = Offset((x - px) / range, (y - py) / range);
      if (o.distance > 1 && !pin) return;
      out.add(MapBlip(o, c, kind: k));
    }

    for (final w in game.whirlpools) {
      if (w.active) add(w.x, w.y, const Color(0xFFB388FF), BlipKind.objective);
    }
    // The waiting ally, the cargo crate and the drop ring.
    final ally = game.sites.allyPoint;
    if (ally != null) {
      add(
        ally.dx,
        ally.dy,
        const Color(0xFF42A5F5),
        BlipKind.objective,
        pin: true,
      );
    }
    final crate = game.sites.depotPoint;
    if (crate != null) {
      add(crate.dx, crate.dy, HudTheme.brass, BlipKind.objective, pin: true);
    }
    final drop = game.sites.dropPoint;
    if (drop != null) {
      add(drop.dx, drop.dy, HudTheme.hpHigh, BlipKind.objective, pin: true);
    }
    // Storms are pinned to the rim so you can see which way they lie.
    for (final s in game.weather.storms) {
      if (s.strength > 0.15) {
        add(s.x, s.y, const Color(0xFF90A4AE), BlipKind.objective, pin: true);
      }
    }
    for (final h in game.map.harbors) {
      add(h.x, h.y, HudTheme.hpHigh, BlipKind.objective, pin: true);
    }
    for (final p in game.pickups) {
      if (p.collected) continue;
      add(
        p.position.x,
        p.position.y,
        HudTheme.brass,
        BlipKind.dot,
        pin: p.kind == PickupKind.chest,
      );
    }
    for (final e in game.npcs) {
      if (!e.alive) continue;
      add(
        e.motion.x,
        e.motion.y,
        e.isBoss ? HudTheme.coral : factionDef(e.faction).color,
        e.isAlly ? BlipKind.dot : BlipKind.enemy,
        pin: e.isBoss,
      );
    }
    return out;
  }

  /// Islands within radar range, on the same scale as [_blips].
  List<(Offset, double)> _islands() {
    if (!game.isReady) return const [];
    const range = 1500.0;
    final px = game.player.motion.x, py = game.player.motion.y;
    return [
      for (final o in game.map.obstacles)
        if (Offset(o.x - px, o.y - py).distance < range + o.artRadius)
          (Offset((o.x - px) / range, (o.y - py) / range), o.artRadius / range),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final hud = game.hud;
    final name = game.services.profile.data.captainName;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Player card, mission and the enemy in your sights.
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListenableBuilder(
                key: healthKey,
                listenable: Listenable.merge([
                  hud.health,
                  hud.maxHealth,
                  hud.level,
                  hud.xp,
                ]),
                builder: (_, _) => PlayerStatusCard(
                  name: name.isEmpty ? 'Captain' : name,
                  level: hud.level.value,
                  xp: hud.xp.value,
                  hp: hud.health.value,
                  maxHp: hud.maxHealth.value,
                ),
              ),
              const SizedBox(height: 8),
              ListenableBuilder(
                key: missionKey,
                listenable: Listenable.merge([
                  hud.missionTitle,
                  hud.missionObjective,
                  hud.missionFraction,
                  hud.missionGuide,
                ]),
                builder: (_, _) => QuestTracker(
                  title: hud.missionTitle.value,
                  objective: hud.missionObjective.value,
                  progress: hud.missionFraction.value,
                  icon: _guideIcon(hud.missionGuide.value),
                  // Tap: point the way, pop the hint and say it aloud.
                  onTap: _guideMe,
                ),
              ),
              // The mission is in another sea: one tap to sail there.
              ListenableBuilder(
                listenable: hud.missionTitle,
                builder: (_, _) {
                  final m = Services.instance.profile.missions.currentMission;
                  if (m == null || m.regionId == game.region.id) {
                    return const SizedBox.shrink();
                  }
                  final open = Services.instance.profile.progression
                      .isRegionUnlocked(m.regionId);
                  if (!open) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 250),
                      child: GameButton(
                        label: 'Sail to ${L.t(regionById(m.regionId).name)}',
                        icon: Icons.sailing,
                        tone: ButtonTone.gold,
                        height: 40,
                        fontSize: 14,
                        onPressed: () => onTravel(m.regionId),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 250),
                child: ValueListenableBuilder<TargetInfo?>(
                  valueListenable: hud.boss,
                  builder: (_, boss, _) => boss != null
                      ? _EnemyBar(info: boss)
                      : ValueListenableBuilder<TargetInfo?>(
                          valueListenable: hud.target,
                          builder: (_, t, _) => t == null
                              ? const SizedBox.shrink()
                              : _EnemyBar(info: t),
                        ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        // Coins, pause, time of day and the radar.
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ValueListenableBuilder<int>(
                  valueListenable: hud.coins,
                  builder: (_, c, _) => CurrencyChip(amount: c),
                ),
                const SizedBox(width: 8),
                HudIconButton(icon: Icons.pause_rounded, onTap: onPause),
              ],
            ),
            const SizedBox(height: 8),
            Stack(
              clipBehavior: Clip.none,
              children: [
                ValueListenableBuilder<int>(
                  key: radarKey,
                  valueListenable: hud.radarTick,
                  builder: (_, _, _) => MiniMap(
                    size: 104,
                    blips: _blips(),
                    islands: _islands(),
                    heading: game.isReady
                        ? game.player.motion.heading + math.pi / 2
                        : 0,
                  ),
                ),
                Positioned(
                  left: -6,
                  top: 2,
                  child: ValueListenableBuilder<bool>(
                    valueListenable: hud.isNight,
                    builder: (_, night, _) => GlassPanel(
                      radius: 14,
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        night ? Icons.nightlight_round : Icons.wb_sunny,
                        size: 16,
                        color: night ? const Color(0xFFBFD4FF) : HudTheme.brass,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

/// Fades in a short announcement, holds it, then fades it out.
class _Banner extends StatefulWidget {
  const _Banner({required this.banner});

  final ValueNotifier<BannerInfo?> banner;

  @override
  State<_Banner> createState() => _BannerState();
}

class _BannerState extends State<_Banner> {
  BannerInfo? _shown;
  bool _visible = false;
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    widget.banner.addListener(_onBanner);
  }

  @override
  void dispose() {
    _hide?.cancel();
    widget.banner.removeListener(_onBanner);
    super.dispose();
  }

  void _onBanner() {
    final b = widget.banner.value;
    if (b == null) return;
    setState(() {
      _shown = b;
      _visible = true;
    });
    _hide?.cancel();
    _hide = Timer(const Duration(milliseconds: 2800), () {
      if (mounted) setState(() => _visible = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final b = _shown;
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: _visible ? 1 : 0,
        duration: const Duration(milliseconds: 350),
        child: b == null
            ? const SizedBox.shrink()
            : Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: b.danger ? Palette.danger : Palette.turquoise,
                      width: 1.5,
                    ),
                  ),
                  child: GameText(
                    b.text,
                    size: 15,
                    color: b.danger
                        ? const Color(0xFFFF8A80)
                        : Palette.turquoise,
                    align: TextAlign.center,
                  ),
                ),
              ),
      ),
    );
  }
}

class _EnemyBar extends StatelessWidget {
  const _EnemyBar({required this.info});

  final TargetInfo info;

  @override
  Widget build(BuildContext context) {
    final boss = info.isBoss;
    return GlassPanel(
      radius: 14,
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
      borderColor: HudTheme.coral,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                boss ? Icons.dangerous_rounded : Icons.gps_fixed_rounded,
                color: HudTheme.coral,
                size: 14,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  info.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: boss ? const Color(0xFFFF8A80) : Colors.white,
                    fontSize: boss ? 13 : 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: info.fraction),
              duration: const Duration(milliseconds: 250),
              builder: (_, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: boss ? 8 : 5,
                color: HudTheme.coral,
                backgroundColor: Colors.black.withValues(alpha: 0.45),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Red screen-edge flash when hit; slow pulse at critical health.
class _DamageVignette extends StatefulWidget {
  const _DamageVignette({required this.hud});

  final GameHudState hud;

  @override
  State<_DamageVignette> createState() => _DamageVignetteState();
}

class _DamageVignetteState extends State<_DamageVignette>
    with TickerProviderStateMixin {
  late final AnimationController _hit = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 350),
  );
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    widget.hud.damagePulse.addListener(_onHit);
    widget.hud.critical.addListener(_onCritical);
    widget.hud.phase.addListener(_onCritical);
  }

  void _onHit() => _hit.forward(from: 0);

  void _onCritical() {
    if (widget.hud.critical.value &&
        widget.hud.phase.value == GamePhase.playing) {
      _pulse.repeat(reverse: true);
    } else {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void dispose() {
    widget.hud.damagePulse.removeListener(_onHit);
    widget.hud.critical.removeListener(_onCritical);
    widget.hud.phase.removeListener(_onCritical);
    _hit.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: Listenable.merge([_hit, _pulse]),
        builder: (_, _) {
          final a = math.max(
            (1 - _hit.value) * (_hit.isAnimating ? 0.45 : 0),
            _pulse.value * 0.35,
          );
          if (a <= 0.01) return const SizedBox.shrink();
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                radius: 1.1,
                colors: [
                  Colors.transparent,
                  Palette.danger.withValues(alpha: a),
                ],
                stops: const [0.6, 1],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PauseMenu extends StatelessWidget {
  const _PauseMenu({required this.onResume, required this.onMenu});

  final VoidCallback onResume;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withValues(alpha: 0.6),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(28),
      child: SingleChildScrollView(
        child: WoodPanel(
          title: 'Paused',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GameButton(
                label: 'Resume',
                icon: Icons.play_arrow,
                tone: ButtonTone.gold,
                onPressed: onResume,
              ),
              const SizedBox(height: 9),
              GameButton(
                label: 'Main Menu',
                icon: Icons.home,
                tone: ButtonTone.red,
                height: 52,
                fontSize: 17,
                onPressed: onMenu,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Enter Dockyard": sea-glass cyan with a brass rim, glowing softly while
/// the harbour is in reach and sinking in when pressed.
class _DockButton extends StatefulWidget {
  const _DockButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  State<_DockButton> createState() => _DockButtonState();
}

class _DockButtonState extends State<_DockButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat(reverse: true);
  bool _down = false;

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Enter Dockyard',
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) {
          setState(() => _down = false);
          widget.onPressed();
        },
        child: AnimatedScale(
          scale: _down ? 0.94 : 1,
          duration: const Duration(milliseconds: 90),
          child: AnimatedBuilder(
            animation: _pulse,
            builder: (context, child) => Container(
              height: 50,
              padding: const EdgeInsets.fromLTRB(8, 0, 22, 0),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(25),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF3FD9EE), Color(0xFF0F7FA6)],
                ),
                border: Border.all(color: HudTheme.brass, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: HudTheme.foam.withValues(
                      alpha: 0.25 + 0.35 * _pulse.value,
                    ),
                    blurRadius: 12 + 10 * _pulse.value,
                  ),
                  const BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 6,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: child,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF0A3C52),
                    border: Border.all(color: HudTheme.brass, width: 1.5),
                  ),
                  child: const Icon(
                    Icons.anchor_rounded,
                    color: HudTheme.brass,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  L.t('Enter Dockyard'),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.3,
                    shadows: [Shadow(color: Color(0x88000000), blurRadius: 3)],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The mission hint and direction, shown for a few seconds.
class _GuideToastView extends StatelessWidget {
  const _GuideToastView({required this.toast});

  final ValueListenable<GuideToast?> toast;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<GuideToast?>(
      valueListenable: toast,
      builder: (_, t, _) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        transitionBuilder: (c, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, -0.3),
              end: Offset.zero,
            ).animate(a),
            child: c,
          ),
        ),
        child: t == null
            ? const SizedBox.shrink()
            : IgnorePointer(
                key: ValueKey(t),
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 420),
                  margin: const EdgeInsets.symmetric(horizontal: 90),
                  padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
                  decoration: BoxDecoration(
                    color: const Color(0xEE0C2638),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Palette.gold, width: 1.5),
                    boxShadow: const [
                      BoxShadow(color: Colors.black54, blurRadius: 10),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _TopHud._guideIcon(t.kind),
                        color: Palette.gold,
                        size: 28,
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            GameText(
                              t.title,
                              size: 14,
                              color: Palette.gold,
                              weight: FontWeight.w800,
                            ),
                            GameText(t.text, size: 13),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
