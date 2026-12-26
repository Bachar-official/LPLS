import 'dart:io';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;

abstract class FileUtils {
  static String getBaseName(String path) => p.basename(path);

  /// Extension of [path] without the dot, in lower case.
  static String getExtension(String path) =>
      p.extension(path).replaceFirst('.', '').toLowerCase();

  /// Unpacks a `.lpls` archive into [outputDir].
  static Future<void> extractLpls(String archivePath, String outputDir) async {
    final bytes = await File(archivePath).readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);
    final root = p.normalize(p.absolute(outputDir));

    for (final file in archive) {
      final target = p.normalize(p.join(root, file.name));
      // Protect from archive entries like `../../something`.
      if (!p.isWithin(root, target)) {
        throw FormatException('Invalid path in archive: ${file.name}');
      }
      if (file.isFile) {
        final outFile = File(target);
        await outFile.create(recursive: true);
        await outFile.writeAsBytes(file.content);
      } else {
        await Directory(target).create(recursive: true);
      }
    }
  }

  /// Unpacks a `.lpls` archive into [outputDir] and returns the path
  /// of the project (`.lpp`) file inside it.
  ///
  /// The `.lpp` file name does not have to match the archive name.
  static Future<String> extractProject(
    String archivePath,
    String outputDir,
  ) async {
    await extractLpls(archivePath, outputDir);
    final lppPath = await findProjectFile(outputDir);
    if (lppPath == null) {
      throw const FormatException('No project (.lpp) file found in archive');
    }
    return lppPath;
  }

  /// Finds the shallowest `.lpp` file inside [dir].
  static Future<String?> findProjectFile(String dir) async {
    final lppFiles =
        await Directory(dir)
            .list(recursive: true)
            .where((e) => e is File && getExtension(e.path) == 'lpp')
            .map((e) => e.path)
            .toList();
    if (lppFiles.isEmpty) return null;
    lppFiles.sort((a, b) => p.split(a).length.compareTo(p.split(b).length));
    return lppFiles.first;
  }
}
