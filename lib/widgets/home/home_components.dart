import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../services/localization.dart';
import '../coin_counter.dart';
import '../ui/game_style.dart';

/// Translated text; switches to the Urdu font when the text language is
/// Urdu.
class HomeText extends StatelessWidget {
  const HomeText(
    this.text, {
    super.key,
    required this.style,
    this.maxLines = 1,
    this.align,
  });

  final String text;
  final TextStyle style;
  final int maxLines;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) {
    Directionality.of(context); // rebuild on language change
    final ur = L.isUrdu;
    return Text(
      L.t(text),
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      textAlign: align,
      style: ur
          ? style.copyWith(
              fontFamily: Fonts.urdu,
              letterSpacing: 0,
              height: 1.5,
              fontSize: (style.fontSize ?? 14) * 0.92,
            )
          : style,
    );
  }
}

// ---------------------------------------------------------------- HUD

/// Gold balance in a dark capsule; the plus opens the Shop.
class CurrencyCapsule extends StatelessWidget {
  const CurrencyCapsule({super.key, required this.coins, this.onAdd});

  final int coins;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onAdd,
      semanticLabel: 'Coins ${formatNumber(coins)}',
      builder: (context, _) => Container(
        height: 40,
        padding: const EdgeInsets.fromLTRB(5, 4, 5, 4),
        decoration: BoxDecoration(
          color: GameColors.navy.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: GameColors.gold.withValues(alpha: 0.7)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: GameColors.gold.withValues(alpha: 0.45),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: const CoinIcon(size: 28),
            ),
            const SizedBox(width: 8),
            Text(
              formatNumber(coins),
              style: GameStyle.label(17, color: GameColors.goldLight),
            ),
            if (onAdd != null) ...[
              const SizedBox(width: 8),
              Container(
                width: 24,
                height: 24,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: GameColors.goldGradient,
                ),
                child: const Icon(Icons.add, size: 18, color: GameColors.navy),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Captain level with a cyan-to-gold experience bar.
class CaptainCapsule extends StatelessWidget {
  const CaptainCapsule({
    super.key,
    required this.level,
    required this.progress,
    this.name = '',
  });

  /// The player's name; shown instead of the "CAPTAIN LEVEL" label.
  final String name;

  final int level;

  /// 0..1 towards the next level.
  final double progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
      decoration: BoxDecoration(
        color: GameColors.navy.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: GameColors.cyan.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: GameColors.midnight,
              border: Border.all(color: GameColors.cyan, width: 1.5),
            ),
            child: Text('$level', style: GameStyle.label(16)),
          ),
          const SizedBox(width: 8),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HomeText(
                name.isEmpty ? 'CAPTAIN LEVEL' : name,
                style: GameStyle.body(
                  10,
                  color: GameColors.white,
                  weight: FontWeight.w800,
                ).copyWith(letterSpacing: 0.8),
              ),
              const SizedBox(height: 4),
              SizedBox(
                width: 78,
                child: SlimBar(
                  value: progress,
                  height: 5,
                  gradient: const LinearGradient(
                    colors: [GameColors.cyan, GameColors.gold],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Rounded progress bar that animates to its value.
class SlimBar extends StatelessWidget {
  const SlimBar({
    super.key,
    required this.value,
    required this.gradient,
    this.height = 6,
  });

  final double value;
  final Gradient gradient;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(height),
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: value.clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (_, v, _) => FractionallySizedBox(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: v,
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: gradient,
              borderRadius: BorderRadius.circular(height),
            ),
          ),
        ),
      ),
    );
  }
}

// -------------------------------------------------------- progress card

/// Current ship, hull, kills and objective at a glance.
class PlayerProgressCard extends StatelessWidget {
  const PlayerProgressCard({
    super.key,
    required this.shipName,
    required this.health,
    required this.maxHealth,
    required this.sunk,
    required this.objective,
    required this.objectiveProgress,
    required this.objectiveTarget,
    required this.missionsDone,
    required this.missionsTotal,
  });

  final String shipName;
  final double health;
  final double maxHealth;
  final int sunk;
  final String? objective;
  final int objectiveProgress;
  final int objectiveTarget;
  final int missionsDone;
  final int missionsTotal;

  @override
  Widget build(BuildContext context) {
    final hpFrac = maxHealth <= 0 ? 0.0 : health / maxHealth;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: GameStyle.panel(accent: GameColors.cyan, accentAlpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const _IconDot(icon: Icons.sailing, color: GameColors.gold),
              const SizedBox(width: 10),
              Expanded(
                child: HomeText(
                  shipName,
                  style: GameStyle.label(18, color: GameColors.goldLight),
                ),
              ),
              const Icon(
                Icons.local_fire_department,
                color: Color(0xFFFF7A45),
                size: 18,
              ),
              const SizedBox(width: 4),
              HomeText('Sunk', style: GameStyle.body(13)),
              const SizedBox(width: 6),
              Text('$sunk', style: GameStyle.label(17)),
            ],
          ),
          const SizedBox(height: 10),
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: double.infinity,
                child: SlimBar(
                  value: hpFrac,
                  height: 16,
                  gradient: LinearGradient(
                    colors: hpFrac < 0.3
                        ? const [Color(0xFFB71C1C), GameColors.red]
                        : const [Color(0xFFE53935), Color(0xFFFF7461)],
                  ),
                ),
              ),
              Text(
                '${health.round()} / ${maxHealth.round()}',
                style:
                    GameStyle.body(
                      12,
                      color: GameColors.white,
                      weight: FontWeight.w800,
                    ).copyWith(
                      shadows: const [
                        Shadow(blurRadius: 3, color: Colors.black),
                      ],
                    ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const _IconDot(icon: Icons.flag_rounded, color: GameColors.teal),
              const SizedBox(width: 10),
              Expanded(
                child: HomeText(
                  objective ?? 'All missions complete!',
                  style: GameStyle.label(15, color: GameColors.white),
                ),
              ),
              if (objective != null)
                Text(
                  '$objectiveProgress / $objectiveTarget',
                  style: GameStyle.label(14, color: GameColors.teal),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SlimBar(
                  value: objectiveTarget <= 0
                      ? 1
                      : objectiveProgress / objectiveTarget,
                  height: 5,
                  gradient: const LinearGradient(
                    colors: [GameColors.teal, GameColors.cyan],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              HomeText(
                'Missions $missionsDone/$missionsTotal',
                style: GameStyle.body(11),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _IconDot extends StatelessWidget {
  const _IconDot({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 30,
    height: 30,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: color.withValues(alpha: 0.14),
      border: Border.all(color: color.withValues(alpha: 0.6)),
    ),
    child: Icon(icon, size: 17, color: color),
  );
}

// ------------------------------------------------------------- buttons

/// The big gold Start Game button.
class PrimaryActionButton extends StatelessWidget {
  const PrimaryActionButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon = Icons.play_arrow_rounded,
  });

  final String label;
  final VoidCallback onTap;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      builder: (context, down) => AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: 62,
        decoration: BoxDecoration(
          gradient: GameColors.goldGradient,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFFFF1C4), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: GameColors.gold.withValues(alpha: down ? 0.65 : 0.38),
              blurRadius: down ? 26 : 18,
            ),
            const BoxShadow(
              color: Color(0x88000000),
              blurRadius: 8,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Glossy top highlight.
            Positioned(
              left: 10,
              right: 10,
              top: 4,
              height: 22,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: 0.45),
                      Colors.white.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            // Icon and label centred together across the button.
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: GameColors.navy.withValues(alpha: 0.14),
                          border: Border.all(
                            color: GameColors.navy.withValues(alpha: 0.25),
                          ),
                        ),
                        // The play triangle's visual centre sits left of its
                        // box; nudge it so it looks centred in the circle.
                        child: Transform.translate(
                          offset: const Offset(1.5, 0),
                          child: Icon(icon, size: 32, color: GameColors.navy),
                        ),
                      ),
                      const SizedBox(width: 14),
                      HomeText(
                        label,
                        style: GameStyle.label(
                          25,
                          color: GameColors.navy,
                        ).copyWith(letterSpacing: 1.2),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A destination in the home menu grid.
class MenuCard extends StatelessWidget {
  const MenuCard({
    super.key,
    required this.label,
    required this.icon,
    required this.accent,
    required this.onTap,
    this.subtitle,
  });

  final String label;
  final String? subtitle;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      builder: (context, down) => AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration:
            GameStyle.panel(
              accent: accent,
              accentAlpha: down ? 0.95 : 0.45,
              radius: 16,
            ).copyWith(
              boxShadow: [
                if (down)
                  BoxShadow(
                    color: accent.withValues(alpha: 0.4),
                    blurRadius: 18,
                  ),
                const BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 10,
                  offset: Offset(0, 4),
                ),
              ],
            ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    accent.withValues(alpha: 0.35),
                    accent.withValues(alpha: 0.10),
                  ],
                ),
                border: Border.all(color: accent.withValues(alpha: 0.55)),
              ),
              child: Icon(icon, color: accent, size: 24),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  HomeText(label, style: GameStyle.label(16)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 3),
                    HomeText(subtitle!, style: GameStyle.body(11)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-width, low-key exit button.
class ExitButton extends StatelessWidget {
  const ExitButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      semanticLabel: 'Exit',
      builder: (context, down) => Container(
        height: 46,
        decoration: BoxDecoration(
          color: GameColors.red.withValues(alpha: down ? 0.22 : 0.10),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: GameColors.red.withValues(alpha: 0.55)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.logout_rounded, color: GameColors.red, size: 20),
            const SizedBox(width: 8),
            HomeText('Exit', style: GameStyle.label(16, color: GameColors.red)),
          ],
        ),
      ),
    );
  }
}
