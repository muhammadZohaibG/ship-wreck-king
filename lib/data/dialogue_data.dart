import '../services/captain_name.dart';

/// Who is speaking; drives the portrait and name shown with subtitles.
enum Speaker { captainRed, captainRival, firstMate, enemy, boss, dockmaster }

const Map<Speaker, String> kSpeakerNames = {
  Speaker.captainRed: 'Captain Redbeard',
  Speaker.captainRival: 'Captain One-Eye',
  Speaker.firstMate: 'First Mate',
  Speaker.enemy: 'Enemy Pirate',
  Speaker.boss: 'Pirate Lord',
  Speaker.dockmaster: 'Dockmaster Baba Rehmat',
};

/// Gameplay situations that trigger speech.
enum DialogueEvent {
  introRedCaptain,
  introRivalCaptain,
  enemySpotted,
  cannonFire,
  enemyDestroyed,
  playerDamaged,
  lowHealth,
  missionStart,
  missionComplete,
  treasureFound,
  dockyardWelcome,
  dockyardRepair,
  dockyardUpgrade,
  dockyardIdle,
  dockyardNeedsRepair,
  dockyardNoCoins,
  unlockShip,
  unlockWeapon,
  bossIntro,
  bossHalfHealth,
  bossDefeated,
  playerDefeated,
  regionUnlocked,
  becameKing,

  /// Spoken directions for the mission guide arrow.
  guideSail,
  guideEnemy,
  guideTreasure,
  guideHarbor,
  guideBoss,
}

/// Priorities: higher interrupts lower; equal waits in the queue.
class DialoguePriority {
  static const int ambient = 0;
  static const int normal = 1;
  static const int important = 2;
  static const int critical = 3;
}

class DialogueLine {
  const DialogueLine(this.id, this.speaker, this.textUr, {required this.en});

  /// Stable ID; recordings live at `assets/audio/voices/<lang>/<id>.m4a`.
  final String id;
  final Speaker speaker;

  /// Urdu script of the spoken line (what the voice actor says).
  final String textUr;

  /// English subtitle shown on screen.
  final String en;

  /// Bundled recording for [lang] ('ur' or 'en').
  String voiceAsset(String lang) => 'audio/voices/$lang/$id.m4a';

  /// The words spoken in [lang].
  String spoken(String lang) => lang == 'ur' ? textUr : en;

  /// Subtitle / spoken text with "Captain" replaced by the player's name.
  String spokenFor(String lang, String name) =>
      CaptainName.apply(spoken(lang), name);

  String subtitleFor(bool urdu, String name) =>
      CaptainName.apply(urdu ? textUr : en, name);
}

class DialogueEntry {
  const DialogueEntry({
    required this.lines,
    this.priority = DialoguePriority.normal,
    this.cooldownSeconds = 0,
  });

  final List<DialogueLine> lines;
  final int priority;

  /// Minimum time between two plays of this event.
  final double cooldownSeconds;
}

const Map<DialogueEvent, DialogueEntry> kDialogue = {
  DialogueEvent.guideSail: DialogueEntry(
    priority: DialoguePriority.important,
    lines: [
      DialogueLine(
        'guide_sail_1',
        Speaker.firstMate,
        'سنہری تیر کے پیچھے جہاز چلاتے رہو، کپتان!',
        en: "Follow the golden arrow and keep sailing, Captain!",
      ),
    ],
  ),
  DialogueEvent.guideEnemy: DialogueEntry(
    priority: DialoguePriority.important,
    lines: [
      DialogueLine(
        'guide_enemy_1',
        Speaker.firstMate,
        'سنہری تیر دشمن کے جہاز کی طرف ہے۔ وہاں جاؤ اور لال بٹن سے گولے چلاؤ!',
        en: "The golden arrow points to the enemy ship. Go there and press the red button to fire!",
      ),
    ],
  ),
  DialogueEvent.guideTreasure: DialogueEntry(
    priority: DialoguePriority.important,
    lines: [
      DialogueLine(
        'guide_treasure_1',
        Speaker.firstMate,
        'سنہری تیر خزانے کی طرف ہے۔ صندوق تک جہاز لے جاؤ!',
        en: "The golden arrow points to the treasure. Sail into the chest!",
      ),
    ],
  ),
  DialogueEvent.guideHarbor: DialogueEntry(
    priority: DialoguePriority.important,
    lines: [
      DialogueLine(
        'guide_harbor_1',
        Speaker.firstMate,
        'سنہری تیر کے پیچھے بندرگاہ واپس چلو، کپتان!',
        en: "Follow the golden arrow back to the harbour, Captain!",
      ),
    ],
  ),
  DialogueEvent.guideBoss: DialogueEntry(
    priority: DialoguePriority.important,
    lines: [
      DialogueLine(
        'guide_boss_1',
        Speaker.firstMate,
        'سنہری تیر بڑے دشمن کی طرف ہے۔ ہوشیار رہو اور گولے چلاؤ!',
        en: "The golden arrow points to the pirate lord. Be careful and fire!",
      ),
    ],
  ),
  DialogueEvent.introRedCaptain: DialogueEntry(
    priority: DialoguePriority.critical,
    lines: [
      DialogueLine(
        'intro_red_1',
        Speaker.captainRed,
        'اوئے! آج تیرا جہاز سمندر کی تہہ میں جائے گا!',
        en: "Oi! Today your ship goes to the bottom of the sea!",
      ),
    ],
  ),
  DialogueEvent.introRivalCaptain: DialogueEntry(
    priority: DialoguePriority.critical,
    lines: [
      DialogueLine(
        'intro_rival_1',
        Speaker.captainRival,
        'پہلے اپنے جہاز کو بچا لے، پھر مجھے للکارنا!',
        en: "Save your own ship first, then come challenge me!",
      ),
    ],
  ),
  DialogueEvent.enemySpotted: DialogueEntry(
    cooldownSeconds: 18,
    lines: [
      DialogueLine(
        'enemy_spotted_1',
        Speaker.firstMate,
        'خبردار! دشمن کا جہاز سامنے ہے!',
        en: "Watch out! Enemy ship ahead!",
      ),
      DialogueLine(
        'enemy_spotted_2',
        Speaker.firstMate,
        'کپتان! افق پر دشمن کا جھنڈا نظر آ رہا ہے!',
        en: "Captain! Enemy colours on the horizon!",
      ),
      DialogueLine(
        'enemy_spotted_3',
        Speaker.enemy,
        'ہا ہا! ایک اور شکار ہمارے جال میں!',
        en: "Ha ha! Another prey in our net!",
      ),
    ],
  ),
  DialogueEvent.cannonFire: DialogueEntry(
    priority: DialoguePriority.ambient,
    cooldownSeconds: 30,
    lines: [
      DialogueLine(
        'cannon_fire_1',
        Speaker.captainRed,
        'توپیں تیار کرو! فائر!',
        en: "Ready the cannons! Fire!",
      ),
      DialogueLine(
        'cannon_fire_2',
        Speaker.firstMate,
        'گولے برساؤ، رکنا نہیں!',
        en: "Keep firing, don't stop!",
      ),
    ],
  ),
  DialogueEvent.enemyDestroyed: DialogueEntry(
    cooldownSeconds: 6,
    lines: [
      DialogueLine(
        'enemy_destroyed_1',
        Speaker.firstMate,
        'زبردست! ایک اور دشمن سمندر میں غرق!',
        en: "Brilliant! Another enemy sunk!",
      ),
      DialogueLine(
        'enemy_destroyed_2',
        Speaker.captainRed,
        'یہ ہوئی نا بات! ان کا جہاز ٹکڑے ٹکڑے ہو گیا!',
        en: "That's the way! Their ship is in pieces!",
      ),
      DialogueLine(
        'enemy_destroyed_3',
        Speaker.firstMate,
        'شاباش، کپتان! دشمن ڈوب گیا!',
        en: "Well done, Captain! The enemy is sinking!",
      ),
    ],
  ),
  DialogueEvent.playerDamaged: DialogueEntry(
    priority: DialoguePriority.ambient,
    cooldownSeconds: 14,
    lines: [
      DialogueLine(
        'player_damaged_1',
        Speaker.firstMate,
        'ہم پر گولہ لگا ہے! سنبھل کے، کپتان!',
        en: "We've been hit! Careful, Captain!",
      ),
      DialogueLine(
        'player_damaged_2',
        Speaker.firstMate,
        'جہاز کے تختے ٹوٹ رہے ہیں!',
        en: "The hull planks are breaking!",
      ),
    ],
  ),
  DialogueEvent.lowHealth: DialogueEntry(
    priority: DialoguePriority.critical,
    cooldownSeconds: 20,
    lines: [
      DialogueLine(
        'low_health_1',
        Speaker.firstMate,
        'ہمارے جہاز کو شدید نقصان پہنچا ہے!',
        en: "Our ship is badly damaged!",
      ),
      DialogueLine(
        'low_health_2',
        Speaker.firstMate,
        'کپتان، جہاز میں پانی بھر رہا ہے! جلدی بندرگاہ چلو!',
        en: "Captain, we're taking on water! Head for the harbor!",
      ),
    ],
  ),
  DialogueEvent.missionStart: DialogueEntry(
    priority: DialoguePriority.important,
    lines: [
      DialogueLine(
        'mission_start_1',
        Speaker.captainRed,
        'لنگر اٹھاؤ! نئی مہم شروع ہوتی ہے!',
        en: "Weigh anchor! A new voyage begins!",
      ),
      DialogueLine(
        'mission_start_2',
        Speaker.firstMate,
        'بادبان کھول دو، کپتان کا حکم ہے!',
        en: "Open the sails, captain's orders!",
      ),
    ],
  ),
  DialogueEvent.missionComplete: DialogueEntry(
    priority: DialoguePriority.critical,
    lines: [
      DialogueLine(
        'mission_complete_1',
        Speaker.firstMate,
        'مبارک ہو، کپتان! تم نے یہ جنگ جیت لی!',
        en: "Congratulations, Captain! You won this battle!",
      ),
    ],
  ),
  DialogueEvent.treasureFound: DialogueEntry(
    priority: DialoguePriority.important,
    cooldownSeconds: 4,
    lines: [
      DialogueLine(
        'treasure_found_1',
        Speaker.captainRed,
        'خزانہ! سونے کے سکے ہی سکے!',
        en: "Treasure! Gold coins everywhere!",
      ),
      DialogueLine(
        'treasure_found_2',
        Speaker.firstMate,
        'واہ! یہ صندوق تو سونے سے بھرا ہے!',
        en: "Wow! This chest is full of gold!",
      ),
    ],
  ),
  DialogueEvent.dockyardWelcome: DialogueEntry(
    priority: DialoguePriority.important,
    lines: [
      DialogueLine(
        'dock_welcome_1',
        Speaker.dockmaster,
        'خوش آمدید، کپتان! اپنے جہاز کو اگلی جنگ کے لیے تیار کرو!',
        en: "Welcome, Captain! Get your ship ready for the next battle!",
      ),
    ],
  ),
  DialogueEvent.dockyardRepair: DialogueEntry(
    cooldownSeconds: 3,
    lines: [
      DialogueLine(
        'dock_repair_1',
        Speaker.dockmaster,
        'لو، کپتان، تمہارا جہاز پھر سے نیا جیسا ہو گیا!',
        en: "There you go, Captain, your ship is good as new!",
      ),
    ],
  ),
  DialogueEvent.dockyardUpgrade: DialogueEntry(
    cooldownSeconds: 3,
    lines: [
      DialogueLine(
        'dock_upgrade_1',
        Speaker.dockmaster,
        'واہ، کپتان! اب تمہارا جہاز پہلے سے زیادہ طاقتور ہے!',
        en: "Wow, Captain! Your ship is stronger than ever!",
      ),
      DialogueLine(
        'dock_upgrade_2',
        Speaker.dockmaster,
        'یہ نیا توپ خانہ تمہاری طاقت بڑھا دے گا۔',
        en: "This new gunnery will boost your power.",
      ),
    ],
  ),
  DialogueEvent.dockyardIdle: DialogueEntry(
    priority: DialoguePriority.ambient,
    cooldownSeconds: 25,
    lines: [
      DialogueLine(
        'dock_idle_1',
        Speaker.dockmaster,
        'کچھ سکے جمع کرو، پھر نیا جہاز خرید سکتے ہو۔',
        en: "Collect some coins, then you can buy a new ship.",
      ),
      DialogueLine(
        'dock_idle_2',
        Speaker.dockmaster,
        'اچھا کپتان وہ ہے، جو جنگ سے پہلے اپنا جہاز تیار رکھے۔',
        en: "A good captain readies his ship before the battle.",
      ),
    ],
  ),
  DialogueEvent.dockyardNeedsRepair: DialogueEntry(
    priority: DialoguePriority.important,
    cooldownSeconds: 20,
    lines: [
      DialogueLine(
        'dock_needs_repair_1',
        Speaker.dockmaster,
        'کپتان، تمہارے جہاز کو مرمت کی ضرورت ہے۔',
        en: "Captain, your ship needs repairs.",
      ),
    ],
  ),
  DialogueEvent.dockyardNoCoins: DialogueEntry(
    priority: DialoguePriority.important,
    cooldownSeconds: 2,
    lines: [
      DialogueLine(
        'dock_no_coins_1',
        Speaker.dockmaster,
        'معاف کرنا، کپتان، اتنے سکے نہیں ہیں۔ پہلے کچھ دشمن ڈبو کر آؤ!',
        en: "Sorry, Captain, not enough coins. Sink some enemies first!",
      ),
    ],
  ),
  DialogueEvent.unlockShip: DialogueEntry(
    priority: DialoguePriority.important,
    lines: [
      DialogueLine(
        'unlock_ship_1',
        Speaker.dockmaster,
        'مبارک ہو! یہ شاندار جہاز اب تمہارا ہے!',
        en: "Congratulations! This magnificent ship is yours!",
      ),
    ],
  ),
  DialogueEvent.unlockWeapon: DialogueEntry(
    priority: DialoguePriority.important,
    lines: [
      DialogueLine(
        'unlock_weapon_1',
        Speaker.dockmaster,
        'نئی توپ تیار ہے! دشمن اب کانپیں گے!',
        en: "The new cannon is ready! The enemy will tremble!",
      ),
    ],
  ),
  DialogueEvent.bossIntro: DialogueEntry(
    priority: DialoguePriority.critical,
    lines: [
      DialogueLine(
        'boss_intro_1',
        Speaker.firstMate,
        'سمندر کا سب سے خطرناک قزاق تمہارے سامنے ہے!',
        en: "The most dangerous pirate of the sea is before you!",
      ),
    ],
  ),
  DialogueEvent.bossHalfHealth: DialogueEntry(
    priority: DialoguePriority.important,
    lines: [
      DialogueLine(
        'boss_half_1',
        Speaker.boss,
        'بس اتنا ہی؟ اب میرا اصل غصہ دیکھو!',
        en: "Is that all? Now see my true fury!",
      ),
    ],
  ),
  DialogueEvent.bossDefeated: DialogueEntry(
    priority: DialoguePriority.critical,
    lines: [
      DialogueLine(
        'boss_defeated_1',
        Speaker.boss,
        'نہیں! یہ ناممکن ہے... میرا جہاز!',
        en: "No! Impossible... my ship!",
      ),
    ],
  ),
  DialogueEvent.playerDefeated: DialogueEntry(
    priority: DialoguePriority.critical,
    lines: [
      DialogueLine(
        'player_defeated_1',
        Speaker.firstMate,
        'جہاز ڈوب رہا ہے! سب کشتیوں میں اترو!',
        en: "The ship is sinking! Everyone to the boats!",
      ),
    ],
  ),
  DialogueEvent.regionUnlocked: DialogueEntry(
    priority: DialoguePriority.important,
    lines: [
      DialogueLine(
        'region_unlocked_1',
        Speaker.firstMate,
        'نقشے پر نیا سمندر کھل گیا ہے، کپتان!',
        en: "A new sea has opened on the map, Captain!",
      ),
    ],
  ),
  DialogueEvent.becameKing: DialogueEntry(
    priority: DialoguePriority.critical,
    lines: [
      DialogueLine(
        'became_king_1',
        Speaker.captainRed,
        'آج سے سارا سمندر میرا ہے! میں ہوں شپ ریک کنگ!',
        en: "From today the whole sea is mine! I am the Ship Wreck King!",
      ),
    ],
  ),
};

/// Every line in the game; used for the voice-file manifest and tests.
Iterable<DialogueLine> get allDialogueLines =>
    kDialogue.values.expand((e) => e.lines);

/// Rotating messages for the loading screen.
const List<String> kLoadingMessages = [
  'Preparing the ocean world...',
  'Readying the pirate ships...',
  'Loading the cannons...',
  'The battle is about to begin!',
];
