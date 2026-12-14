/// Upgrade tracks. Ship tracks are stored per ship; weapon tracks per weapon.
class UpgradeTrack {
  const UpgradeTrack({
    required this.id,
    required this.name,
    required this.description,
    required this.maxLevel,
    required this.baseCost,
    required this.group,
  });

  final String id;
  final String name;
  final String description;
  final int maxLevel;
  final int baseCost;

  /// Dockyard section the track is shown in.
  final UpgradeGroup group;
}

enum UpgradeGroup { hull, speed, cannon, weapon }

const kHull = UpgradeTrack(
  id: 'hull',
  name: 'Reinforced Hull',
  description: '+15% max health per level',
  maxLevel: 6,
  baseCost: 320,
  group: UpgradeGroup.hull,
);
const kArmor = UpgradeTrack(
  id: 'armor',
  name: 'Armor Plating',
  description: '+5 armor per level (less damage taken)',
  maxLevel: 6,
  baseCost: 360,
  group: UpgradeGroup.hull,
);
const kSails = UpgradeTrack(
  id: 'sails',
  name: 'Sails',
  description: '+7% speed and +10% acceleration per level',
  maxLevel: 5,
  baseCost: 280,
  group: UpgradeGroup.speed,
);
const kRudder = UpgradeTrack(
  id: 'rudder',
  name: 'Rudder',
  description: '+8% turning per level',
  maxLevel: 5,
  baseCost: 240,
  group: UpgradeGroup.speed,
);
const kGunnery = UpgradeTrack(
  id: 'gunnery',
  name: 'Gunnery Training',
  description: '+8% cannon damage and +5% shot speed per level',
  maxLevel: 6,
  baseCost: 400,
  group: UpgradeGroup.cannon,
);
const kGunDeck = UpgradeTrack(
  id: 'gundeck',
  name: 'Extra Cannons',
  description: '+1 cannonball per side cannon per level',
  maxLevel: 2,
  baseCost: 1800,
  group: UpgradeGroup.cannon,
);

const List<UpgradeTrack> kShipTracks = [
  kHull,
  kArmor,
  kSails,
  kRudder,
  kGunnery,
  kGunDeck,
];

const kWeaponDamage = UpgradeTrack(
  id: 'damage',
  name: 'Damage',
  description: '+10% damage per level',
  maxLevel: 5,
  baseCost: 280,
  group: UpgradeGroup.weapon,
);
const kWeaponReload = UpgradeTrack(
  id: 'reload',
  name: 'Reload',
  description: '−7% reload time per level',
  maxLevel: 5,
  baseCost: 280,
  group: UpgradeGroup.weapon,
);
const kWeaponRange = UpgradeTrack(
  id: 'range',
  name: 'Range',
  description: '+6% range per level',
  maxLevel: 5,
  baseCost: 240,
  group: UpgradeGroup.weapon,
);

const List<UpgradeTrack> kWeaponTracks = [
  kWeaponDamage,
  kWeaponReload,
  kWeaponRange,
];

UpgradeTrack? shipTrackById(String id) {
  for (final t in kShipTracks) {
    if (t.id == id) return t;
  }
  return null;
}

UpgradeTrack? weaponTrackById(String id) {
  for (final t in kWeaponTracks) {
    if (t.id == id) return t;
  }
  return null;
}
