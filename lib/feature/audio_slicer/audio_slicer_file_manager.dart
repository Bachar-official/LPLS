import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:lpls/domain/service/settings_service.dart';
import 'package:lpls/feature/audio_slicer/audio_slicer_state.dart';
import 'package:lpls/feature/audio_slicer/native/audio_core_ffi.dart';
import 'package:lpls/utils/file_utils.dart';
import 'package:path/path.dart' as p;

/// Handles output directory selection and WAV slice export.
class AudioSlicerFileManager {
  final SettingsService settings;

  AudioSlicerFileManager({required this.settings});

  /// Returns the valid directory from settings, or `null` if unset/missing.
  String? get configuredOutputDir {
    final dir = settings.settings.samplesOutputDir;
    if (dir == null || dir.isEmpty) return null;
    final entity = Directory(dir);
    if (!entity.existsSync()) return null;
    try {
      entity.statSync();
    } catch (_) {
      return null;
    }
    return dir;
  }

  /// Opens the OS directory picker. Returns `null` if the user cancelled.
  Future<String?> pickOutputDir({String? dialogTitle}) async {
    final uri = await FilePicker.pickDirectory(
      dialogTitle: dialogTitle,
      initialDirectory: configuredOutputDir,
    );
    if (uri == null || uri.scheme != 'file') return null;
    return uri.toFilePath(windows: Platform.isWindows);
  }

  /// Resolves output directory for Save / Save As and persists it when picked.
  Future<String?> resolveOutputDir({
    required bool saveAs,
    String? dialogTitle,
  }) async {
    if (!saveAs) {
      final existing = configuredOutputDir;
      if (existing != null) return existing;
    }
    final picked = await pickOutputDir(dialogTitle: dialogTitle);
    if (picked == null) return null;
    await settings.update(samplesOutputDir: picked);
    return picked;
  }

  /// Exports every range into a separate WAV file in [outputDir].
  /// Returns the list of created paths.
  Future<List<String>> exportSlices({
    required AudioDecoder decoder,
    required String sourcePath,
    required List<SampleRange> ranges,
    required String outputDir,
  }) async {
    final out = Directory(outputDir);
    if (!out.existsSync()) {
      throw FileSystemException('Output directory does not exist', outputDir);
    }

    final base = FileUtils.getBaseName(sourcePath);
    final stem = p.basenameWithoutExtension(base);
    final saved = <String>[];
    final usedNames = <String>{};

    for (final range in ranges) {
      final start = range.start;
      final length = range.end - start;
      if (length <= 0) continue;

      final path = _nextAvailablePath(out, stem, saved.length + 1, usedNames);
      try {
        decoder.export(start, length, path);
      } catch (_) {
        // Remove a potentially truncated WAV header on failure.
        if (File(path).existsSync()) {
          try {
            File(path).deleteSync();
          } catch (_) {}
        }
        rethrow;
      }
      saved.add(path);
    }
    return saved;
  }

  String _nextAvailablePath(
    Directory dir,
    String stem,
    int index,
    Set<String> usedNames,
  ) {
    for (var n = index; ; n++) {
      final suffix = n.toString().padLeft(2, '0');
      final candidate = p.join(dir.path, '${stem}_$suffix.wav');
      if (!File(candidate).existsSync() && usedNames.add(candidate)) {
        return candidate;
      }
    }
  }
}
