import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:lpls/constants/constants.dart';
import 'package:lpls/domain/entiy/entity.dart';
import 'package:lpls/utils/utils.dart';
import 'package:minisound/engine.dart';
import 'package:path/path.dart' as p;

/// Desktop project storage: `.lpp` (open/save) and `.lpls` (import/export).
class ProjectFileManager {
  String? projectPath;

  bool get isSaveAvailable => projectPath != null;

  Future<PadStructure> open(Engine engine, {String? path}) async {
    final lppPath =
        path ??
        await _pickFile(
          FileExtensions.tempProject,
          'Project open flow cancelled',
        );

    final structure = await PadStructureSerializer.readFile(lppPath, engine);
    projectPath = lppPath;
    return structure;
  }

  Future<void> saveProject(
    PadStructure structure, {
    bool saveAs = false,
  }) async {
    if (isPadStructureEmpty(structure)) {
      throw ConditionException('banks is empty', 'Project is empty');
    }

    final content = jsonEncode(PadStructureSerializer.serialize(structure));
    final bytes = Uint8List.fromList(utf8.encode(content));

    final currentPath = projectPath;
    if (!saveAs && currentPath != null) {
      await File(currentPath).writeAsBytes(bytes);
      return;
    }

    final uri = await FilePicker.saveFile(
      dialogTitle: 'Save project',
      fileName:
          currentPath != null
              ? p.basename(currentPath)
              : FileExtensions.tempProjectFileName,
      bytes: bytes,
    );
    if (uri == null) {
      throw ConditionException(
        'file picker result is null',
        'Project save flow is cancelled',
      );
    }
    projectPath = uri.toFilePath();
  }

  /// Unpacks a `.lpls` archive next to it and opens the project from there.
  Future<PadStructure> importProject(Engine engine) async {
    final archivePath = await _pickFile(
      FileExtensions.project,
      'Project import flow is cancelled',
    );
    final outputDir = p.withoutExtension(archivePath);
    final lppPath = await FileUtils.extractProject(archivePath, outputDir);
    return open(engine, path: lppPath);
  }

  /// Packs the project with all its effects and sounds into a `.lpls` archive.
  Future<void> exportProject(PadStructure structure) async {
    if (isPadStructureEmpty(structure)) {
      throw ConditionException('banks is empty', 'Project is empty!');
    }

    final archive = Archive();
    // Source file path -> path inside archive.
    final packed = <String, String>{};
    final usedNames = <String>{};

    Future<String> pack(File file, String dir) async {
      final existing = packed[file.path];
      if (existing != null) return existing;

      // Files with equal names from different folders must not collide.
      final name = p.basenameWithoutExtension(file.path);
      final ext = p.extension(file.path);
      var archivePath = '$dir/$name$ext';
      for (var i = 1; usedNames.contains(archivePath); i++) {
        archivePath = '$dir/${name}_$i$ext';
      }
      usedNames.add(archivePath);

      archive.addFile(ArchiveFile.bytes(archivePath, await file.readAsBytes()));
      return packed[file.path] = archivePath;
    }

    final serialized = <String, Map<String, Map<String, List<String>>>>{};
    for (final pageEntry in structure.entries) {
      final padMap = <String, Map<String, List<String>>>{};
      for (final padEntry in pageEntry.value.entries) {
        final bank = padEntry.value;
        padMap[padEntry.key.name] = {
          PadStructureSerializer.midiFilesField: [
            for (final file in bank.midiFiles) await pack(file, 'effects'),
          ],
          PadStructureSerializer.audioFilesField: [
            for (final file in bank.audioFiles) await pack(file, 'audio'),
          ],
        };
      }
      serialized[pageEntry.key.toString()] = padMap;
    }

    archive.addFile(
      ArchiveFile.string(
        'project.${FileExtensions.tempProject}',
        jsonEncode(serialized),
      ),
    );

    final currentPath = projectPath;
    final uri = await FilePicker.saveFile(
      dialogTitle: 'Export project to...',
      fileName:
          currentPath != null
              ? '${p.basenameWithoutExtension(currentPath)}.${FileExtensions.project}'
              : FileExtensions.projectFileName,
      bytes: ZipEncoder().encodeBytes(archive),
    );
    if (uri == null) {
      throw ConditionException(
        'file picker result is null',
        'Project export flow is cancelled',
      );
    }
  }

  Future<String> _pickFile(String extension, String cancelMessage) async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: [extension],
    );
    final path = file?.path;
    if (path == null) {
      throw ConditionException('file picker result is null', cancelMessage);
    }
    return path;
  }
}
