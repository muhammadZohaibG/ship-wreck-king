/// The pictures a story page can show (see `StoryScenePainter`).
enum StoryScene {
  freeSeas,
  armada,
  burningPort,
  wreck,
  oldSalt,
  dawn,
  title,
  bay,
  coast,
  storm,
  forbidden,
  reefs,
  strait,
  volcano,
  kings,
  crown,
}

/// One screen of the story: a picture and a few lines of text. `{name}` in
/// the text is the captain's name.
class StoryPage {
  const StoryPage(this.text, this.scene, {this.speaker});

  final String text;
  final StoryScene scene;
  final String? speaker;
}

/// When a story part is told.
enum StoryTrigger {
  /// When the mission of this [StoryBeat.order] becomes the current one.
  reach,

  /// When the mission of this [StoryBeat.order] has been completed.
  done,
}

class StoryBeat {
  const StoryBeat(
    this.id,
    this.title,
    this.trigger,
    this.order,
    this.pages, {
    this.showTask = false,
    this.gateTo,
  });

  final String id;
  final String title;
  final StoryTrigger trigger;

  /// The mission (by `MissionDefinition.order`) that triggers it.
  final int order;
  final List<StoryPage> pages;

  /// Ends with the task of the mission that has just begun.
  final bool showTask;

  /// Ends by pointing the captain at the cloud gate to this ocean.
  final String? gateTo;
}

/// A chapter of the story: one ocean's worth of missions.
class StoryChapter {
  const StoryChapter(
    this.title,
    this.regionId,
    this.firstOrder,
    this.lastOrder,
    this.summary,
  );

  final String title;
  final String regionId;

  /// The first and last mission (by order) of the chapter.
  final int firstOrder;
  final int lastOrder;
  final String summary;
}

const kOldSalt = 'Old Salt';

/// The story from the first page: how it began.
const List<StoryPage> kPrologue = [
  StoryPage(
    'Long ago the seas were free. Traders, fishers and sailors crossed from island to island under one law: help whoever flies the flag of the sea.',
    StoryScene.freeSeas,
  ),
  StoryPage(
    'Then came the Sea Emperor. With a fleet of black-sailed warships he made the pirate gangs kneel, the Crimson Fleet and the Black Tide, and took every ocean for himself.',
    StoryScene.armada,
  ),
  StoryPage(
    'One night his ships burned {name}\'s home harbour. The Harbour Guard held the walls until dawn. Almost nobody was left.',
    StoryScene.burningPort,
  ),
  StoryPage(
    'In the ashes lay one broken old ship, all that remained of {name}\'s family. Its captain used to say: "Whoever masters the wrecks masters the sea."',
    StoryScene.wreck,
  ),
  StoryPage(
    'Ye have the sea in yer blood, {name}. Patch her up, sink a few pirates, earn some gold. Every great captain began with a leaky boat and a stubborn heart.',
    StoryScene.oldSalt,
    speaker: kOldSalt,
  ),
  StoryPage(
    'Eight oceans lie between {name} and the Emperor\'s throne. Each is ruled by a fearsome captain, and each is joined to the next by a gate in the clouds that opens only to those who prove themselves.',
    StoryScene.dawn,
  ),
  StoryPage('This is the tale of the Ship Wreck King.', StoryScene.title),
];

const List<StoryChapter> kChapters = [
  StoryChapter(
    'The Leaky Boat',
    'beginners_bay',
    1,
    6,
    'Learn the wheel, sink the Emperor\'s scouts and rebuild your ship.',
  ),
  StoryChapter(
    'The Pirate Coast',
    'pirate_coast',
    7,
    10,
    'The Crimson Fleet raids the coast. Defend the harbour that took you in.',
  ),
  StoryChapter(
    'The Black Storm',
    'stormy_waters',
    11,
    18,
    'Sail into the storm and face the pirate Black Storm.',
  ),
  StoryChapter(
    'The Forbidden Islands',
    'forbidden_islands',
    19,
    23,
    'A hidden archipelago of treasure, guarded by elite pirates.',
  ),
  StoryChapter(
    'The Coral Reefs',
    'coral_reefs',
    24,
    31,
    'Bright reefs hide a monster and a tyrant who guards the road north.',
  ),
  StoryChapter(
    'The Smuggler\'s Strait',
    'smugglers_strait',
    32,
    37,
    'Fight through the warships and learn the Emperor\'s secret.',
  ),
  StoryChapter(
    'The Volcano Isles',
    'volcano_isles',
    38,
    45,
    'Where the Emperor\'s cannons are forged, the Magma Admiral waits.',
  ),
  StoryChapter(
    'The King\'s Ocean',
    'kings_ocean',
    46,
    53,
    'The throne of the sea. Defeat the Sea Emperor and become king.',
  ),
];

const List<StoryBeat> kStoryBeats = [
  // ------------------------------------------------ 1. Beginner's Bay
  StoryBeat(
    'c1_start',
    'A Boat and a Bay',
    StoryTrigger.reach,
    1,
    showTask: true,
    [
      StoryPage(
        'Beginner\'s Bay. Warm turquoise water, small islands, and a harbour that smells of fresh tar. Here every captain learns to sail.',
        StoryScene.bay,
      ),
      StoryPage(
        'Don\'t fight the wheel, {name}. Lean on it, let the wind do the work. Sail the bay a while and she will start to answer ye.',
        StoryScene.oldSalt,
        speaker: kOldSalt,
      ),
    ],
  ),
  StoryBeat('c1_scouts', 'The Sealed Letter', StoryTrigger.done, 2, [
    StoryPage(
      'Among the wreckage of the scouts floated a sealed letter. It bears the black sail of the Sea Emperor.',
      StoryScene.bay,
    ),
    StoryPage(
      'He is watching the bay. If his scouts do not return, he will send more. Get stronger, {name}, and quickly.',
      StoryScene.oldSalt,
      speaker: kOldSalt,
    ),
  ]),
  StoryBeat('c1_whales', 'The Song of the Whales', StoryTrigger.done, 4, [
    StoryPage(
      'The whales sing low across the water. Old sailors say they sing like this before a great storm, or before a great change.',
      StoryScene.bay,
    ),
  ]),
  StoryBeat(
    'c1_end',
    'The Cloud Gate',
    StoryTrigger.done,
    6,
    gateTo: 'pirate_coast',
    [
      StoryPage(
        'Your old wreck is a ship again, with new timbers, new cannons and a fresh coat of paint. The crew cheers when she cuts the waves.',
        StoryScene.bay,
      ),
      StoryPage(
        'The bay is too small for ye now, {name}. Beyond the clouds the real sea begins.',
        StoryScene.oldSalt,
        speaker: kOldSalt,
      ),
    ],
  ),
  // ------------------------------------------------ 2. Pirate Coast
  StoryBeat(
    'c2_start',
    'Smoke on the Coast',
    StoryTrigger.reach,
    7,
    showTask: true,
    [
      StoryPage(
        'The Pirate Coast. Rocky shores, hidden coves and the red sails of the Crimson Fleet. The Emperor\'s gangs do as they please here.',
        StoryScene.coast,
      ),
      StoryPage(
        'A Harbour Guard captain hails your ship from the dock: "Another armed ship! Thank the tides. We need every cannon we can get."',
        StoryScene.coast,
        speaker: 'Harbour Guard',
      ),
    ],
  ),
  StoryBeat('c2_wrecks', 'What the Sea Gives Back', StoryTrigger.done, 8, [
    StoryPage(
      'Among the salvage you find a brass compass stamped with your family\'s crest. Your father\'s ship went down on this coast.',
      StoryScene.wreck,
    ),
  ]),
  StoryBeat(
    'c2_end',
    'The Harbour Holds',
    StoryTrigger.done,
    10,
    gateTo: 'stormy_waters',
    [
      StoryPage(
        'The raiders burn and sink, and the harbour still stands. The Guard raises your flag beside theirs.',
        StoryScene.coast,
      ),
      StoryPage(
        'The Crimson Fleet is only the Emperor\'s fist. His Black Tide gang hides in the storm to the east, under a captain called the Black Storm.',
        StoryScene.storm,
        speaker: 'Harbour Guard',
      ),
    ],
  ),
  // ------------------------------------------------ 3. Stormy Waters
  StoryBeat(
    'c3_start',
    'Into the Storm',
    StoryTrigger.reach,
    11,
    showTask: true,
    [
      StoryPage(
        'Stormy Waters. Black clouds, towering waves and lightning that turns the night white. Only fools and legends sail here.',
        StoryScene.storm,
      ),
      StoryPage(
        'Keep yer hull strong and yer cannons ready, {name}. The Black Tide knows these waves better than any map.',
        StoryScene.oldSalt,
        speaker: kOldSalt,
      ),
    ],
  ),
  StoryBeat(
    'c3_arm',
    'Forged in Thunder',
    StoryTrigger.reach,
    16,
    showTask: true,
    [
      StoryPage(
        'The waves are higher the deeper you sail. If you mean to face the Black Storm you will need heavier guns and a tougher hull.',
        StoryScene.storm,
      ),
    ],
  ),
  StoryBeat(
    'c3_end',
    'The Black Storm Falls',
    StoryTrigger.done,
    18,
    gateTo: 'forbidden_islands',
    [
      StoryPage(
        'The Black Storm sinks beneath the waves, and the clouds begin to part. The Black Tide scatters.',
        StoryScene.storm,
      ),
      StoryPage(
        'In his cabin you find a torn chart of an island chain marked "Forbidden". The Emperor\'s treasure ships sail there.',
        StoryScene.forbidden,
      ),
    ],
  ),
  // ------------------------------------------------ 4. Forbidden Islands
  StoryBeat(
    'c4_start',
    'The Forbidden Chart',
    StoryTrigger.reach,
    19,
    showTask: true,
    [
      StoryPage(
        'The Forbidden Islands. Emerald jungles, white sand and a silence that feels like someone is watching.',
        StoryScene.forbidden,
      ),
      StoryPage(
        'Elite pirates guard every cove. Whatever the Emperor hides here, he does not want it found.',
        StoryScene.forbidden,
      ),
    ],
  ),
  StoryBeat('c4_mid', 'A Call in the Fog', StoryTrigger.done, 22, [
    StoryPage(
      'A message washes ashore in a bottle: "Come to the north of the reefs. The Reef Tyrant must be stopped." It is signed with your father\'s mark.',
      StoryScene.forbidden,
    ),
  ]),
  StoryBeat(
    'c4_end',
    'The Road to the Reefs',
    StoryTrigger.done,
    23,
    gateTo: 'coral_reefs',
    [
      StoryPage(
        'The elite captains fall one by one. The islands are quiet again, and the road west lies open.',
        StoryScene.forbidden,
      ),
    ],
  ),
  // ------------------------------------------------ 5. Coral Reefs
  StoryBeat(
    'c5_start',
    'Beauty and Teeth',
    StoryTrigger.reach,
    24,
    showTask: true,
    [
      StoryPage(
        'The Coral Reefs. Water as clear as glass over bright coral, and pirate fleets hiding their loot in every sandbar.',
        StoryScene.reefs,
      ),
      StoryPage(
        'Watch the shallows, {name}. They look gentle, but the reef has sunk more ships than any pirate.',
        StoryScene.oldSalt,
        speaker: kOldSalt,
      ),
    ],
  ),
  StoryBeat('c5_monster', 'Something Below', StoryTrigger.done, 28, [
    StoryPage(
      'Whatever you fought beneath the waves was no ordinary sea creature. The Emperor\'s forge-masters feed it to guard his reefs.',
      StoryScene.reefs,
    ),
  ]),
  StoryBeat(
    'c5_tyrant',
    'The Reef Tyrant',
    StoryTrigger.reach,
    31,
    showTask: true,
    [
      StoryPage(
        'The Reef Tyrant\'s flagship rises from the coral like a fortress. Every cannon on her deck is aimed at you.',
        StoryScene.reefs,
      ),
    ],
  ),
  StoryBeat(
    'c5_end',
    'The Tyrant Sinks',
    StoryTrigger.done,
    31,
    gateTo: 'smugglers_strait',
    [
      StoryPage(
        'The Tyrant\'s flagship slips under the reef. In her cabin you find the signal book of the smugglers who supply the Emperor.',
        StoryScene.reefs,
      ),
    ],
  ),
  // ------------------------------------------------ 6. Smuggler's Strait
  StoryBeat(
    'c6_start',
    'The Narrow Sea',
    StoryTrigger.reach,
    32,
    showTask: true,
    [
      StoryPage(
        'Smuggler\'s Strait. A narrow sea packed with warships, where every captain keeps one eye on his cargo and one on his neighbour.',
        StoryScene.strait,
      ),
    ],
  ),
  StoryBeat('c6_beacon', 'A Light in the Dark', StoryTrigger.done, 34, [
    StoryPage(
      'The rescued crew swear to follow you. "The Emperor\'s cannons are forged in the Volcano Isles. Cut the forge and his fleet falls silent."',
      StoryScene.strait,
      speaker: 'Rescued crew',
    ),
  ]),
  StoryBeat(
    'c6_end',
    'The Smugglers\' Secret',
    StoryTrigger.done,
    37,
    gateTo: 'volcano_isles',
    [
      StoryPage(
        'The smugglers hand over the last of the Emperor\'s gunpowder. His supply line is cut, and north the sky glows red.',
        StoryScene.volcano,
      ),
    ],
  ),
  // ------------------------------------------------ 7. Volcano Isles
  StoryBeat(
    'c7_start',
    'Ash and Iron',
    StoryTrigger.reach,
    38,
    showTask: true,
    [
      StoryPage(
        'The Volcano Isles. Black rocks, ash clouds and the glow of the forge that arms the Emperor\'s fleet.',
        StoryScene.volcano,
      ),
      StoryPage(
        'Only the bravest return from here, {name}. But then, ye are not here to return. Ye are here to finish it.',
        StoryScene.oldSalt,
        speaker: kOldSalt,
      ),
    ],
  ),
  StoryBeat('c7_kraken', 'The Kraken', StoryTrigger.done, 42, [
    StoryPage(
      'The kraken\'s tentacles sink back into the dark water. Even the sea itself has started to answer your cannons.',
      StoryScene.volcano,
    ),
  ]),
  StoryBeat(
    'c7_admiral',
    'The Magma Admiral',
    StoryTrigger.reach,
    45,
    showTask: true,
    [
      StoryPage(
        'The Magma Admiral\'s ship burns red from keel to mast. He guards the forge, and he will not let you pass.',
        StoryScene.volcano,
      ),
    ],
  ),
  StoryBeat(
    'c7_end',
    'The Forge Goes Cold',
    StoryTrigger.done,
    45,
    gateTo: 'kings_ocean',
    [
      StoryPage(
        'The Admiral\'s flagship breaks apart in a cloud of steam, and the forge fires die. The Emperor\'s fleet will not be reinforced.',
        StoryScene.volcano,
      ),
      StoryPage(
        'There is one sea left, {name}, and one throne.',
        StoryScene.oldSalt,
        speaker: kOldSalt,
      ),
    ],
  ),
  // ------------------------------------------------ 8. King's Ocean
  StoryBeat(
    'c8_start',
    'Crown Waters',
    StoryTrigger.reach,
    46,
    showTask: true,
    [
      StoryPage(
        'The King\'s Ocean. Deep blue water, golden light, and the Sea Emperor\'s throne on the horizon.',
        StoryScene.kings,
      ),
      StoryPage(
        'Everything you have learned begins here: the wheel, the cannons, the storms, the reefs. Make it count.',
        StoryScene.kings,
      ),
    ],
  ),
  StoryBeat(
    'c8_guns',
    'The Final Guns',
    StoryTrigger.reach,
    51,
    showTask: true,
    [
      StoryPage(
        'The Emperor\'s flagship is the biggest ship the seas have ever seen. Forge your final guns and armour before you face him.',
        StoryScene.kings,
      ),
    ],
  ),
  StoryBeat(
    'c8_boss',
    'The Sea Emperor',
    StoryTrigger.reach,
    53,
    showTask: true,
    [
      StoryPage(
        'Sink a few of his ships and he will come for you himself. The Sea Emperor rises over the horizon, black sails blotting out the sun.',
        StoryScene.kings,
      ),
      StoryPage(
        'Keep moving, {name}! Fire every mount that faces him. This is the one fight the whole sea will remember!',
        StoryScene.oldSalt,
        speaker: kOldSalt,
      ),
    ],
  ),
  StoryBeat('c8_end', 'The Ship Wreck King', StoryTrigger.done, 53, [
    StoryPage(
      'The Sea Emperor\'s flagship breaks in two and slips into the deep. The black sails fall, and for the first time in years the sea is quiet.',
      StoryScene.kings,
    ),
    StoryPage(
      'Every pirate, every trader and every sailor on the water looks up as one lone ship raises the flag of the sea.',
      StoryScene.crown,
    ),
    StoryPage(
      'The wrecks bow to {name}. The seas are free again, and they have a new king.',
      StoryScene.crown,
    ),
    StoryPage('{name}, the Ship Wreck King.', StoryScene.title),
  ]),
];
