import 'dart:io';

import 'package:lpls/constants/file_types.dart';
import 'package:lpls/domain/enum/mode.dart';
import 'package:lpls/utils/file_utils.dart';

/// Whether [file] can be placed on a pad in the given [mode].
bool isFileSupported(Mode mode, File file) {
  final extension = FileUtils.getExtension(file.path);
  return switch (mode) {
    Mode.audio => FileExtensions.audio.contains(extension),
    Mode.midi => extension == FileExtensions.effect,
  };
}

void checkFileExtension(Mode mode, File file) {
  if (isFileSupported(mode, file)) return;
  throw switch (mode) {
    Mode.audio => Exception(
      'Invalid file type. Only audio files are supported.',
    ),
    Mode.midi => Exception(
      'Invalid file type. In MIDI mode only LPE files supported.',
    ),
  };
}
