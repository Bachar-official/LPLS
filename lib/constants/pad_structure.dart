import 'dart:convert';
import 'dart:io';

import 'package:lpls/domain/entiy/pad_bank.dart';
import 'package:lpls/domain/enum/pad.dart';
import 'package:minisound/player.dart' as minisound;
import 'package:path/path.dart' as p;

typedef PadStructure = Map<int, Map<Pad, PadBank>>;

abstract class PadStructureSerializer {
  static const midiFilesField = 'midiFiles';
  static const audioFilesField = 'audioFiles';

  static Map<String, dynamic> serialize(PadStructure structure) {
    return structure.map((rowIndex, padMap) {
      return MapEntry(
        rowIndex.toString(),
        padMap.map((pad, bank) => MapEntry(pad.name, bank.serialize())),
      );
    });
  }

  /// Reads a project (`.lpp`) file and loads all of its effects and sounds.
  ///
  /// File paths inside the project may be absolute (a project saved with
  /// "Save") or relative to the `.lpp` file (a project unpacked from `.lpls`).
  static Future<PadStructure> readFile(
    String lppPath,
    minisound.Player engine,
  ) async {
    final json = jsonDecode(await File(lppPath).readAsString());
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Project file has invalid structure');
    }
    return deserialize(json, engine, baseDir: p.dirname(lppPath));
  }

  static Future<PadStructure> deserialize(
    Map<String, dynamic> map,
    minisound.Player engine, {
    required String baseDir,
  }) async {
    File resolve(dynamic path) {
      final str = path as String;
      return File(p.isAbsolute(str) ? str : p.join(baseDir, str));
    }

    final PadStructure result = {};

    for (final pageEntry in map.entries) {
      final page = int.parse(pageEntry.key);
      final padMap = <Pad, PadBank>{};

      for (final padEntry in (pageEntry.value as Map).entries) {
        final pad = Pad.fromString(padEntry.key as String);
        final data = padEntry.value as Map;
        final midi = data[midiFilesField];
        final audio = data[audioFilesField];
        if (midi is! List) {
          throw FormatException('No $midiFilesField field for pad ${pad.name}');
        }
        if (audio is! List) {
          throw FormatException(
            'No $audioFilesField field for pad ${pad.name}',
          );
        }

        padMap[pad] = await PadBank.initial(engine).copyWith(
          midiFiles: midi.map(resolve).toList(),
          audioFiles: audio.map(resolve).toList(),
        );
      }

      result[page] = padMap;
    }
    return result;
  }

  /// Releases audio resources held by every bank of [structure].
  static void dispose(PadStructure structure) {
    for (final page in structure.values) {
      for (final bank in page.values) {
        bank.dispose();
      }
    }
  }
}
