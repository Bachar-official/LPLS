import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lpls/constants/pad_structure.dart';
import 'package:lpls/domain/entiy/effect/effect.dart';
import 'package:lpls/domain/entiy/effect/effect_factory.dart';
import 'package:lpls/domain/enum/color_mk2.dart';
import 'package:lpls/domain/enum/pad.dart';
import 'package:lpls/utils/file_utils.dart';
import 'package:minisound/engine.dart';
import 'package:path/path.dart' as p;

import 'helpers/fake_minisound.dart';

void main() {
  useFakeMinisound();

  late Directory tmp;
  late Engine engine;

  final effectJson = EffectFactory.toJson(
    const Effect<ColorMk2>(frameTime: 500, frames: [], beats: 1),
    palette: 'mk2',
  );

  String lpp(List<String> midiFiles) => jsonEncode({
    '0': {
      Pad.a1.name: {'midiFiles': midiFiles, 'audioFiles': <String>[]},
    },
  });

  Future<String> writeArchive(String name, Map<String, String> files) async {
    final archive = Archive();
    files.forEach((path, content) {
      archive.addFile(ArchiveFile.string(path, content));
    });
    final file = File(p.join(tmp.path, name));
    await file.writeAsBytes(ZipEncoder().encodeBytes(archive));
    return file.path;
  }

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('lpls_test_');
    engine = Engine();
  });

  tearDown(() => tmp.delete(recursive: true));

  test('extracts archive whose .lpp name differs from archive name', () async {
    final archivePath = await writeArchive('my_song.lpls', {
      'project.lpp': lpp(['effects/e.lpe']),
      'effects/e.lpe': effectJson,
    });

    final lppPath = await FileUtils.extractProject(
      archivePath,
      p.join(tmp.path, 'out'),
    );
    expect(p.basename(lppPath), 'project.lpp');

    final structure = await PadStructureSerializer.readFile(lppPath, engine);
    final bank = structure[0]![Pad.a1]!;
    expect(
      bank.midiFiles.single.path,
      p.join(tmp.path, 'out', 'effects', 'e.lpe'),
    );
    expect(bank.effects, hasLength(1));
  });

  test('reads .lpp with absolute paths', () async {
    final effect = File(p.join(tmp.path, 'abs.lpe'))
      ..writeAsStringSync(effectJson);
    final lppFile =
        File(p.join(tmp.path, 'dir', 'saved.lpp'))
          ..createSync(recursive: true)
          ..writeAsStringSync(lpp([effect.path]));

    final structure = await PadStructureSerializer.readFile(
      lppFile.path,
      engine,
    );
    expect(structure[0]![Pad.a1]!.midiFiles.single.path, effect.path);
  });

  test('rejects archive entries outside of output dir', () async {
    final archivePath = await writeArchive('evil.lpls', {'../evil.txt': 'x'});
    await expectLater(
      FileUtils.extractLpls(archivePath, p.join(tmp.path, 'out')),
      throwsFormatException,
    );
    expect(File(p.join(tmp.path, 'evil.txt')).existsSync(), isFalse);
  });

  test('fails on archive without .lpp', () async {
    final archivePath = await writeArchive('empty.lpls', {'readme.txt': 'x'});
    await expectLater(
      FileUtils.extractProject(archivePath, p.join(tmp.path, 'out')),
      throwsFormatException,
    );
  });
}
