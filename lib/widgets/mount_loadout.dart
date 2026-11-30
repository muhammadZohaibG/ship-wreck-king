import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../art/palette.dart';
import '../data/weapons_data.dart';
import '../game/progression/progression_manager.dart';
import '../game/ships/ship_stats.dart';
import '../models/ship_definition.dart';
import '../models/weapon_definition.dart';
import '../services/audio_manager.dart';
import '../services/services.dart';
import 'game_text.dart';
import 'ship_preview.dart';
import 'toast.dart';

/// Top-down ship with its cannon mounts around it. Tapping an available
/// mount lets the player choose which owned cannon fires in that direction.
class MountLoadout extends StatelessWidget {
  const MountLoadout({super.key, required this.ship});

  final ShipDefinition ship;

  @override
  Widget build(BuildContext context) {
    // Fills the space it is given (a square when the height is free), so
    // every mount stays visible in a short card.
    return LayoutBuilder(
      builder: (context, outer) {
        final w = outer.maxWidth;
        final h = outer.hasBoundedHeight ? math.min(outer.maxHeight, w) : w;
        return SizedBox(
          width: w,
          height: h,
          child: Builder(
            builder: (context) {
              final slotW = math.min(124.0, w * 0.33);
              Widget slot(Mount m, Alignment a) => Align(
                alignment: a,
                child: SizedBox(
                  width: slotW,
                  child: _MountSlot(ship: ship, mount: m),
                ),
              );
              // Each box needs about 26px for its title plus 27px per cannon.
              double boxH(Mount m) => 26.0 + ship.slotsAt(m) * 27;
              final needed = math.max(
                boxH(Mount.front) + boxH(Mount.back) + 8,
                math.max(boxH(Mount.left), boxH(Mount.right)),
              );
              if (needed > h) {
                // Too tight to ring the ship: lay the boxes out in a
                // scrolling grid so every cannon can be tapped.
                final colW = ((w - 12) / 2).floorToDouble();
                return ListView(
                  padding: const EdgeInsets.all(2),
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final m in [
                          Mount.front,
                          Mount.back,
                          Mount.left,
                          Mount.right,
                        ])
                          if (ship.slotsAt(m) > 0)
                            SizedBox(
                              width: colW,
                              child: _MountSlot(ship: ship, mount: m),
                            ),
                      ],
                    ),
                  ],
                );
              }
              return Stack(
                children: [
                  Center(
                    child: ShipPreview(style: ship.style, size: h * 0.62),
                  ),
                  Center(
                    child: CustomPaint(
                      size: Size(w, h),
                      painter: _ArcGuidePainter(ship.mounts),
                    ),
                  ),
                  slot(Mount.front, Alignment.topCenter),
                  slot(Mount.back, Alignment.bottomCenter),
                  slot(Mount.left, Alignment.centerLeft),
                  slot(Mount.right, Alignment.centerRight),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

/// One firing direction: a header plus one tappable row per cannon slot.
class _MountSlot extends StatelessWidget {
  const _MountSlot({required this.ship, required this.mount});

  final ShipDefinition ship;
  final Mount mount;

  @override
  Widget build(BuildContext context) {
    final prog = Services.instance.profile.progression;
    final count = ship.slotsAt(mount);
    final available = count > 0;
    final loaded = available && prog.weaponsAt(ship.id, mount).isNotEmpty;
    final color = !available
        ? Colors.white24
        : loaded
        ? Palette.gold
        : Colors.white54;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: available ? 0.55 : 0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color, width: available ? 2 : 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GameText(
            count > 1 ? '${mount.label} ×$count' : mount.label,
            size: 12,
            color: color,
            weight: FontWeight.w800,
          ),
          if (!available)
            const Icon(Icons.lock, size: 16, color: Colors.white38)
          else
            for (var i = 0; i < count; i++)
              _SlotRow(ship: ship, mount: mount, slot: i),
        ],
      ),
    );
  }
}

class _SlotRow extends StatelessWidget {
  const _SlotRow({required this.ship, required this.mount, required this.slot});

  final ShipDefinition ship;
  final Mount mount;
  final int slot;

  @override
  Widget build(BuildContext context) {
    final prog = Services.instance.profile.progression;
    final w = prog.mountedWeapon(ship.id, mount, slot);
    final shots = prog.mountShots(ship.id, mount, slot);
    return GestureDetector(
      onTap: () => pickWeaponForMount(context, ship, mount, slot: slot),
      child: Container(
        margin: const EdgeInsets.only(top: 3),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(
              Icons.circle,
              size: 8,
              color: w == null ? Colors.white24 : Palette.gold,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: GameText(
                w?.name ?? 'Empty',
                size: 10,
                maxLines: 1,
                color: w == null ? Colors.white54 : Palette.parchment,
              ),
            ),
            if (w != null)
              Text(
                '×$shots',
                style: const TextStyle(color: Palette.turquoise, fontSize: 10),
              ),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet listing owned cannons (and "Empty") for one mount.
Future<void> pickWeaponForMount(
  BuildContext context,
  ShipDefinition ship,
  Mount mount, {
  int slot = 0,
}) async {
  final s = Services.instance;
  final owned = kWeapons.where(
    (w) => s.profile.data.unlockedWeapons.contains(w.id),
  );
  final current = s.profile.progression.mountedWeapon(ship.id, mount, slot)?.id;
  Map<String, int> ups(WeaponDefinition w) =>
      s.profile.progression.weaponUpgradesOf(w.id);
  final choice = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: const Color(0xFF0C2638),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (c) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(12),
        children: [
          GameText(
            ship.slotsAt(mount) > 1
                ? '${mount.label} cannon ${slot + 1}'
                : '${mount.label} cannon',
            size: 18,
            color: Palette.gold,
            weight: FontWeight.w800,
          ),
          const GameText(
            'This cannon only fires in this direction. Turn your ship so the enemy is on this side.',
            size: 12,
            color: Colors.white70,
          ),
          const SizedBox(height: 6),
          for (final w in owned)
            ListTile(
              leading: Icon(
                w.id == current
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                color: Palette.gold,
              ),
              title: GameText(w.name, size: 15),
              subtitle: Text(
                // The same upgraded numbers the workshop shows.
                '${ShipStats.upgradedDamage(w, ups(w)).toStringAsFixed(1)} dmg • '
                '${ShipStats.upgradedReload(w, ups(w)).toStringAsFixed(2)}s • '
                '${ShipStats.upgradedRange(w, ups(w)).round()} range',
                style: const TextStyle(color: Colors.white60, fontSize: 12),
              ),
              onTap: () => Navigator.pop(c, w.id),
            ),
          ListTile(
            leading: Icon(
              current == null
                  ? Icons.radio_button_checked
                  : Icons.radio_button_off,
              color: Colors.white54,
            ),
            title: const GameText('Empty', size: 15, color: Colors.white70),
            onTap: () => Navigator.pop(c, ''),
          ),
        ],
      ),
    ),
  );
  if (choice == null || !context.mounted) return;
  final r = s.profile.transact(
    (p) =>
        p.setMount(ship.id, mount, choice.isEmpty ? null : choice, slot: slot),
  );
  if (r == TxResult.success) {
    s.audio.playSfx(Sfx.upgrade, volume: 0.6);
    showToast(context, '${mount.label} cannon set!');
  } else {
    showToast(
      context,
      r == TxResult.invalid
          ? 'Keep at least one cannon on your ship.'
          : kTxMessages[r]!,
      good: false,
    );
  }
}

class _ArcGuidePainter extends CustomPainter {
  _ArcGuidePainter(this.mounts);

  final List<Mount> mounts;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * 0.36;
    for (final m in Mount.values) {
      // Ship points up: front = -90°.
      final a = m.angle - math.pi / 2;
      final on = mounts.contains(m);
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        a - 0.42,
        0.84,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = on ? 4 : 2
          ..strokeCap = StrokeCap.round
          ..color = on ? Palette.gold.withValues(alpha: 0.7) : Colors.white12,
      );
    }
  }

  @override
  bool shouldRepaint(_ArcGuidePainter old) => old.mounts != mounts;
}
