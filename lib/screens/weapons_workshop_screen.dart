import 'package:flutter/material.dart';

import '../art/palette.dart';
import '../data/dialogue_data.dart';
import '../data/upgrades_data.dart';
import '../data/weapons_data.dart';
import '../game/progression/progression_manager.dart';
import '../game/ships/ship_stats.dart';
import '../models/ship_definition.dart';
import '../models/weapon_definition.dart';
import '../services/audio_manager.dart';
import '../services/services.dart';
import '../widgets/coach/coach_tour.dart';
import '../widgets/coin_counter.dart';
import '../widgets/game_button.dart';
import '../widgets/screen_frame.dart';
import '../widgets/upgrade_card.dart';
import '../widgets/game_text.dart';
import '../widgets/wood_panel.dart';
import 'dock_feedback.dart';

/// Unlock, equip and upgrade cannon types.
class WeaponsWorkshopScreen extends StatefulWidget {
  const WeaponsWorkshopScreen({super.key});

  @override
  State<WeaponsWorkshopScreen> createState() => _WeaponsWorkshopScreenState();
}

class _WeaponsWorkshopScreenState extends State<WeaponsWorkshopScreen> {
  String? _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = Services.instance.profile.data.equippedWeaponId;
  }

  @override
  Widget build(BuildContext context) {
    final profile = Services.instance.profile;
    return CoachOnFirstVisit(
      id: 'workshop',
      steps: [
        CoachStep(
          'Each cannon has its own damage, reload and range. Upgrade the ones you use, or buy new types.',
          target: _kFirstGun,
        ),
        const CoachStep(
          'Tap Mount on ship to choose which side fires it: front, back, left or right.',
        ),
      ],
      child: ScreenFrame(
        title: 'Weapons Workshop',
        showSubtitles: true,
        child: ListenableBuilder(
          listenable: profile,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 70),
            children: [
              for (final w in kWeapons) ...[
                _WeaponCard(
                  key: w == kWeapons.first ? _kFirstGun : null,
                  weapon: w,
                  expanded: _expanded == w.id,
                  onToggle: () => setState(
                    () => _expanded = _expanded == w.id ? null : w.id,
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _WeaponCard extends StatelessWidget {
  const _WeaponCard({
    super.key,
    required this.weapon,
    required this.expanded,
    required this.onToggle,
  });

  final WeaponDefinition weapon;
  final bool expanded;
  final VoidCallback onToggle;

  static String trackValue(
    WeaponDefinition w,
    Map<String, int> up,
    String track,
  ) {
    return switch (track) {
      'damage' => ShipStats.upgradedDamage(w, up).toStringAsFixed(1),
      'reload' => '${ShipStats.upgradedReload(w, up).toStringAsFixed(2)}s',
      'range' => ShipStats.upgradedRange(w, up).round().toString(),
      _ => '',
    };
  }

  @override
  Widget build(BuildContext context) {
    final profile = Services.instance.profile;
    final prog = profile.progression;
    final unlocked = profile.data.unlockedWeapons.contains(weapon.id);
    final ship = prog.activeShip;
    final mountedOn = [
      for (final m in ship.mounts)
        for (var i = 0; i < ship.slotsAt(m); i++)
          if (prog.mountedWeapon(ship.id, m, i)?.id == weapon.id)
            slotLabel(ship, m, i),
    ];
    final check = prog.checkWeaponUnlock(weapon.id);
    final ups = prog.weaponUpgradesOf(weapon.id);

    return WoodPanel(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            onTap: unlocked ? onToggle : null,
            behavior: HitTestBehavior.opaque,
            child: Row(
              children: [
                CustomPaint(
                  size: const Size(64, 48),
                  painter: _CannonPainter(weapon, unlocked),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GameText(
                        weapon.name,
                        size: 18,
                        color: Palette.gold,
                        weight: FontWeight.w800,
                      ),
                      GameText(weapon.description, size: 12),
                    ],
                  ),
                ),
                if (unlocked)
                  Icon(
                    expanded ? Icons.expand_less : Icons.expand_more,
                    color: Palette.parchment,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 6,
            runSpacing: 4,
            children: [
              _chip(
                'Damage',
                '${trackValue(weapon, ups, 'damage')}×${weapon.shots}',
              ),
              _chip('Reload', trackValue(weapon, ups, 'reload')),
              _chip('Range', trackValue(weapon, ups, 'range')),
              _chip('Speed', weapon.projectileSpeed.round().toString()),
              if (weapon.splashRadius > 0)
                _chip('Blast', weapon.splashRadius.round().toString()),
              if (weapon.effect.burns)
                _chip(
                  'Fire',
                  '${weapon.effect.burnDps.round()}/s × ${weapon.effect.burnSeconds.round()}s',
                ),
              if (weapon.effect.slows)
                _chip(
                  'Slow',
                  '-${(weapon.effect.slow * 100).round()}% × ${weapon.effect.slowSeconds.round()}s',
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (unlocked) ...[
            if (mountedOn.isNotEmpty)
              GameText(
                '✓ Mounted: ${mountedOn.join(', ')}',
                size: 14,
                color: Palette.health,
                align: TextAlign.center,
              ),
            GameButton(
              label: 'Mount on ship',
              icon: Icons.add_location_alt,
              tone: ButtonTone.blue,
              height: 44,
              fontSize: 15,
              onPressed: () => _chooseMount(context, weapon),
            ),
          ] else ...[
            if (check == TxResult.levelTooLow)
              GameText(
                '🔒 Requires captain level ${weapon.requiredLevel}',
                size: 13,
                color: const Color(0xFFFFAB91),
                align: TextAlign.center,
              ),
            GameButton(
              label: 'Buy',
              sublabel: '${formatNumber(weapon.unlockCost)} coins',
              icon: Icons.lock_open,
              tone: check == TxResult.success
                  ? ButtonTone.gold
                  : ButtonTone.wood,
              enabled: check == TxResult.success,
              height: 44,
              fontSize: 15,
              onPressed: () {
                final r = profile.transact((p) => p.unlockWeapon(weapon.id));
                DockFeedback.report(
                  context,
                  r,
                  successText: '${weapon.name} unlocked!',
                  successLine: DialogueEvent.unlockWeapon,
                  successSfx: Sfx.unlock,
                );
              },
            ),
          ],
          if (unlocked && expanded) ...[
            const SizedBox(height: 10),
            for (final t in kWeaponTracks)
              Builder(
                builder: (context) {
                  final level = prog.weaponUpgradeLevel(weapon.id, t.id);
                  final cost = prog.weaponUpgradeCost(weapon.id, t);
                  final next = level < t.maxLevel
                      ? trackValue(weapon, {...ups, t.id: level + 1}, t.id)
                      : null;
                  return UpgradeCard(
                    title: t.name,
                    description: t.description,
                    level: level,
                    maxLevel: t.maxLevel,
                    current: trackValue(weapon, ups, t.id),
                    next: next,
                    cost: cost,
                    affordable: prog.currency.canAfford(cost),
                    icon: Icons.gps_fixed,
                    onUpgrade: () {
                      final (r, done) = profile.upgrade(
                        (p) => p.upgradeWeapon(weapon.id, t.id),
                      );
                      DockFeedback.report(
                        context,
                        r,
                        successText: '${weapon.name}: ${t.name} improved!',
                        successLine: DialogueEvent.dockyardUpgrade,
                        completions: done,
                      );
                    },
                    coins: prog.currency.coins,
                    onAdUpgrade: () {
                      final (r, done) = profile.upgrade(
                        (p) => p.upgradeWeapon(
                          weapon.id,
                          t.id,
                          discount: ProgressionManager.adDiscount,
                        ),
                      );
                      DockFeedback.report(
                        context,
                        r,
                        successText: '${weapon.name}: ${t.name} improved!',
                        successLine: DialogueEvent.dockyardUpgrade,
                        completions: done,
                      );
                    },
                  );
                },
              ),
          ],
        ],
      ),
    );
  }

  static Widget _chip(String label, String value) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: Colors.black26,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Palette.goldLight,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
        const SizedBox(width: 4),
        GameText(label, size: 11),
      ],
    ),
  );
}

class _CannonPainter extends CustomPainter {
  _CannonPainter(this.w, this.unlocked);

  final WeaponDefinition w;
  final bool unlocked;

  @override
  void paint(Canvas canvas, Size size) {
    final metal = unlocked
        ? (w.tier >= 5
              ? Palette.gold
              : w.tier >= 3
              ? const Color(0xFF8D99A6)
              : const Color(0xFF3E3E3E))
        : const Color(0xFF555555);
    final barrels = w.shots.clamp(1, 3);
    for (var i = 0; i < barrels; i++) {
      final y = size.height * 0.42 + (i - (barrels - 1) / 2) * 9;
      final len = size.width * (w.tier == 1 || w.tier == 4 ? 0.78 : 0.68);
      final thick = w.tier == 1 || w.tier == 4 ? 12.0 : 8.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(6, y - thick / 2, len, thick),
          const Radius.circular(4),
        ),
        Paint()..color = metal,
      );
      canvas.drawCircle(
        Offset(6 + len, y),
        thick / 2 + 1,
        Paint()..color = Color.lerp(metal, Colors.black, 0.3)!,
      );
    }
    canvas.drawRect(
      Rect.fromLTWH(4, size.height * 0.55, size.width * 0.5, 9),
      Paint()..color = Palette.wood,
    );
    for (final x in [12.0, size.width * 0.45]) {
      canvas.drawCircle(
        Offset(x, size.height * 0.82),
        7,
        Paint()..color = Palette.woodDark,
      );
      canvas.drawCircle(
        Offset(x, size.height * 0.82),
        3,
        Paint()..color = Palette.woodLight,
      );
    }
    if (w.effect.burns && unlocked) {
      // Flames at the muzzle.
      final mx = size.width * 0.78, my = size.height * 0.42;
      for (final (dx, r, c) in const [
        (10.0, 9.0, Color(0xCCFF5722)),
        (16.0, 6.0, Color(0xEEFFB300)),
        (20.0, 3.5, Color(0xFFFFF59D)),
      ]) {
        canvas.drawCircle(Offset(mx + dx, my), r, Paint()..color = c);
      }
    }
    if (w.effect.slows && unlocked) {
      // Two balls on a chain.
      final y = size.height * 0.18;
      final link = Paint()
        ..color = const Color(0xFFB0BEC5)
        ..strokeWidth = 2;
      canvas.drawLine(
        Offset(size.width * 0.62, y),
        Offset(size.width * 0.9, y),
        link,
      );
      for (final x in [size.width * 0.62, size.width * 0.9]) {
        canvas.drawCircle(
          Offset(x, y),
          5,
          Paint()..color = const Color(0xFF263238),
        );
      }
    }
    if (w.splashRadius > 0 && unlocked) {
      canvas.drawCircle(
        Offset(size.width - 4, size.height * 0.2),
        5,
        Paint()..color = const Color(0xFFFF7043),
      );
    }
  }

  @override
  bool shouldRepaint(_CannonPainter old) => old.unlocked != unlocked;
}

/// Asks which direction to install [weapon] on the active ship.
/// "Left" for a single slot, "Left 1" / "Left 2" when a direction has two.
String slotLabel(ShipDefinition ship, Mount m, int slot) =>
    ship.slotsAt(m) > 1 ? '${m.label} ${slot + 1}' : m.label;

/// Asks which cannon slot of the active ship should carry [weapon].
Future<void> _chooseMount(BuildContext context, WeaponDefinition weapon) async {
  final profile = Services.instance.profile;
  final prog = profile.progression;
  final ship = prog.activeShip;
  final choice = await showModalBottomSheet<(Mount, int)>(
    context: context,
    backgroundColor: const Color(0xFF0C2638),
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: GameText(
              'Mount ${weapon.name} on ${ship.name}',
              size: 17,
              color: Palette.gold,
              weight: FontWeight.w800,
            ),
          ),
          for (final m in Mount.values)
            if (ship.slotsAt(m) == 0)
              ListTile(
                enabled: false,
                leading: const Icon(Icons.lock, color: Colors.white24),
                title: GameText(m.label, size: 15),
                subtitle: const GameText(
                  'Not on this ship (bigger ships have it)',
                  size: 12,
                  color: Colors.white60,
                ),
              )
            else
              for (var i = 0; i < ship.slotsAt(m); i++)
                ListTile(
                  leading: const Icon(Icons.gps_fixed, color: Palette.gold),
                  title: GameText(slotLabel(ship, m, i), size: 15),
                  subtitle: GameText(
                    'Now: ${prog.mountedWeapon(ship.id, m, i)?.name ?? 'Empty'}',
                    size: 12,
                    color: Colors.white60,
                  ),
                  onTap: () => Navigator.pop(c, (m, i)),
                ),
        ],
      ),
    ),
  );
  if (choice == null || !context.mounted) return;
  final (mount, slot) = choice;
  final r = profile.transact(
    (p) => p.setMount(ship.id, mount, weapon.id, slot: slot),
  );
  DockFeedback.report(
    context,
    r,
    successText: '${weapon.name} mounted: ${slotLabel(ship, mount, slot)}',
    successSfx: Sfx.upgrade,
  );
}

final GlobalKey _kFirstGun = GlobalKey();
