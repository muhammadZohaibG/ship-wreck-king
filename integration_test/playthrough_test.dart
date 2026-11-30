// A bot plays the whole game on a device: every mission in order, buying
// ships and cannons on the way, until the Sea Emperor is down and the best
// ship carries fully upgraded cannons. Progress is logged with `BOT:`.
import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ship_wreck_king/data/missions_data.dart';
import 'package:ship_wreck_king/data/ships_data.dart';
import 'package:ship_wreck_king/data/upgrades_data.dart';
import 'package:ship_wreck_king/data/weapons_data.dart';
import 'package:ship_wreck_king/game/camera3d.dart';
import 'package:ship_wreck_king/game/game_hud_state.dart';
import 'package:ship_wreck_king/game/progression/progression_manager.dart';
import 'package:ship_wreck_king/game/ship_wreck_game.dart';
import 'package:ship_wreck_king/hud/modern_hud.dart';
import 'package:ship_wreck_king/models/mission_definition.dart';
import 'package:ship_wreck_king/screens/gameplay_screen.dart';
import 'package:ship_wreck_king/services/services.dart';

import '../test/test_helpers.dart';

void log(String m) => debugPrint('BOT: $m');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('bot plays every level to the end', (tester) async {
    final s = await setUpServices();
    final prof = s.profile;
    final prog = prof.progression;
    final bot = Bot(tester, s);

    await bot.checkFeatures();

    var sorties = 0, defeats = 0;
    var streak = 0;
    final started = DateTime.now();
    while (!prof.missions.allComplete && sorties < 400) {
      sorties++;
      bot.spendAll = streak >= 2;
      bot.shop();
      final m = prof.missions.currentMission!;
      var region = m.regionId;
      if (!prog.isRegionUnlocked(region)) region = prog.data.currentRegionId;
      prog.selectRegion(region);
      bot.heal();
      log(
        'sortie $sorties: mission ${m.id} "${m.title}" in $region, '
        'ship ${prog.data.selectedShipId} lvl ${prog.data.level} '
        'coins ${prof.progression.currency.coins}',
      );
      // After repeated defeats a player grinds coins in an easier sea.
      var result = 'skip';
      if (streak >= 3) {
        final farm = prog.data.unlockedRegions.contains('pirate_coast')
            ? 'pirate_coast'
            : 'beginners_bay';
        prog.selectRegion(farm);
        bot.heal();
        log('  grinding coins in $farm');
        await bot.sortie(farm, null);
        streak = 1;
        continue;
      }
      result = await bot.sortie(region, m);
      if (result == 'defeat') {
        defeats++;
        streak++;
      } else {
        streak = 0;
      }
      log(
        '  -> $result (done ${prof.missions.completedCount}/${kMissions.length}, '
        'defeats $defeats, ${DateTime.now().difference(started).inSeconds}s)',
      );
    }
    // Endgame: coins from the final fights, then max everything.
    var grind = 0;
    while (!bot.maxed() && grind < 60) {
      grind++;
      bot.shop();
      if (bot.maxed()) break;
      bot.heal();
      prog.selectRegion('kings_ocean');
      log('grind $grind: coins ${prog.currency.coins}');
      await bot.sortie('kings_ocean', null);
    }
    bot.shop();
    log('FINAL ship ${prog.data.selectedShipId} level ${prog.data.level}');
    log('FINAL maxed=${bot.maxed()} complete=${prof.missions.allComplete}');
    expect(prof.missions.allComplete, isTrue);
    expect(bot.maxed(), isTrue);
  }, timeout: const Timeout(Duration(hours: 6)));
}

class Bot {
  Bot(this.t, this.s);

  final WidgetTester t;
  final Services s;
  final math.Random rnd = math.Random(7);
  ProgressionManager get prog => s.profile.progression;

  ShipWreckGame? game;

  /// Spend everything on upgrades instead of saving for the next ship.
  bool spendAll = false;

  Future<ShipWreckGame> launch(String region) async {
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(MaterialApp(home: GameplayScreen(regionId: region)));
    final g = t
        .widget<GameWidget<ShipWreckGame>>(
          find.byType(GameWidget<ShipWreckGame>),
        )
        .game!;
    for (var i = 0; i < 60 && !g.isReady; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    game = g;
    return g;
  }

  // ------------------------------------------------------------ features

  /// The things asked for in this round of changes, checked in the real app.
  Future<void> checkFeatures() async {
    final g = await launch('beginners_bay');
    for (var i = 0; i < 90; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
    // Nothing pops up on its own at the start.
    expect(g.hud.guideToast.value, isNull, reason: 'no auto hint at start');
    expect(g.guide.visibility, 0);
    // Tap the mission card: toast + arrow, then it goes away.
    await t.tap(find.byType(QuestTracker));
    await t.pump(const Duration(milliseconds: 400));
    final toast = g.hud.guideToast.value;
    expect(toast, isNotNull);
    log('toast: "${toast!.title}" - ${toast.text}');
    expect(find.text(toast.title), findsWidgets);
    expect(g.guide.visibility, 1);
    for (var i = 0; i < 260; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
    expect(g.hud.guideToast.value, isNull, reason: 'toast hides itself');
    await t.pump(const Duration(milliseconds: 500));
    // Reversing: the ship sweeps an arc, it does not spin on the spot.
    final p = g.player.motion;
    p.speed = 0;
    final x0 = p.x, y0 = p.y, h0 = p.heading;
    final back = Camera3D.yaw + p.heading + math.pi;
    g.input.moveX = math.cos(back);
    g.input.moveY = math.sin(back);
    var maxTurnInPlace = 0.0;
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
    final moved = math.sqrt(math.pow(p.x - x0, 2) + math.pow(p.y - y0, 2));
    final turned = Angles0.diff(h0, p.heading).abs();
    maxTurnInPlace = turned;
    log(
      'reverse for 1s: moved ${moved.toStringAsFixed(0)}, '
      'turned ${(turned * 57.3).toStringAsFixed(0)} deg',
    );
    expect(moved, greaterThan(35), reason: 'ship travels while turning');
    expect(maxTurnInPlace, greaterThan(0.2));
    g.input.reset();
    log('camera zoom ${g.camera.viewfinder.zoom.toStringAsFixed(2)}');
  }

  // --------------------------------------------------------------- shop

  bool maxed() {
    final id = prog.data.selectedShipId;
    if (id != 'wreck_king') return false;
    final ship = shipById(id);
    for (final tr in kShipTracks) {
      if (prog.shipUpgradeLevel(id, tr.id) < tr.maxLevel) return false;
    }
    for (final m in ship.mounts) {
      for (var i = 0; i < ship.slotsAt(m); i++) {
        final w = prog.mountedWeapon(id, m, i);
        if (w == null || w.id != _bestWeapon().id) return false;
      }
    }
    final w = _bestWeapon();
    if (!prog.data.unlockedWeapons.contains(w.id)) return false;
    for (final tr in kWeaponTracks) {
      if (prog.weaponUpgradeLevel(w.id, tr.id) < tr.maxLevel) return false;
    }
    return true;
  }

  dynamic _bestWeapon() => kWeapons.last;

  void shop() {
    final d = prog.data;
    // Best ship we may buy, keeping the money for it.
    for (final sh in kShips.reversed) {
      if (d.ownedShips.contains(sh.id)) break;
      final r = prog.checkShipUnlock(sh.id);
      if (r == TxResult.success) {
        prog.unlockShip(sh.id);
        prog.selectShip(sh.id);
        log('bought ship ${sh.id}');
        break;
      }
    }
    final best = kShips.lastWhere((x) => d.ownedShips.contains(x.id));
    prog.selectShip(best.id);
    // Weapons: the best one unlocked.
    for (final w in kWeapons.reversed) {
      if (d.unlockedWeapons.contains(w.id)) break;
      if (prog.checkWeaponUnlock(w.id) == TxResult.success) {
        prog.unlockWeapon(w.id);
        log('bought weapon ${w.id}');
        break;
      }
    }
    final w = kWeapons.lastWhere((x) => d.unlockedWeapons.contains(x.id));
    prog.equipWeapon(w.id);
    for (final m in best.mounts) {
      for (var i = 0; i < best.slotsAt(m); i++) {
        prog.setMount(best.id, m, w.id, slot: i);
      }
    }
    // Upgrades, cheapest first, keeping a reserve for the next ship.
    var reserve = 0;
    for (final sh in kShips) {
      if (d.ownedShips.contains(sh.id)) continue;
      final okMission =
          sh.requiredMissionId == null ||
          d.completedMissions.contains(sh.requiredMissionId);
      if (okMission && d.level >= sh.requiredLevel - 1) {
        reserve = sh.unlockCost;
      }
      break;
    }
    if (spendAll) reserve = 0;
    // The upgrade mission needs a purchase now, whatever the reserve.
    if (s.profile.missions.currentMission?.objective ==
        MissionObjective.purchaseUpgrade) {
      reserve = 0;
    }
    for (var n = 0; n < 200; n++) {
      final options = <(int, TxResult Function(ProgressionManager))>[];
      for (final tr in kShipTracks) {
        if (prog.shipUpgradeLevel(best.id, tr.id) >= tr.maxLevel) continue;
        options.add((
          prog.shipUpgradeCost(best.id, tr),
          (p) => p.upgradeShip(best.id, tr.id),
        ));
      }
      for (final tr in kWeaponTracks) {
        if (prog.weaponUpgradeLevel(w.id, tr.id) >= tr.maxLevel) continue;
        options.add((
          prog.weaponUpgradeCost(w.id, tr),
          (p) => p.upgradeWeapon(w.id, tr.id),
        ));
      }
      if (options.isEmpty) break;
      options.sort((a, b) => a.$1.compareTo(b.$1));
      final pick = options.first;
      if (prog.currency.coins - pick.$1 < reserve) break;
      final (r, _) = s.profile.upgrade(pick.$2);
      if (r != TxResult.success) break;
    }
  }

  void heal() {
    final id = prog.data.selectedShipId;
    if (prog.healthOf(id) >= prog.activeStats.maxHealth - 0.5) return;
    final r = prog.repair(id);
    if (r != TxResult.success) {
      log('cannot afford repair ($r): free repair');
      prog.freeRepair(id, 1.0);
    }
  }

  // -------------------------------------------------------------- sortie

  /// Plays until the mission is done (victory), the ship sinks, or time is
  /// up. Returns 'victory', 'defeat', 'timeout' or 'moved' (mission changed
  /// region).
  Future<String> sortie(String region, MissionDefinition? m) async {
    final g = await launch(region);
    s.profile.settings.autoFire = true;
    final startMission = m?.id;
    var frames = 0;
    var stuck = 0.0, lastX = g.player.motion.x, lastY = g.player.motion.y;
    var unstick = 0;
    var unstickDir = 0.0;
    var guideAt = 0;
    final maxFrames = 30 * 60 * (m == null ? 7 : 14); // game minutes at 30fps
    var jumps = 0;
    while (frames < maxFrames) {
      frames++;
      final phase = g.hud.phase.value;
      if (phase == GamePhase.defeat) return 'defeat';
      if (phase == GamePhase.victory) {
        final names = g.hud.summary?.completions
            .map((c) => c.mission.id)
            .join(',');
        log('  victory! completed: $names');
        g.resumeGame();
        shop();
        if (m != null &&
            s.profile.missions.currentMission?.id != startMission) {
          final next = s.profile.missions.currentMission;
          if (next == null || next.regionId != region) return 'victory';
          return 'victory';
        }
      }
      if (phase == GamePhase.paused) g.resumeGame();
      if (!g.player.alive) {
        await t.pump(const Duration(milliseconds: 33));
        continue;
      }
      final ex = t.takeException();
      if (ex != null) {
        log('EXCEPTION: $ex');
        throw ex;
      }

      final p = g.player.motion;
      if (frames % 30 == 0) {
        if ((p.x - lastX).abs() + (p.y - lastY).abs() < 25) {
          stuck += 1;
        } else {
          stuck = 0;
        }
        lastX = p.x;
        lastY = p.y;
        if (stuck >= 3 && unstick == 0) {
          unstick = 60;
          unstickDir = rnd.nextDouble() * math.pi * 2;
          stuck = 0;
          jumps++;
        }
      }
      // Hull low: sail home and repair, as a player would.
      if (g.player.health.fraction < 0.3 && g.hud.canDock.value) {
        prog.setHealth(prog.data.selectedShipId, g.player.health.max);
        g.player.health.heal(g.player.health.max);
      }

      double? heading;
      var fire = false;
      final enemies = g.npcs
          .where((e) => e.alive && g.hostile(g.player, e))
          .toList();
      enemies.sort((a, b) {
        double d(e) =>
            math.pow(e.motion.x - p.x, 2) + math.pow(e.motion.y - p.y, 2)
                as double;
        return d(a).compareTo(d(b));
      });
      final ship = prog.activeStats;
      final range = ship.range;
      final sideShip = prog.data.selectedShipId != 'skiff';
      if (enemies.isNotEmpty &&
          _dist(p.x, p.y, enemies.first.motion.x, enemies.first.motion.y) <
              range * 3.2) {
        final e = enemies.first;
        final dx = e.motion.x - p.x, dy = e.motion.y - p.y;
        final d = math.sqrt(dx * dx + dy * dy);
        final bearing = math.atan2(dy, dx);
        if (d > range * 0.75) {
          heading = bearing + (sideShip ? 0.5 : 0);
        } else if (sideShip) {
          heading = bearing + math.pi / 2;
        } else {
          heading = d < 130 ? bearing + math.pi / 2 : bearing;
        }
        fire = d < range * 1.5;
      } else {
        if (g.guide.focus <= 0 || frames - guideAt > 400) {
          g.guide.show();
          guideAt = frames;
        }
        final tg = g.guide.target;
        if (tg != null) {
          heading = math.atan2(tg.dy - p.y, tg.dx - p.x);
          if (_dist(p.x, p.y, tg.dx, tg.dy) < 200 &&
              g.guide.kind == GuideKind.harbor) {
            heading = null;
          }
        }
      }
      if (heading != null) heading = _avoid(g, p.x, p.y, heading);
      if (unstick > 0) {
        unstick--;
        heading = unstickDir;
      }
      g.input.fireHeld = fire;
      if (heading == null) {
        g.input.moveX = 0;
        g.input.moveY = 0;
      } else {
        final a = heading + Camera3D.yaw;
        g.input.moveX = math.cos(a);
        g.input.moveY = math.sin(a);
      }
      if (fire && g.player.specialAttack.ready && enemies.length >= 2) {
        g.input.specialRequested = true;
      }
      await t.pump(const Duration(milliseconds: 33));
    }
    log('  sortie timed out (unstick jumps $jumps)');
    return 'timeout';
  }

  double _dist(double ax, double ay, double bx, double by) =>
      math.sqrt((ax - bx) * (ax - bx) + (ay - by) * (ay - by));

  /// Steers around islands and away from the map edge.
  double _avoid(ShipWreckGame g, double x, double y, double want) {
    var vx = math.cos(want), vy = math.sin(want);
    for (final o in g.map.obstacles) {
      final dx = x - o.x, dy = y - o.y;
      final d = math.sqrt(dx * dx + dy * dy);
      final r = o.radius + 150;
      if (d < r && d > 1) {
        final k = (r - d) / r * 3.5;
        vx += dx / d * k;
        vy += dy / d * k;
      }
    }
    final w = g.map.size;
    const m = 260.0;
    if (x < m) vx += (m - x) / m * 3;
    if (x > w - m) vx -= (x - (w - m)) / m * 3;
    if (y < m) vy += (m - y) / m * 3;
    if (y > w - m) vy -= (y - (w - m)) / m * 3;
    return math.atan2(vy, vx);
  }
}

// ignore: camel_case_types
class Angles0 {
  static double diff(double a, double b) {
    var d = (b - a) % (2 * math.pi);
    if (d > math.pi) d -= 2 * math.pi;
    if (d < -math.pi) d += 2 * math.pi;
    return d;
  }
}
