import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:lpls/constants/file_types.dart';
import 'package:lpls/domain/entiy/entity.dart';
import 'package:lpls/domain/enum/enum.dart';
import 'package:lpls/utils/bpm_utils.dart';
import 'package:path/path.dart' as p;

class EffectFileManager {
  String? effectPath;

  void clear() => effectPath = null;

  Future<Effect<LPColor>> open({String? path}) async {
    final effectFilePath = path ?? await _pickEffectFile();
    final effect = await EffectFactory.readFile(File(effectFilePath));
    effectPath = effectFilePath;
    return effect;
  }

  Future<String> _pickEffectFile() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: [FileExtensions.effect],
    );
    final path = file?.path;
    if (path == null) {
      throw ConditionException(
        'picker result is null',
        'Effect open flow is cancelled',
      );
    }
    return path;
  }

  Future<void> save(Effect<LPColor>? effect, {bool saveAs = false}) async {
    if (effect == null || effect.frames.isEmpty) {
      throw ConditionException('effect is null', 'Effect is empty');
    }

    final bytes = _serializeEffect(effect);

    final currentPath = effectPath;
    if (!saveAs && currentPath != null) {
      await File(currentPath).writeAsBytes(bytes);
      return;
    }

    final uri = await FilePicker.saveFile(
      dialogTitle: 'Select output file',
      fileName:
          currentPath != null
              ? p.basename(currentPath)
              : FileExtensions.effectFileName,
      bytes: bytes,
    );
    if (uri == null) {
      throw ConditionException(
        'No effect to save',
        'Effect save flow cancelled',
      );
    }
    effectPath = uri.toFilePath();
  }

  Uint8List _serializeEffect(Effect<LPColor> effect) {
    if (effect is Effect<ColorMk1>) {
      final map = Mk1EffectSerializer().toMap(
        effect,
        bpm: BpmUtils.millisToBpm(effect.frameTime, effect.beats),
        palette: 'mk1',
      );
      return utf8.encode(jsonEncode(map));
    } else {
      final map = Mk2EffectSerializer().toMap(
        effect as Effect<ColorMk2>,
        bpm: BpmUtils.millisToBpm(effect.frameTime, effect.beats),
        palette: 'mk2',
      );
      return utf8.encode(jsonEncode(map));
    }
  }
}
