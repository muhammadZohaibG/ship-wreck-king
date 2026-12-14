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

/// The story from the first page: how it began. Short lines, simple words:
/// they are read aloud, slowly, and shown in big letters.
const List<StoryPage> kPrologue = [
  StoryPage(
    'Long ago, the sea was free. Ships sailed from island to island. Everyone helped each other.',
    StoryScene.freeSeas,
  ),
  StoryPage(
    'Then the Sea Emperor came. He had a huge black fleet. He took every ocean.',
    StoryScene.armada,
  ),
  StoryPage(
    'One night, his ships burned {name}\'s home. The Harbour Guard fought until morning. Almost no one was left.',
    StoryScene.burningPort,
  ),
  StoryPage(
    '{name} found one old, broken ship. It was all the family had left. "Master the wrecks, and you master the sea," Father used to say.',
    StoryScene.wreck,
  ),
  StoryPage(
    'Fix her up, {name}. Sink some pirates. Earn some gold. Every great captain starts small.',
    StoryScene.oldSalt,
    speaker: kOldSalt,
  ),
  StoryPage(
    'Eight oceans lie ahead. Each has a fierce captain. Gates in the clouds link them all.',
    StoryScene.dawn,
  ),
  StoryPage('This is the tale of the Ship Wreck King.', StoryScene.title),
];

const List<StoryChapter> kChapters = [
  StoryChapter(
    'The Leaky Boat',
    'beginners_bay',
    1,
    8,
    'Learn to sail. Sink the scouts. Fix up your ship.',
  ),
  StoryChapter(
    'The Pirate Coast',
    'pirate_coast',
    9,
    14,
    'Pirates attack the coast. Save the harbour.',
  ),
  StoryChapter(
    'The Black Storm',
    'stormy_waters',
    15,
    24,
    'Sail into the storm. Beat the Black Storm.',
  ),
  StoryChapter(
    'The Forbidden Islands',
    'forbidden_islands',
    25,
    31,
    'Hidden treasure. Elite pirates.',
  ),
  StoryChapter(
    'The Coral Reefs',
    'coral_reefs',
    32,
    41,
    'A sea monster. A tyrant. A road north.',
  ),
  StoryChapter(
    'The Smuggler\'s Strait',
    'smugglers_strait',
    42,
    49,
    'Warships everywhere. Learn the Emperor\'s secret.',
  ),
  StoryChapter(
    'The Volcano Isles',
    'volcano_isles',
    50,
    59,
    'Where the Emperor\'s cannons are made.',
  ),
  StoryChapter(
    'The King\'s Ocean',
    'kings_ocean',
    60,
    69,
    'Beat the Sea Emperor. Become king.',
  ),
  StoryChapter(
    'The Emperor\'s Captains',
    'kings_ocean',
    70,
    85,
    'The crown fleet is not beaten yet. Castles, sharks, a dragon.',
  ),
  StoryChapter(
    'The Emperor Returns',
    'kings_ocean',
    86,
    100,
    'Free your friends. Face the Emperor once more.',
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
        'This is Beginner\'s Bay. The water is warm and calm. Here, every captain learns to sail.',
        StoryScene.bay,
      ),
      StoryPage(
        'Take the wheel, {name}. Go slow. Your ship will learn you. And you will learn her.',
        StoryScene.oldSalt,
        speaker: kOldSalt,
      ),
    ],
  ),
  StoryBeat('c1_scouts', 'The Sealed Letter', StoryTrigger.done, 2, [
    StoryPage(
      'The scouts had a letter. It had the Emperor\'s black sail on it.',
      StoryScene.bay,
    ),
    StoryPage(
      'He is watching this bay. Get stronger, {name}. And be quick.',
      StoryScene.oldSalt,
      speaker: kOldSalt,
    ),
  ]),
  StoryBeat('c1_whales', 'The Song of the Whales', StoryTrigger.done, 4, [
    StoryPage(
      'The whales are singing. Old sailors say a big change is coming.',
      StoryScene.bay,
    ),
  ]),
  StoryBeat(
    'c1_end',
    'The Cloud Gate',
    StoryTrigger.done,
    8,
    gateTo: 'pirate_coast',
    [
      StoryPage(
        'Your old wreck is a real ship now. New wood. New cannons. New paint.',
        StoryScene.bay,
      ),
      StoryPage(
        'The bay is too small for you now, {name}. The real sea is waiting.',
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
    9,
    showTask: true,
    [
      StoryPage(
        'This is the Pirate Coast. Rocky shores. Hidden coves. Red pirate sails.',
        StoryScene.coast,
      ),
      StoryPage(
        'A new ship with cannons! Thank the tides. We need your help!',
        StoryScene.coast,
        speaker: 'Harbour Guard',
      ),
    ],
  ),
  StoryBeat('c2_wrecks', 'What the Sea Gives Back', StoryTrigger.done, 10, [
    StoryPage(
      'You found a brass compass in the wreck. It has your family\'s mark. Your father\'s ship sank here.',
      StoryScene.wreck,
    ),
  ]),
  StoryBeat(
    'c2_end',
    'The Harbour Holds',
    StoryTrigger.done,
    14,
    gateTo: 'stormy_waters',
    [
      StoryPage(
        'The raiders are gone. The harbour is safe. The Guard raises your flag.',
        StoryScene.coast,
      ),
      StoryPage(
        'The Crimson Fleet is only the Emperor\'s fist. The Black Tide hides in the storm. Its leader is the Black Storm.',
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
    15,
    showTask: true,
    [
      StoryPage(
        'This is Stormy Waters. Black clouds. Huge waves. Lightning all around.',
        StoryScene.storm,
      ),
      StoryPage(
        'Keep your hull strong, {name}. The Black Tide knows these waves well.',
        StoryScene.oldSalt,
        speaker: kOldSalt,
      ),
    ],
  ),
  StoryBeat(
    'c3_arm',
    'Forged in Thunder',
    StoryTrigger.reach,
    22,
    showTask: true,
    [
      StoryPage(
        'The waves grow taller out here. To beat the Black Storm, you need stronger guns and a tougher hull.',
        StoryScene.storm,
      ),
    ],
  ),
  StoryBeat(
    'c3_end',
    'The Black Storm Falls',
    StoryTrigger.done,
    24,
    gateTo: 'forbidden_islands',
    [
      StoryPage(
        'The Black Storm sinks. The clouds begin to part. The Black Tide runs away.',
        StoryScene.storm,
      ),
      StoryPage(
        'In his cabin is a torn map. It shows the Forbidden Islands. The Emperor\'s treasure ships go there.',
        StoryScene.forbidden,
      ),
    ],
  ),
  // ------------------------------------------------ 4. Forbidden Islands
  StoryBeat(
    'c4_start',
    'The Forbidden Chart',
    StoryTrigger.reach,
    25,
    showTask: true,
    [
      StoryPage(
        'These are the Forbidden Islands. Green jungles. White sand. It feels like someone is watching.',
        StoryScene.forbidden,
      ),
      StoryPage(
        'Elite pirates guard every cove. The Emperor is hiding something here.',
        StoryScene.forbidden,
      ),
    ],
  ),
  StoryBeat('c4_mid', 'A Call in the Fog', StoryTrigger.done, 30, [
    StoryPage(
      'A bottle washes ashore. Inside is a message. "Come to the reefs. Stop the Reef Tyrant." It has your father\'s mark.',
      StoryScene.forbidden,
    ),
  ]),
  StoryBeat(
    'c4_end',
    'The Road to the Reefs',
    StoryTrigger.done,
    31,
    gateTo: 'coral_reefs',
    [
      StoryPage(
        'The elite captains are beaten. The islands are quiet again. The way west is open.',
        StoryScene.forbidden,
      ),
    ],
  ),
  // ------------------------------------------------ 5. Coral Reefs
  StoryBeat(
    'c5_start',
    'Beauty and Teeth',
    StoryTrigger.reach,
    32,
    showTask: true,
    [
      StoryPage(
        'These are the Coral Reefs. The water is clear as glass. Pirates hide their loot here.',
        StoryScene.reefs,
      ),
      StoryPage(
        'Watch the shallows, {name}. They look gentle. But reefs have sunk many ships.',
        StoryScene.oldSalt,
        speaker: kOldSalt,
      ),
    ],
  ),
  StoryBeat('c5_monster', 'Something Below', StoryTrigger.done, 37, [
    StoryPage(
      'That was no normal sea monster. The Emperor\'s men feed it. It guards his reefs.',
      StoryScene.reefs,
    ),
  ]),
  StoryBeat(
    'c5_tyrant',
    'The Reef Tyrant',
    StoryTrigger.reach,
    41,
    showTask: true,
    [
      StoryPage(
        'The Reef Tyrant\'s ship rises from the coral. It looks like a fortress. All its cannons aim at you.',
        StoryScene.reefs,
      ),
    ],
  ),
  StoryBeat(
    'c5_end',
    'The Tyrant Sinks',
    StoryTrigger.done,
    41,
    gateTo: 'smugglers_strait',
    [
      StoryPage(
        'The Tyrant\'s ship sinks into the reef. In his cabin is a secret book. It names the smugglers who help the Emperor.',
        StoryScene.reefs,
      ),
    ],
  ),
  // ------------------------------------------------ 6. Smuggler's Strait
  StoryBeat(
    'c6_start',
    'The Narrow Sea',
    StoryTrigger.reach,
    42,
    showTask: true,
    [
      StoryPage(
        'This is Smuggler\'s Strait. A narrow sea full of warships. Everyone here watches everyone.',
        StoryScene.strait,
      ),
    ],
  ),
  StoryBeat('c6_beacon', 'A Light in the Dark', StoryTrigger.done, 45, [
    StoryPage(
      'The rescued crew will follow you now. "The Emperor\'s cannons are made in the Volcano Isles," they say. "Stop the forge. Stop his fleet."',
      StoryScene.strait,
      speaker: 'Rescued crew',
    ),
  ]),
  StoryBeat(
    'c6_end',
    'The Smugglers\' Secret',
    StoryTrigger.done,
    49,
    gateTo: 'volcano_isles',
    [
      StoryPage(
        'The smugglers give you the Emperor\'s last gunpowder. His supplies are cut. To the north, the sky glows red.',
        StoryScene.volcano,
      ),
    ],
  ),
  // ------------------------------------------------ 7. Volcano Isles
  StoryBeat(
    'c7_start',
    'Ash and Iron',
    StoryTrigger.reach,
    50,
    showTask: true,
    [
      StoryPage(
        'These are the Volcano Isles. Black rocks. Ash clouds. The forge glows in the dark.',
        StoryScene.volcano,
      ),
      StoryPage(
        'Few come back from here, {name}. But you did not come to go back. You came to finish this.',
        StoryScene.oldSalt,
        speaker: kOldSalt,
      ),
    ],
  ),
  StoryBeat('c7_kraken', 'The Kraken', StoryTrigger.done, 56, [
    StoryPage(
      'The kraken sinks back into the dark. Even the sea fears your cannons now.',
      StoryScene.volcano,
    ),
  ]),
  StoryBeat(
    'c7_admiral',
    'The Magma Admiral',
    StoryTrigger.reach,
    59,
    showTask: true,
    [
      StoryPage(
        'The Magma Admiral\'s ship glows red. He guards the forge. He will not let you pass.',
        StoryScene.volcano,
      ),
    ],
  ),
  StoryBeat(
    'c7_end',
    'The Forge Goes Cold',
    StoryTrigger.done,
    59,
    gateTo: 'kings_ocean',
    [
      StoryPage(
        'His ship breaks apart in a cloud of steam. The forge fires go out. The Emperor\'s fleet gets no more cannons.',
        StoryScene.volcano,
      ),
      StoryPage(
        'One sea left, {name}. One throne.',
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
    60,
    showTask: true,
    [
      StoryPage(
        'This is the King\'s Ocean. Deep blue water. Golden light. The Emperor\'s throne is ahead.',
        StoryScene.kings,
      ),
      StoryPage(
        'Use everything you have learned. The wheel. The cannons. The storms. Make it count.',
        StoryScene.kings,
      ),
    ],
  ),
  StoryBeat(
    'c8_guns',
    'The Final Guns',
    StoryTrigger.reach,
    67,
    showTask: true,
    [
      StoryPage(
        'The Emperor\'s ship is the biggest ever built. Make your final guns and armour first.',
        StoryScene.kings,
      ),
    ],
  ),
  StoryBeat(
    'c8_boss',
    'The Sea Emperor',
    StoryTrigger.reach,
    69,
    showTask: true,
    [
      StoryPage(
        'Sink a few of his ships. He will come for you himself. The Sea Emperor rises over the horizon.',
        StoryScene.kings,
      ),
      StoryPage(
        'Keep moving, {name}! Fire every cannon you can! The whole sea is watching!',
        StoryScene.oldSalt,
        speaker: kOldSalt,
      ),
    ],
  ),
  StoryBeat('c8_end', 'The Ship Wreck King', StoryTrigger.done, 69, [
    StoryPage(
      'The Emperor\'s ship breaks in two. It sinks into the deep. For the first time in years, the sea is quiet.',
      StoryScene.kings,
    ),
    StoryPage(
      'Every sailor looks up. One lone ship raises the flag of the sea.',
      StoryScene.crown,
    ),
    StoryPage(
      'The wrecks bow to {name}. The seas are free again. And they have a new king.',
      StoryScene.crown,
    ),
    StoryPage('{name}, the Ship Wreck King.', StoryScene.title),
  ]),
  // --------------------------------------- 9. The Emperor's Captains
  StoryBeat(
    'c9_start',
    'After the Crown',
    StoryTrigger.reach,
    70,
    showTask: true,
    [
      StoryPage(
        'The Emperor is gone. But his captains are not. They hold the castles and the coasts.',
        StoryScene.kings,
      ),
      StoryPage(
        'A king must keep the sea safe, {name}. Beat each captain. Take them prisoner.',
        StoryScene.oldSalt,
        speaker: kOldSalt,
      ),
    ],
  ),
  StoryBeat(
    'c9_dragon',
    'The Ember Dragon',
    StoryTrigger.reach,
    74,
    showTask: true,
    [
      StoryPage(
        'The forge fires woke something old. A dragon lives by the volcano now.',
        StoryScene.volcano,
      ),
      StoryPage(
        'Watch for the glow in its mouth. Then the fire comes. Move fast, {name}!',
        StoryScene.oldSalt,
        speaker: kOldSalt,
      ),
    ],
  ),
  StoryBeat(
    'c9_taken',
    'Old Salt Is Taken',
    StoryTrigger.reach,
    77,
    showTask: true,
    [
      StoryPage(
        'A message comes in the night. Old Salt\'s ship has been caught by pirates!',
        StoryScene.storm,
      ),
      StoryPage(
        'He taught you everything. Now it is your turn to save him.',
        StoryScene.wreck,
      ),
    ],
  ),
  StoryBeat('c9_freed', 'The Chains Break', StoryTrigger.done, 77, [
    StoryPage(
      'The chains fall into the sea. Old Salt grins. "Took you long enough, {name}."',
      StoryScene.oldSalt,
      speaker: kOldSalt,
    ),
  ]),
  // --------------------------------------- 10. The Emperor Returns
  StoryBeat(
    'c10_start',
    'A Darker Wind',
    StoryTrigger.reach,
    86,
    showTask: true,
    [
      StoryPage(
        'Old enemies rise again. The Black Storm. The Magma Admiral. They are stronger now.',
        StoryScene.storm,
      ),
      StoryPage(
        'The sea is harder every day. Upgrade your ship. Be ready.',
        StoryScene.oldSalt,
        speaker: kOldSalt,
      ),
    ],
  ),
  StoryBeat(
    'c10_prison',
    'The Prison Galleon',
    StoryTrigger.reach,
    88,
    showTask: true,
    [
      StoryPage(
        'The Admiral of the Harbour Guard is held on a prison ship. Heavy chains. Many guards.',
        StoryScene.burningPort,
      ),
    ],
  ),
  StoryBeat(
    'c10_last',
    'He Is Not Dead',
    StoryTrigger.reach,
    100,
    showTask: true,
    [
      StoryPage(
        'A black sail on the horizon. A bigger ship than before. The Sea Emperor is alive!',
        StoryScene.kings,
      ),
      StoryPage(
        'End it, {name}. Everything you have. One last time.',
        StoryScene.oldSalt,
        speaker: kOldSalt,
      ),
    ],
  ),
  StoryBeat('c10_end', 'Peace at Last', StoryTrigger.done, 100, [
    StoryPage(
      'The Emperor\'s second flagship goes down. The captains lay down their swords.',
      StoryScene.kings,
    ),
    StoryPage(
      'The dragon sleeps. The castles are quiet. The sharks swim free.',
      StoryScene.volcano,
    ),
    StoryPage(
      'For the first time, the whole sea is at peace. {name}, King of the Sea, forever.',
      StoryScene.crown,
    ),
    StoryPage('{name}, the Ship Wreck King.', StoryScene.title),
  ]),
];
