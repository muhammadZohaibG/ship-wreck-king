import 'package:flutter/foundation.dart';

import '../data/ocean_graph.dart';
import '../models/region_definition.dart';
import 'mission_guide.dart' show GuideToast;
import 'missions/mission_manager.dart';

/// Touch input written by Flutter widgets and read by the game loop.
class PlayerInput {
  /// Joystick vector, each axis -1..1, magnitude <= 1.
  double moveX = 0;
  double moveY = 0;
  bool fireHeld = false;
  bool specialRequested = false;

  void reset() {
    moveX = 0;
    moveY = 0;
    fireHeld = false;
    specialRequested = false;
  }
}

enum GamePhase { playing, paused, victory, defeat }

/// What the current mission sends the captain toward, shown as a picture so
/// no reading is needed.
enum GuideKind { sail, enemy, treasure, harbor, boss }

class TargetInfo {
  const TargetInfo(this.name, this.fraction, this.isBoss);

  final String name;
  final double fraction;
  final bool isBoss;

  @override
  bool operator ==(Object other) =>
      other is TargetInfo &&
      other.name == name &&
      (other.fraction - fraction).abs() < 0.004 &&
      other.isBoss == isBoss;

  @override
  int get hashCode => Object.hash(name, (fraction * 250).round(), isBoss);
}

/// A short message across the top of the battle (entering faction waters,
/// an ally turning hostile).
/// A ship passing through a cloud gate into [toRegionId], arriving at its
/// [arrivalSide] edge.
class GateCrossing {
  const GateCrossing(this.toRegionId, this.arrivalSide);

  final String toRegionId;
  final Compass arrivalSide;
}

class BannerInfo {
  BannerInfo(this.text, {this.danger = false});

  final String text;
  final bool danger;
}

class SortieSummary {
  const SortieSummary({
    required this.kills,
    required this.coins,
    required this.treasures,
    this.completions = const [],
    this.unlockedRegions = const [],
  });

  final int kills;
  final int coins;
  final int treasures;
  final List<MissionCompletion> completions;
  final List<RegionDefinition> unlockedRegions;

  SortieSummary withCoins(int coins) => SortieSummary(
    kills: kills,
    coins: coins,
    treasures: treasures,
    completions: completions,
    unlockedRegions: unlockedRegions,
  );
}

/// Values the Flutter HUD observes. Updated by the game only on change, so
/// widgets rebuild rarely instead of every frame.
class GameHudState {
  final ValueNotifier<double> health = ValueNotifier(1);
  final ValueNotifier<double> maxHealth = ValueNotifier(1);
  final ValueNotifier<int> coins = ValueNotifier(0);
  final ValueNotifier<int> level = ValueNotifier(1);
  final ValueNotifier<String> missionTitle = ValueNotifier('');
  final ValueNotifier<String> missionProgress = ValueNotifier('');

  /// Current mission done, 0..1, and its one-line objective.
  final ValueNotifier<double> missionFraction = ValueNotifier(0);
  final ValueNotifier<String> missionObjective = ValueNotifier('');

  /// What the golden guide arrow is pointing at.
  final ValueNotifier<GuideKind> missionGuide = ValueNotifier(GuideKind.sail);

  /// Hint and direction toast shown when the mission card is tapped.
  final ValueNotifier<GuideToast?> guideToast = ValueNotifier(null);

  /// Progress to the next captain level, 0..1.
  final ValueNotifier<double> xp = ValueNotifier(0);
  final ValueNotifier<TargetInfo?> target = ValueNotifier(null);
  final ValueNotifier<TargetInfo?> boss = ValueNotifier(null);
  final ValueNotifier<GamePhase> phase = ValueNotifier(GamePhase.playing);
  final ValueNotifier<bool> canDock = ValueNotifier(false);
  final ValueNotifier<double> reload = ValueNotifier(1);
  final ValueNotifier<double> special = ValueNotifier(1);
  final ValueNotifier<bool> critical = ValueNotifier(false);

  /// Ticks ~10x per second for the radar.
  final ValueNotifier<int> radarTick = ValueNotifier(0);

  /// Increments on each hit taken, to flash the screen edge.
  final ValueNotifier<int> damagePulse = ValueNotifier(0);

  final ValueNotifier<BannerInfo?> banner = ValueNotifier(null);

  /// Set when the ship sails through a cloud gate: the screen then moves on
  /// to the next ocean.
  final ValueNotifier<GateCrossing?> gateTravel = ValueNotifier(null);

  /// Day or night at sea (for the HUD's sun/moon badge).
  final ValueNotifier<bool> isNight = ValueNotifier(false);

  SortieSummary? summary;

  void dispose() {
    for (final n in [
      health,
      maxHealth,
      coins,
      level,
      missionTitle,
      missionProgress,
      missionFraction,
      missionObjective,
      missionGuide,
      guideToast,
      xp,
      target,
      boss,
      phase,
      canDock,
      gateTravel,
      reload,
      special,
      critical,
      radarTick,
      damagePulse,
      banner,
      isNight,
    ]) {
      n.dispose();
    }
  }
}
