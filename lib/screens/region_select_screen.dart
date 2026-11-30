import 'package:flutter/material.dart';

import '../app/game_routes.dart';
import '../art/palette.dart';
import '../data/missions_data.dart';
import '../data/regions_data.dart';
import '../game/progression/progression_manager.dart';
import '../models/region_definition.dart';
import '../services/services.dart';
import '../widgets/coach/coach_tour.dart';
import '../widgets/game_button.dart';
import '../widgets/ui/game_style.dart';
import '../widgets/screen_frame.dart';
import '../widgets/stat_bar.dart';
import '../widgets/toast.dart';
import '../widgets/game_text.dart';
import '../widgets/wood_panel.dart';
import 'dockyard_screen.dart';
import 'gameplay_screen.dart';

/// Sea chart: choose an unlocked ocean region and set sail.
class RegionSelectScreen extends StatelessWidget {
  const RegionSelectScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final profile = Services.instance.profile;
    return CoachOnFirstVisit(
      id: 'seas',
      steps: [
        CoachStep(
          'This is the sea chart. Each sea is more dangerous and richer than the last. Tap Set Sail to begin your voyage!',
          target: _kFirstSea,
        ),
        const CoachStep(
          'Finish missions to unlock new seas. The sea with the MISSION badge is where your current mission is.',
        ),
      ],
      child: ScreenFrame(
        title: 'Sea Chart',
        subtitle: 'Choose a region',
        child: ListenableBuilder(
          listenable: profile,
          builder: (context, _) {
            final prog = profile.progression;
            final hp = prog.activeHealth, max = prog.activeStats.maxHealth;
            final mission = profile.missions.currentMission;
            return ListView(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
              children: [
                WoodPanel(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      GameText(
                        '${prog.activeShip.name} — ${prog.activeShip.totalCannons} cannons',
                        size: 15,
                        color: Palette.gold,
                      ),
                      const SizedBox(height: 4),
                      HealthIndicator(current: hp, max: max),
                      if (hp < max * 0.5) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Expanded(
                              child: GameText(
                                'Your ship is damaged! Repair before battle.',
                                size: 13,
                                color: Color(0xFFFFAB91),
                              ),
                            ),
                            GameButton(
                              label: 'Dockyard',
                              icon: Icons.build,
                              height: 40,
                              fontSize: 14,
                              expand: false,
                              tone: ButtonTone.blue,
                              onPressed: () =>
                                  context.pushGame(const DockyardScreen()),
                            ),
                          ],
                        ),
                      ],
                      if (mission != null) ...[
                        const SizedBox(height: 6),
                        GameText(
                          'Current mission: ${mission.title} (${regionById(mission.regionId).name})',
                          size: 13,
                          color: Palette.turquoise,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                for (final r in kRegions) ...[
                  _RegionCard(
                    key: r == kRegions.first ? _kFirstSea : null,
                    region: r,
                    unlocked: prog.isRegionUnlocked(r.id),
                    recommended: mission?.regionId == r.id,
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _RegionCard extends StatelessWidget {
  const _RegionCard({
    super.key,
    required this.region,
    required this.unlocked,
    required this.recommended,
  });

  final RegionDefinition region;
  final bool unlocked;
  final bool recommended;

  void _sail(BuildContext context) {
    final profile = Services.instance.profile;
    final r = profile.transact((p) => p.selectRegion(region.id));
    if (r != TxResult.success && r != TxResult.invalid) {
      showToast(context, kTxMessages[r]!, good: false);
      return;
    }
    context.pushGame(GameplayScreen(regionId: region.id));
  }

  @override
  Widget build(BuildContext context) {
    final req = region.requiredMissionId == null
        ? null
        : missionById(region.requiredMissionId!);
    return Opacity(
      opacity: unlocked ? 1 : 0.7,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: recommended
                ? GameColors.gold
                : GameColors.cyan.withValues(alpha: 0.35),
            width: recommended ? 2 : 1.2,
          ),
          // The region's own water colour, deepened toward navy.
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(region.shallowWater, GameColors.navy, 0.45)!,
              Color.lerp(region.deepWater, GameColors.navy, 0.7)!,
            ],
          ),
          boxShadow: [
            if (recommended)
              BoxShadow(
                color: GameColors.gold.withValues(alpha: 0.25),
                blurRadius: 18,
              ),
            const BoxShadow(
              color: Colors.black54,
              blurRadius: 10,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: Opacity(
                opacity: 0.35,
                child: CustomPaint(painter: _MiniChartPainter(region)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: GameText(
                          region.name,
                          size: 21,
                          display: true,
                          color: GameColors.white,
                        ),
                      ),
                      if (recommended)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            gradient: GameColors.goldGradient,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const GameText(
                            'MISSION',
                            size: 11,
                            color: GameColors.navy,
                            shadow: false,
                          ),
                        ),
                      const SizedBox(width: 6),
                    ],
                  ),
                  GameText(
                    region.description,
                    size: 13,
                    color: GameColors.muted,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const GameText('Danger: ', size: 12),
                      for (var i = 0; i < 5; i++)
                        Icon(
                          Icons.local_fire_department,
                          size: 16,
                          color:
                              i <
                                  ((region.index + 1) * 5 / kRegions.length)
                                      .ceil()
                              ? const Color(0xFFFF7043)
                              : Colors.white24,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  unlocked
                      ? GameButton(
                          label: 'Set Sail!',
                          icon: Icons.sailing,
                          tone: ButtonTone.gold,
                          height: 50,
                          onPressed: () => _sail(context),
                        )
                      : Row(
                          children: [
                            const Icon(Icons.lock, color: Colors.white70),
                            const SizedBox(width: 6),
                            Expanded(
                              child: GameText(
                                req == null
                                    ? 'Locked'
                                    : 'Unlock by completing: ${req.title}',
                                size: 13,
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

class _MiniChartPainter extends CustomPainter {
  _MiniChartPainter(this.region);

  final RegionDefinition region;

  @override
  void paint(Canvas canvas, Size size) {
    final sand = Paint()..color = region.sand.withValues(alpha: 0.35);
    final green = Paint()..color = region.foliage.withValues(alpha: 0.35);
    for (var i = 0; i < 6; i++) {
      final x = size.width * (0.08 + ((i * 37 + region.seed * 13) % 40) / 100);
      final y = size.height * (0.2 + ((i * 53 + region.seed * 7) % 60) / 100);
      final r = 10.0 + (i * 11 + region.seed) % 14;
      canvas.drawCircle(Offset(x, y), r, sand);
      canvas.drawCircle(Offset(x, y), r * 0.55, green);
    }
    final route = Paint()
      ..color = const Color(0x88FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final path = Path()..moveTo(size.width * 0.05, size.height * 0.85);
    path.quadraticBezierTo(
      size.width * 0.2,
      size.height * 0.3,
      size.width * 0.42,
      size.height * 0.6,
    );
    canvas.drawPath(path, route);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

final GlobalKey _kFirstSea = GlobalKey();
