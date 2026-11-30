import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ship_wreck_king/data/dialogue_data.dart';
import 'package:ship_wreck_king/data/missions_data.dart';
import 'package:ship_wreck_king/data/regions_data.dart';
import 'package:ship_wreck_king/data/ships_data.dart';
import 'package:ship_wreck_king/data/weapons_data.dart';
import 'package:ship_wreck_king/game/progression/progression_manager.dart';
import 'package:ship_wreck_king/models/player_save_data.dart';
import 'package:ship_wreck_king/services/localization.dart';
import 'package:ship_wreck_king/services/save_service.dart';

final urdu = RegExp(r'[؀-ۿ]');

void main() {
  tearDown(() => L.language.value = 'en');

  test('English is the default and passes through unchanged', () {
    expect(L.t('Start Game'), 'Start Game');
  });

  test('Urdu mode translates exact strings and templates', () {
    L.language.value = 'ur';
    expect(L.t('Start Game'), 'کھیل شروع کریں');
    expect(L.t('Pirate Skiff Upgrades'), 'قزاق کشتی کی اپ گریڈز');
    expect(L.t('Level 2/6'), 'لیول 2/6');
    expect(L.t('Something new'), 'Something new'); // safe fallback
  });

  test('every data name, description and message has an Urdu translation', () {
    L.language.value = 'ur';
    final texts = [
      for (final s in kShips) ...[s.name, s.description],
      for (final w in kWeapons) ...[w.name, w.description],
      for (final r in kRegions) ...[r.name, r.description],
      for (final m in kMissions) ...[m.title, m.description],
      ...kTxMessages.values,
      ...kSpeakerNames.values,
      ...kLoadingMessages,
    ];
    for (final t in texts) {
      expect(urdu.hasMatch(L.t(t)), isTrue, reason: t);
    }
  });

  test('dialogue has Urdu voice script and English subtitle', () {
    for (final l in allDialogueLines) {
      expect(urdu.hasMatch(l.spoken('ur')), isTrue, reason: l.id);
      expect(urdu.hasMatch(l.spoken('en')), isFalse, reason: l.id);
      expect(l.voiceAsset('ur'), 'audio/voices/ur/${l.id}.m4a');
    }
  });

  test('text and voice languages are saved independently', () async {
    final storage = MemoryStorage();
    final d = PlayerSaveData.newGame()
      ..settings.textLanguage = 'en'
      ..settings.voiceLanguage = 'ur';
    await SaveService(storage).save(d);
    final back = await SaveService(storage).load();
    expect(back.settings.textLanguage, 'en');
    expect(back.settings.voiceLanguage, 'ur');
    final bad = SaveService.decode('{"settings":{"textLanguage":"fr"}}')!;
    expect(bad.settings.textLanguage, 'en');
    expect(bad.settings.voiceLanguage, 'en');
  });

  test(
    'every dialogue line has a bundled voice recording in both languages',
    () {
      for (final l in allDialogueLines) {
        for (final lang in ['ur', 'en']) {
          final f = File('assets/${l.voiceAsset(lang)}');
          expect(f.existsSync(), isTrue, reason: f.path);
          expect(f.lengthSync(), greaterThan(4000), reason: f.path);
        }
      }
    },
  );

  test('transaction messages exist for every result', () {
    for (final r in TxResult.values) {
      expect(kTxMessages[r], isNotNull);
    }
  });
}
