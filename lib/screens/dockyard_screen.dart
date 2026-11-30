import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../app/app_theme.dart';
import '../app/game_routes.dart';
import '../art/dockyard_scene_painter.dart';
import '../art/ship_look.dart';
import '../data/dialogue_data.dart';
import '../data/upgrades_data.dart';
import '../game/progression/progression_manager.dart';
import '../game/ships/ship_stats.dart';
import '../models/ship_definition.dart';
import '../services/audio_manager.dart';
import '../services/monetization/ad_service.dart';
import '../services/services.dart';
import '../widgets/coach/coach_tour.dart';
import '../widgets/coin_counter.dart';
import '../widgets/game_button.dart';
import '../widgets/ui/game_style.dart';
import '../widgets/monetization/ad_offer_button.dart';
import '../widgets/stat_bar.dart';
import '../widgets/subtitle_overlay.dart';
import '../widgets/mount_loadout.dart';
import 'dock_feedback.dart';
import 'gameplay_screen.dart';
import 'ship_collection_screen.dart';
import 'weapons_workshop_screen.dart';

enum DockSection { cannons, hull, speed, health, weapons }

/// Look of each section: tab label, icon, accent, and where the harbour
/// camera zooms to (artboard units) with the callout it lights up.
typedef _Look = ({
  String label,
  IconData icon,
  Color accent,
  double fx,
  double fy,
  double zoom,
  DockPin pin,
});

const Map<DockSection, _Look> _looks = {
  DockSection.cannons: (
    label: 'CANNONS',
    icon: Icons.local_fire_department_outlined,
    accent: GameColors.gold,
    fx: 224,
    fy: 394,
    zoom: 1.16,
    pin: DockPin.cannons,
  ),
  DockSection.hull: (
    label: 'HULL',
    icon: Icons.shield_outlined,
    accent: GameColors.cyan,
    fx: 130,
    fy: 408,
    zoom: 1.14,
    pin: DockPin.hull,
  ),
  DockSection.speed: (
    label: 'SPEED',
    icon: Icons.sailing_outlined,
    accent: GameColors.teal,
    fx: 236,
    fy: 236,
    zoom: 1.12,
    pin: DockPin.sails,
  ),
  DockSection.health: (
    label: 'HEALTH',
    icon: Icons.favorite_border_rounded,
    accent: GameColors.emerald,
    fx: 150,
    fy: 400,
    zoom: 1.12,
    pin: DockPin.hull,
  ),
  DockSection.weapons: (
    label: 'WEAPONS',
    icon: Icons.gps_fixed_rounded,
    accent: GameColors.red,
    fx: 262,
    fy: 398,
    zoom: 1.16,
    pin: DockPin.cannons,
  ),
};

const _sub = Color(0xFFB9C9D8), _dim = Color(0xFF8FA6BC);

/// The central upgrade hub: your ship moored in the harbour, with tabs for
/// cannons, hull, speed, health (and repairs) and side weapons.
class DockyardScreen extends StatefulWidget {
  const DockyardScreen({super.key, this.returnRegionId});

  /// When opened from the sea, the region to sail back to.
  final String? returnRegionId;

  @override
  State<DockyardScreen> createState() => _DockyardScreenState();
}

class _DockyardScreenState extends State<DockyardScreen>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _time = ValueNotifier(0);
  final DockSceneState _scene = DockSceneState();
  DockSection _section = DockSection.cannons;
  Timer? _idle;
  Services get _s => Services.instance;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) {
      final t = d.inMicroseconds / 1e6;
      _scene.step((t - _time.value).clamp(0.0, 0.1));
      _time.value = t;
    })..start();
    _select(_section);
    _s.audio.playMusic(MusicTrack.menu);
    _s.audio.playAmbience(Ambience.dockyard);
    final prog = _s.profile.progression;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _s.dialogue.say(DialogueEvent.dockyardWelcome, ignoreCooldown: true);
      if (prog.activeHealth < prog.activeStats.maxHealth * 0.6) {
        _s.dialogue.say(DialogueEvent.dockyardNeedsRepair);
      }
    });
    _idle = Timer.periodic(
      const Duration(seconds: 28),
      (_) => _s.dialogue.say(DialogueEvent.dockyardIdle),
    );
  }

  @override
  void dispose() {
    _idle?.cancel();
    _ticker.dispose();
    _time.dispose();
    // Only silence our own speaker; the next screen may already be talking.
    if (_s.dialogue.current.value?.line.speaker == Speaker.dockmaster) {
      _s.dialogue.clear();
    }
    _s.audio.playAmbience(Ambience.ocean);
    super.dispose();
  }

  void _select(DockSection s) {
    final l = _looks[s]!;
    _scene
      ..focus(l.fx, l.fy, l.zoom)
      ..accent = l.accent
      ..pin = l.pin
      ..flash = s == DockSection.cannons || s == DockSection.weapons;
    setState(() => _section = s);
  }

  void _celebrate() => _scene.burstAge = 0;

  void _setSail() {
    final region = widget.returnRegionId;
    if (region == null) {
      Navigator.of(context).maybePop();
    } else {
      context.replaceGame(GameplayScreen(regionId: region));
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = _s.profile;
    final pad = MediaQuery.paddingOf(context);
    final size = MediaQuery.sizeOf(context);
    // Bottom sheet: tabs, the tab's card and its main action.
    final bodyH = (size.height * 0.27).clamp(240.0, 270.0);
    final sheetH = 1 + 14 + 76 + 12 + bodyH + 16 + pad.bottom;
    return CoachOnFirstVisit(
      id: 'dockyard',
      steps: [
        const CoachStep(
          'Welcome to the Dockyard, Captain! Baba Rehmat the dockmaster fixes and improves your ship here.',
        ),
        CoachStep(
          'Pick what to work on: cannons, hull, speed, health and repairs, or which weapons sit on each side.',
          target: _kDockTabs,
        ),
        CoachStep(
          'Each upgrade shows the level now and next, what changes, and the cost. Tap UPGRADE when you can afford it.',
          target: _kWorkshop,
        ),
      ],
      child: Scaffold(
        backgroundColor: GameColors.navy,
        body: ListenableBuilder(
          listenable: profile,
          builder: (context, _) {
            final prog = profile.progression;
            final ship = prog.activeShip;
            final stats = prog.activeStats;
            final hp = prog.activeHealth;
            final look = _looks[_section]!;
            // The moored ship shows the masts and guns its upgrades earned.
            final dressed = ShipLook.style(ship, prog.shipUpgradesOf(ship.id));
            return Stack(
              fit: StackFit.expand,
              children: [
                // The harbour, with your ship moored in the middle.
                RepaintBoundary(
                  child: CustomPaint(
                    painter: DockyardScenePainter(
                      time: _time,
                      scene: _scene,
                      sceneBottom: size.height - sheetH,
                      masts: dressed.masts,
                      gunports: dressed.cannonsPerSide + 3,
                    ),
                  ),
                ),
                // Dark fade behind the top bar.
                const Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: 150,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xB8071827), Color(0x00071827)],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: pad.top + 14,
                  left: 16,
                  right: 16,
                  child: _TopBar(
                    coins: profile.data.coins,
                    level: profile.data.level,
                  ),
                ),
                Positioned(
                  top: pad.top + 64,
                  left: 16,
                  right: 16,
                  child: Row(
                    children: [
                      Flexible(
                        child: _ShipChip(
                          ship: ship,
                          level:
                              prog
                                  .shipUpgradesOf(ship.id)
                                  .values
                                  .fold(0, (a, b) => a + b) +
                              1,
                          hp: hp,
                          max: stats.maxHealth,
                          onTap: () => _select(DockSection.health),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _GlassIcon(
                        icon: Icons.handyman_outlined,
                        tooltip: 'Weapons workshop',
                        onTap: () =>
                            context.pushGame(const WeaponsWorkshopScreen()),
                      ),
                      const SizedBox(width: 8),
                      _GlassIcon(
                        icon: Icons.directions_boat_outlined,
                        tooltip: 'Shipwright: change ship',
                        onTap: () =>
                            context.pushGame(const ShipCollectionScreen()),
                      ),
                    ],
                  ),
                ),
                // Dockmaster subtitles.
                Positioned(
                  left: 0,
                  right: 0,
                  top: pad.top + 120,
                  child: SubtitleOverlay(dialogue: _s.dialogue, compact: true),
                ),
                if (widget.returnRegionId != null)
                  Positioned(
                    right: 16,
                    bottom: sheetH + 10,
                    child: GameButton(
                      label: 'Set Sail',
                      icon: Icons.sailing,
                      tone: ButtonTone.gold,
                      height: 42,
                      fontSize: 15,
                      expand: false,
                      onPressed: _setSail,
                    ),
                  ),
                // Bottom sheet.
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: sheetH,
                  child: _Sheet(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16, 14, 16, 16 + pad.bottom),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 680),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _Tabs(
                                key: _kDockTabs,
                                selected: _section,
                                levels: _tabLevels(ship),
                                onSelect: (s) {
                                  _s.click();
                                  _select(s);
                                },
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                key: _kWorkshop,
                                height: bodyH,
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 220),
                                  child: KeyedSubtree(
                                    key: ValueKey(_section),
                                    child: switch (_section) {
                                      DockSection.cannons => _UpgradeBody(
                                        ship: ship,
                                        accent: look.accent,
                                        tracks: const [kGunnery, kGunDeck],
                                        onUpgraded: _celebrate,
                                      ),
                                      DockSection.hull => _UpgradeBody(
                                        ship: ship,
                                        accent: look.accent,
                                        tracks: const [kArmor],
                                        onUpgraded: _celebrate,
                                      ),
                                      DockSection.speed => _UpgradeBody(
                                        ship: ship,
                                        accent: look.accent,
                                        tracks: const [kSails, kRudder],
                                        onUpgraded: _celebrate,
                                      ),
                                      DockSection.health => _HealthBody(
                                        ship: ship,
                                        accent: look.accent,
                                        onUpgraded: _celebrate,
                                      ),
                                      DockSection.weapons => _WeaponsBody(
                                        ship: ship,
                                      ),
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Map<DockSection, String> _tabLevels(ShipDefinition ship) {
    final prog = _s.profile.progression;
    int lv(List<UpgradeTrack> ts) =>
        ts.fold(0, (a, t) => a + prog.shipUpgradeLevel(ship.id, t.id));
    final w = prog.equippedWeapon;
    return {
      DockSection.cannons: 'Lv ${lv(const [kGunnery, kGunDeck])}',
      DockSection.hull: 'Lv ${lv(const [kArmor])}',
      DockSection.speed: 'Lv ${lv(const [kSails, kRudder])}',
      DockSection.health: 'Lv ${lv(const [kHull])}',
      DockSection.weapons:
          'Lv ${prog.weaponUpgradesOf(w.id).values.fold(0, (a, b) => a + b)}',
    };
  }
}

String _fmt(double v, [int digits = 0]) => v.toStringAsFixed(digits);

TextStyle _display(double size, [Color color = GameColors.white]) => TextStyle(
  fontFamily: Fonts.display,
  fontSize: size,
  color: color,
  height: 1,
  letterSpacing: size * 0.04,
);

TextStyle _ui(
  double size, {
  Color color = GameColors.white,
  FontWeight weight = FontWeight.w700,
  double spacing = 0,
}) => TextStyle(
  fontSize: size,
  color: color,
  fontWeight: weight,
  letterSpacing: spacing,
  height: 1.15,
);

// ------------------------------------------------------------------ top area

/// Back, title, coins and captain level.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.coins, required this.level});

  final int coins, level;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _GlassIcon(
          icon: Icons.chevron_left_rounded,
          tooltip: 'Back',
          glow: true,
          onTap: () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              'DOCKYARD',
              style: _display(21).copyWith(
                letterSpacing: 1.3,
                shadows: const [
                  Shadow(color: Color(0x73000000), blurRadius: 8),
                  Shadow(color: Color(0x73000000), offset: Offset(0, 2)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          height: 32,
          padding: const EdgeInsetsDirectional.fromSTEB(5, 0, 10, 0),
          decoration: BoxDecoration(
            color: const Color(0xA8071827),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: GameColors.gold.withValues(alpha: 0.65)),
            boxShadow: [
              BoxShadow(
                color: GameColors.gold.withValues(alpha: 0.2),
                blurRadius: 10,
              ),
            ],
          ),
          child: Row(
            children: [
              const CoinIcon(size: 22),
              const SizedBox(width: 5),
              Text(
                formatNumber(coins),
                style: _ui(13, color: GameColors.goldLight),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF0E3550), GameColors.navy],
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: GameColors.gold),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'CAPT',
                style: _ui(8, color: GameColors.goldLight, spacing: 0.6),
              ),
              const SizedBox(height: 1),
              Text('$level', style: _display(15)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Small square glass button.
class _GlassIcon extends StatelessWidget {
  const _GlassIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.glow = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: GestureDetector(
          onTap: () {
            Services.instance.click();
            onTap();
          },
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0x9E071827),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: GameColors.cyan.withValues(alpha: glow ? 0.6 : 0.45),
              ),
              boxShadow: [
                if (glow)
                  BoxShadow(
                    color: GameColors.cyan.withValues(alpha: 0.25),
                    blurRadius: 12,
                  ),
              ],
            ),
            child: Icon(icon, color: GameColors.white, size: glow ? 26 : 21),
          ),
        ),
      ),
    );
  }
}

/// Ship level, name, rank and hull condition. Tap to open repairs.
class _ShipChip extends StatelessWidget {
  const _ShipChip({
    required this.ship,
    required this.level,
    required this.hp,
    required this.max,
    required this.onTap,
  });

  final ShipDefinition ship;
  final int level;
  final double hp, max;
  final VoidCallback onTap;

  static const _ranks = [
    'COMMON',
    'STURDY',
    'RARE',
    'EPIC',
    'LEGENDARY',
    'MYTHIC',
  ];

  @override
  Widget build(BuildContext context) {
    final f = max <= 0 ? 0.0 : (hp / max).clamp(0.0, 1.0);
    final pct = (f * 100).round();
    final dot = f > 0.6
        ? GameColors.emerald
        : f > 0.3
        ? GameColors.gold
        : GameColors.red;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(6, 6, 12, 6),
        decoration: BoxDecoration(
          color: const Color(0x9E071827),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: GameColors.cyan.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: GameColors.cyan.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text('$level', style: _display(14, GameColors.cyan)),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          ship.name.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _ui(13, spacing: 0.5),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: GameColors.gold,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          _ranks[ship.tier.clamp(0, _ranks.length - 1)],
                          style: _ui(
                            9,
                            color: const Color(0xFF3A2200),
                            spacing: 0.7,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${ship.totalCannons} cannons',
                        style: _ui(11, color: _sub, weight: FontWeight.w500),
                      ),
                      const SizedBox(width: 5),
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: dot,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          pct >= 100 ? 'Repaired 100%' : 'Hull $pct%',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _ui(11, color: _sub, weight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// -------------------------------------------------------------- bottom sheet

class _Sheet extends StatelessWidget {
  const _Sheet({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xF007263A), Color(0xFA071827)],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(
          top: BorderSide(color: GameColors.cyan.withValues(alpha: 0.45)),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x59000000),
            blurRadius: 30,
            offset: Offset(0, -10),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Five section tabs.
class _Tabs extends StatelessWidget {
  const _Tabs({
    super.key,
    required this.selected,
    required this.levels,
    required this.onSelect,
  });

  final DockSection selected;
  final Map<DockSection, String> levels;
  final ValueChanged<DockSection> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 76,
      child: Row(
        children: [
          for (final s in DockSection.values) ...[
            if (s != DockSection.values.first) const SizedBox(width: 7),
            Expanded(child: _tab(s)),
          ],
        ],
      ),
    );
  }

  Widget _tab(DockSection s) {
    final l = _looks[s]!;
    final on = s == selected;
    return Semantics(
      button: true,
      selected: on,
      label: l.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelect(s),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.fromLTRB(2, 8, 2, 6),
          decoration: BoxDecoration(
            color: on
                ? l.accent.withValues(alpha: 0.16)
                : Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: on ? l.accent : Colors.white.withValues(alpha: 0.10),
            ),
            boxShadow: [
              if (on)
                BoxShadow(
                  color: l.accent.withValues(alpha: 0.35),
                  blurRadius: 18,
                ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                l.icon,
                size: 24,
                color: on ? l.accent : const Color(0xFF9FB3C8),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  l.label,
                  style: _ui(
                    10,
                    color: on ? GameColors.white : const Color(0xFFC3D1DF),
                    spacing: 0.6,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                levels[s] ?? '',
                style: _ui(10, color: _dim, weight: FontWeight.w500),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rounded card in the sheet, edged in the section's accent.
class _Card extends StatelessWidget {
  const _Card({required this.accent, required this.child, this.scrolls = true});

  final Color accent;
  final Widget child;

  /// False when the content sizes itself to the card (the loadout).
  final bool scrolls;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.045),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: scrolls
            ? SingleChildScrollView(
                padding: const EdgeInsets.all(14),
                child: child,
              )
            : Padding(padding: const EdgeInsets.all(14), child: child),
      ),
    );
  }
}

/// Small pills to switch between tracks in one section.
class _Pills extends StatelessWidget {
  const _Pills({
    required this.labels,
    required this.selected,
    required this.accent,
    required this.onSelect,
  });

  final List<String> labels;
  final int selected;
  final Color accent;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Flexible(
              child: GestureDetector(
                onTap: () {
                  Services.instance.click();
                  onSelect(i);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: i == selected
                        ? accent.withValues(alpha: 0.18)
                        : Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: i == selected
                          ? accent
                          : Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                  child: Text(
                    labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _ui(
                      11,
                      color: i == selected ? GameColors.white : _sub,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// "LV 7" box beside a card title.
class _LevelBox extends StatelessWidget {
  const _LevelBox({required this.accent, this.level, this.icon});

  final Color accent;
  final int? level;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: icon != null
          ? Icon(icon, color: accent, size: 24)
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('LV', style: _ui(9, color: accent, spacing: 0.7)),
                const SizedBox(height: 2),
                Text('$level', style: _display(20)),
              ],
            ),
    );
  }
}

class _CardTitle extends StatelessWidget {
  const _CardTitle({
    required this.box,
    required this.title,
    required this.desc,
  });

  final Widget box;
  final String title, desc;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        box,
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _display(20),
              ),
              const SizedBox(height: 4),
              Text(
                desc,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _ui(12, color: _sub, weight: FontWeight.w400),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The big action at the bottom of the sheet: gold when it can be used,
/// glassy grey when not (taps still go through so the reason is shown).
class _PrimaryButton extends StatefulWidget {
  const _PrimaryButton({
    required this.label,
    required this.onTap,
    this.cost,
    this.enabled = true,
  });

  final String label;
  final int? cost;
  final bool enabled;
  final VoidCallback onTap;

  @override
  State<_PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<_PrimaryButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.enabled;
    final ink = on ? const Color(0xFF3A2200) : _dim;
    return Semantics(
      button: true,
      enabled: on,
      label: widget.label,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: () {
          Services.instance.click();
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: const Duration(milliseconds: 120),
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              gradient: on
                  ? const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xFFFFE6A0),
                        Color(0xFFFFC247),
                        Color(0xFFF0A21E),
                      ],
                      stops: [0, 0.48, 1],
                    )
                  : null,
              color: on ? null : Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: on
                    ? GameColors.goldLight
                    : Colors.white.withValues(alpha: 0.12),
              ),
              boxShadow: [
                if (on)
                  BoxShadow(
                    color: GameColors.gold.withValues(alpha: 0.35),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
              ],
            ),
            child: Stack(
              children: [
                if (on)
                  Positioned(
                    left: -18,
                    right: -18,
                    bottom: 0,
                    height: 3,
                    child: Container(color: const Color(0x59A05A00)),
                  ),
                Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.label,
                          style: _display(21, ink).copyWith(letterSpacing: 1.7),
                        ),
                        if (widget.cost != null) ...[
                          const SizedBox(width: 12),
                          Container(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              5,
                              4,
                              10,
                              4,
                            ),
                            decoration: BoxDecoration(
                              color: on
                                  ? const Color(0x243A2200)
                                  : Colors.white.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              children: [
                                const CoinIcon(size: 20),
                                const SizedBox(width: 6),
                                Text(
                                  formatNumber(widget.cost!),
                                  style: _ui(14, color: ink),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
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

/// Red "not enough gold" line, with the optional ad discount.
class _ShortOfGold extends StatelessWidget {
  const _ShortOfGold({required this.shortfall, this.discount});

  final int shortfall;
  final Widget? discount;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: GameColors.red.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: GameColors.red.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: Color(0xFFFF8A91),
            size: 16,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Not enough gold. You need ${formatNumber(shortfall)} more.',
              style: _ui(
                12,
                color: const Color(0xFFFF8A91),
                weight: FontWeight.w600,
              ),
            ),
          ),
          if (discount != null) ...[
            const SizedBox(width: 6),
            SizedBox(width: 104, child: discount),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------- upgrade section

/// One upgrade track at a time: level, the stat now » next, progress, and
/// the UPGRADE button. Pills switch tracks.
class _UpgradeBody extends StatefulWidget {
  const _UpgradeBody({
    required this.ship,
    required this.accent,
    required this.tracks,
    required this.onUpgraded,
    this.header,
  });

  final ShipDefinition ship;
  final Color accent;
  final List<UpgradeTrack> tracks;
  final VoidCallback onUpgraded;

  /// Extra content above the card (e.g. the health tab's pills).
  final Widget? header;

  @override
  State<_UpgradeBody> createState() => _UpgradeBodyState();
}

class _UpgradeBodyState extends State<_UpgradeBody> {
  int _i = 0;

  static double valueOf(ShipStats s, String track) => switch (track) {
    'hull' => s.maxHealth,
    'armor' => s.armor,
    'sails' => s.maxSpeed,
    'rudder' => s.turnRate,
    'gunnery' => s.damage,
    'gundeck' => s.shots.toDouble(),
    _ => 0,
  };

  static int digits(String track) => switch (track) {
    'rudder' => 2,
    'gunnery' => 1,
    _ => 0,
  };

  static String statName(String track) => switch (track) {
    'hull' => 'MAX HEALTH',
    'armor' => 'ARMOUR',
    'sails' => 'TOP SPEED',
    'rudder' => 'TURNING',
    'gunnery' => 'DAMAGE',
    'gundeck' => 'BALLS PER SIDE CANNON',
    _ => '',
  };

  static String shortName(UpgradeTrack t) => switch (t.id) {
    'gunnery' => 'Gunnery',
    'gundeck' => 'Gun Deck',
    'hull' => 'Max Health',
    'armor' => 'Armour',
    _ => t.name,
  };

  void _buy(UpgradeTrack t, {double discount = 0}) {
    final profile = Services.instance.profile;
    final (r, done) = profile.upgrade(
      (p) => p.upgradeShip(widget.ship.id, t.id, discount: discount),
    );
    if (r == TxResult.success) widget.onUpgraded();
    DockFeedback.report(
      context,
      r,
      successText:
          '${t.name} upgraded to Lv ${profile.progression.shipUpgradeLevel(widget.ship.id, t.id)}',
      successLine: DialogueEvent.dockyardUpgrade,
      completions: done,
    );
  }

  @override
  Widget build(BuildContext context) {
    final prog = Services.instance.profile.progression;
    final ship = widget.ship;
    final acc = widget.accent;
    final t = widget.tracks[_i.clamp(0, widget.tracks.length - 1)];
    final stats = prog.statsFor(ship.id);
    final level = prog.shipUpgradeLevel(ship.id, t.id);
    final maxed = level >= t.maxLevel;
    final cost = prog.shipUpgradeCost(ship.id, t);
    final coins = prog.currency.coins;
    final afford = prog.currency.canAfford(cost);
    final now = valueOf(stats, t.id);
    double? next;
    if (!maxed) {
      final up = Map<String, int>.from(prog.shipUpgradesOf(ship.id))
        ..[t.id] = level + 1;
      next = valueOf(
        ShipStats.compute(
          ship: ship,
          shipUpgrades: up,
          weapon: prog.equippedWeapon,
          weaponUpgrades: prog.weaponUpgradesOf(prog.equippedWeapon.id),
        ),
        t.id,
      );
    }
    final d = digits(t.id);
    final discounted = ProgressionManager.discounted(
      cost,
      ProgressionManager.adDiscount,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: _Card(
            accent: acc,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.header != null) widget.header!,
                if (widget.tracks.length > 1)
                  _Pills(
                    labels: [for (final k in widget.tracks) shortName(k)],
                    selected: _i,
                    accent: acc,
                    onSelect: (k) => setState(() => _i = k),
                  ),
                _CardTitle(
                  box: _LevelBox(accent: acc, level: level),
                  title: t.name,
                  desc: t.description,
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            statName(t.id),
                            style: _ui(10, color: _dim, spacing: 1),
                          ),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerStart,
                            child: Row(
                              children: [
                                Text(_fmt(now, d), style: _display(22)),
                                if (next != null) ...[
                                  const SizedBox(width: 8),
                                  Icon(
                                    Icons.arrow_forward_rounded,
                                    color: acc,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(_fmt(next, d), style: _display(22, acc)),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: GameColors.emerald.withValues(
                                        alpha: 0.14,
                                      ),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '+${_fmt(next - now, d)}',
                                      style: _ui(11, color: GameColors.emerald),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: acc.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        maxed ? 'MAX LEVEL' : 'LV $level → ${level + 1}',
                        style: _ui(10, color: acc, spacing: 0.8),
                      ),
                    ),
                  ],
                ),
                if (maxed || afford) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: Stack(
                            children: [
                              Container(
                                height: 6,
                                color: Colors.white.withValues(alpha: 0.08),
                              ),
                              FractionallySizedBox(
                                widthFactor: (level / t.maxLevel).clamp(
                                  0.0,
                                  1.0,
                                ),
                                child: Container(
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: acc,
                                    boxShadow: [
                                      BoxShadow(
                                        color: acc.withValues(alpha: 0.55),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '$level / ${t.maxLevel}',
                        style: _ui(11, color: _dim, weight: FontWeight.w600),
                      ),
                    ],
                  ),
                ] else
                  _ShortOfGold(
                    shortfall: cost - coins,
                    discount: coins >= discounted
                        ? AdOfferButton(
                            placement: AdPlacement.upgradeDiscount,
                            label: '30% off',
                            icon: Icons.local_offer,
                            tone: ButtonTone.green,
                            height: 34,
                            fontSize: 12,
                            onRewarded: () => _buy(
                              t,
                              discount: ProgressionManager.adDiscount,
                            ),
                          )
                        : null,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        _PrimaryButton(
          label: maxed ? 'MAX LEVEL' : 'UPGRADE',
          cost: maxed ? null : cost,
          enabled: !maxed && afford,
          onTap: () => _buy(t),
        ),
      ],
    );
  }
}

// ----------------------------------------------------------- health section

/// Repairs and the max-health upgrade. Opens on repairs when damaged.
class _HealthBody extends StatefulWidget {
  const _HealthBody({
    required this.ship,
    required this.accent,
    required this.onUpgraded,
  });

  final ShipDefinition ship;
  final Color accent;
  final VoidCallback onUpgraded;

  @override
  State<_HealthBody> createState() => _HealthBodyState();
}

class _HealthBodyState extends State<_HealthBody> {
  late int _i;

  @override
  void initState() {
    super.initState();
    final prog = Services.instance.profile.progression;
    final ship = widget.ship;
    _i = prog.healthOf(ship.id) < prog.statsFor(ship.id).maxHealth - 0.001
        ? 0
        : 1;
  }

  void _repair(double? amount) {
    final r = Services.instance.profile.transact(
      (p) => p.repair(widget.ship.id, amount: amount),
    );
    DockFeedback.report(
      context,
      r,
      successText: 'Ship repaired!',
      successLine: DialogueEvent.dockyardRepair,
      successSfx: Sfx.repair,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pills = _Pills(
      labels: const ['Repair', 'Max Health'],
      selected: _i,
      accent: widget.accent,
      onSelect: (k) => setState(() => _i = k),
    );
    if (_i == 1) {
      return _UpgradeBody(
        ship: widget.ship,
        accent: widget.accent,
        tracks: const [kHull],
        onUpgraded: widget.onUpgraded,
        header: pills,
      );
    }
    final prog = Services.instance.profile.progression;
    final ship = widget.ship;
    final max = prog.statsFor(ship.id).maxHealth;
    final hp = prog.healthOf(ship.id);
    final small = max * 0.25;
    final smallCost = prog.repairCost(ship.id, amount: small);
    final fullCost = prog.repairCost(ship.id);
    final full = hp >= max - 0.001;
    final coins = prog.currency.coins;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: _Card(
            accent: widget.accent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                pills,
                _CardTitle(
                  box: _LevelBox(
                    accent: widget.accent,
                    icon: Icons.build_rounded,
                  ),
                  title: 'Repair Station',
                  desc: full
                      ? 'Your hull is in perfect shape. No charge.'
                      : 'Patch the holes before you sail again.',
                ),
                const SizedBox(height: 12),
                HealthIndicator(current: hp, max: max, height: 18),
                if (!full) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: GameButton(
                          label: 'Patch +${small.round()}',
                          sublabel: '$smallCost coins',
                          icon: Icons.handyman,
                          tone: ButtonTone.wood,
                          height: 44,
                          fontSize: 13,
                          enabled: coins >= smallCost,
                          onPressed: () => _repair(small),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: AdOfferButton(
                          placement: AdPlacement.freeRepair,
                          label: 'Free +40%',
                          icon: Icons.healing,
                          tone: ButtonTone.green,
                          height: 44,
                          fontSize: 13,
                          onRewarded: () {
                            final r = Services.instance.profile.transact(
                              (p) => p.freeRepair(ship.id, 0.4),
                            );
                            DockFeedback.report(
                              context,
                              r,
                              successText: 'Ship repaired for free!',
                              successLine: DialogueEvent.dockyardRepair,
                              successSfx: Sfx.repair,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        _PrimaryButton(
          label: full ? 'FULLY REPAIRED' : 'FULL REPAIR',
          cost: full ? null : fullCost,
          enabled: !full && coins >= fullCost,
          onTap: full ? () {} : () => _repair(null),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------- weapons section

/// Which cannon fires from each side, and the way into the workshop.
class _WeaponsBody extends StatelessWidget {
  const _WeaponsBody({required this.ship});

  final ShipDefinition ship;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: _Card(
            scrolls: false,
            accent: _looks[DockSection.weapons]!.accent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _CardTitle(
                  box: const _LevelBox(
                    accent: GameColors.red,
                    icon: Icons.gps_fixed_rounded,
                  ),
                  title: 'Side Weapons',
                  desc:
                      'Tap a side to choose its cannon. ${ship.totalCannons} cannon slots on this ship.',
                ),
                const SizedBox(height: 10),
                Expanded(child: MountLoadout(ship: ship)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        _PrimaryButton(
          label: 'WORKSHOP',
          onTap: () => context.pushGame(const WeaponsWorkshopScreen()),
        ),
      ],
    );
  }
}

final GlobalKey _kDockTabs = GlobalKey(), _kWorkshop = GlobalKey();
