import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lpls/domain/entiy/effect/effect.dart';
import 'package:lpls/domain/entiy/effect/effect_factory.dart';
import 'package:lpls/domain/entiy/pad_bank.dart';
import 'package:lpls/domain/enum/color_mk2.dart';
import 'package:minisound/player.dart';
import 'package:path/path.dart' as p;

import 'helpers/fake_minisound.dart';

void main() {
  useFakeMinisound();

  late Directory tmp;
  late List<File> effects;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('lpls_bank_test_');
    effects = [
      for (final beats in [1, 2, 3])
        File(p.join(tmp.path, 'e$beats.lpe'))..writeAsStringSync(
          EffectFactory.toJson(
            Effect<ColorMk2>(frameTime: 500, frames: const [], beats: beats),
            palette: 'mk2',
          ),
        ),
    ];
  });

  tearDown(() => tmp.delete(recursive: true));

  test('trigger cycles through effects', () async {
    var bank = await PadBank.initial(Player()).copyWith(midiFiles: effects);
    final played = <int>[];
    for (var i = 0; i < 4; i++) {
      played.add(bank.currentEffect!.beats);
      bank = await bank.trigger();
    }
    expect(played, [1, 2, 3, 1]);
  });

  test('effect index stays valid after files are removed', () async {
    var bank = await PadBank.initial(Player()).copyWith(midiFiles: effects);
    bank = await bank.trigger();
    bank = await bank.trigger(); // points to the 3rd effect
    bank = await bank.copyWith(midiFiles: effects.sublist(0, 1));
    expect(bank.currentEffect!.beats, 1);

    bank = await bank.copyWith(midiFiles: []);
    expect(bank.currentEffect, isNull);
    bank = await bank.addFile(effects[1], true);
    expect(bank.currentEffect!.beats, 2);
  });

  test('volume is kept between copies', () async {
    final bank = PadBank.initial(Player())..allVolume = 0.8;
    final copy = await bank.copyWith(midiFiles: effects);
    expect(copy.volume, 0.8);
  });

  test('reorder moves file to the final index', () async {
    var bank = await PadBank.initial(Player()).copyWith(midiFiles: effects);
    bank = await bank.reorderFiles(0, 2, isMidi: true);
    expect(bank.effects.map((e) => e.beats), [2, 3, 1]);
    bank = await bank.reorderFiles(2, 0, isMidi: true);
    expect(bank.effects.map((e) => e.beats), [1, 2, 3]);
  });
}
