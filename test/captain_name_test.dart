import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/data/dialogue_data.dart';
import 'package:ship_wreck_king/models/player_save_data.dart';
import 'package:ship_wreck_king/services/captain_name.dart';
import 'package:ship_wreck_king/services/save_service.dart';

void main() {
  test('the crew calls the player by name', () {
    expect(
      CaptainName.apply('Well done, Captain! The enemy is sinking!', 'Zohaib'),
      'Well done, Zohaib! The enemy is sinking!',
    );
    expect(
      CaptainName.apply('شاباش کپتان! دشمن ڈوب گیا!', 'زوہیب'),
      'شاباش زوہیب! دشمن ڈوب گیا!',
    );
  });

  test('names, titles and the generic word are left alone', () {
    for (final t in [
      'Captain Redbeard',
      'Captain One-Eye',
      'Captain Black Storm',
      'Captain level too low.',
      "Captain's Treasure",
      'A good captain keeps his ship ready.',
      'اچھا کپتان وہ ہے جو جنگ سے پہلے اپنا جہاز تیار رکھے۔',
      'کپتان سرخ داڑھی',
    ]) {
      expect(CaptainName.apply(t, 'Ali'), t, reason: t);
    }
    // No name set: unchanged.
    expect(CaptainName.apply('Careful, Captain!', ''), 'Careful, Captain!');
  });

  test('every crew line addressing the captain gets the name', () {
    var addressed = 0;
    for (final l in allDialogueLines) {
      final en = l.subtitleFor(false, 'Ali');
      expect(
        en.contains(RegExp(r'\bCaptain\b(?! Redbeard| One-Eye| Black Storm)')),
        isFalse,
        reason: l.id,
      );
      if (CaptainName.addressesCaptain(l.en)) addressed++;
    }
    expect(addressed, greaterThan(8));
  });

  test('names are cleaned and saved', () async {
    expect(CaptainName.clean('  Jack   Sparrow  '), 'Jack Sparrow');
    expect(CaptainName.isValid(' a '), isFalse);
    expect(CaptainName.clean('x' * 40).length, CaptainName.maxLength);
    final storage = MemoryStorage();
    await SaveService(storage)
        .save(PlayerSaveData.newGame()..captainName = 'Zohaib');
    expect((await SaveService(storage).load()).captainName, 'Zohaib');
  });
}
