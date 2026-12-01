import 'dart:ui';

import '../models/enemy_definition.dart';
import '../models/faction.dart';
import '../models/weapon_definition.dart';

const Map<Faction, FactionDefinition> kFactions = {
  Faction.player: FactionDefinition(
    faction: Faction.player,
    name: 'Your Fleet',
    kind: FactionKind.ally,
    color: Color(0xFFFFD54F),
  ),
  Faction.guard: FactionDefinition(
    faction: Faction.guard,
    name: 'Harbour Guard',
    kind: FactionKind.ally,
    color: Color(0xFF42A5F5),
    memberTypes: {EnemyType.guard: 1},
    groupMin: 2,
    groupMax: 3,
  ),
  Faction.crimson: FactionDefinition(
    faction: Faction.crimson,
    name: 'Crimson Fleet',
    kind: FactionKind.gang,
    color: Color(0xFFE53935),
    memberTypes: {
      EnemyType.scout: 0.4,
      EnemyType.raider: 0.6,
      EnemyType.elite: 0.3,
    },
    groupMin: 2,
    groupMax: 4,
  ),
  Faction.blackTide: FactionDefinition(
    faction: Faction.blackTide,
    name: 'Black Tide',
    kind: FactionKind.gang,
    color: Color(0xFF9575CD),
    memberTypes: {
      EnemyType.raider: 0.4,
      EnemyType.heavy: 0.6,
      EnemyType.elite: 0.3,
    },
    groupMin: 2,
    groupMax: 4,
  ),
  Faction.rogue: FactionDefinition(
    faction: Faction.rogue,
    name: 'Lone Rogue',
    kind: FactionKind.loner,
    color: Color(0xFFB0BEC5),
  ),
  Faction.titan: FactionDefinition(
    faction: Faction.titan,
    name: 'Dreadnought',
    kind: FactionKind.titan,
    color: Color(0xFFFF6D00),
    memberTypes: {EnemyType.titan: 1},
  ),
  Faction.boss: FactionDefinition(
    faction: Faction.boss,
    name: 'Pirate Lord',
    kind: FactionKind.boss,
    color: Color(0xFFD50000),
  ),
  Faction.monster: FactionDefinition(
    faction: Faction.monster,
    name: 'Sea Monster',
    kind: FactionKind.monster,
    color: Color(0xFF7CFFB2),
  ),
};

FactionDefinition factionDef(Faction f) => kFactions[f]!;

/// Gang ammunition: the Crimson Fleet fires burning shot, the Black Tide
/// fires chain shot.
const Map<Faction, ShotEffect> kFactionAmmo = {
  Faction.crimson: ShotEffect(burnDps: 3, burnSeconds: 2),
  Faction.blackTide: ShotEffect(slow: 0.3, slowSeconds: 2),
};

/// Whether ships of faction [a] attack ships of faction [b] on sight.
///
/// The player and the Harbour Guard are allies. Gangs never fight their own
/// members but fight everybody else. Lone rogues and dreadnoughts attack
/// anyone, even each other.
bool factionsHostile(Faction a, Faction b) {
  if (a == b) return a == Faction.rogue;
  const allies = {Faction.player, Faction.guard};
  if (allies.contains(a) && allies.contains(b)) return false;
  return true;
}
