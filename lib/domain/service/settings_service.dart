import 'dart:io';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:lpls/domain/entiy/app_locales.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Persistent application settings stored in `settings.cfg` inside the
/// application support directory.
///
/// Format: plain `key=value` lines, `#` comments, unknown keys ignored.
class AppSettings {
  final String? samplesOutputDir;
  final double bpm;
  final double volume;
  final ThemeMode theme;
  final AppLocales locale;

  const AppSettings({
    this.samplesOutputDir,
    this.bpm = 120,
    this.volume = 1,
    this.theme = ThemeMode.system,
    this.locale = AppLocales.en,
  });

  AppSettings copyWith({
    String? samplesOutputDir,
    bool clearSamplesOutputDir = false,
    double? bpm,
    double? volume,
    ThemeMode? theme,
    AppLocales? locale,
  }) =>
      AppSettings(
        samplesOutputDir: clearSamplesOutputDir
            ? null
            : samplesOutputDir ?? this.samplesOutputDir,
        bpm: bpm ?? this.bpm,
        volume: volume ?? this.volume,
        theme: theme ?? this.theme,
        locale: locale ?? this.locale,
      );
}

class SettingsService {
  static const fileName = 'settings.cfg';
  static const keySamplesOutputDir = 'samplesOutputDir';
  static const keyBpm = 'bpm';
  static const keyVolume = 'volume';
  static const keyTheme = 'theme';
  static const keyLocale = 'locale';

  AppSettings _settings = const AppSettings();
  String? _configPath;

  /// Optional override for [load]/[save], primarily for tests.
  SettingsService({String? configPath}) : _configPath = configPath;

  AppSettings get settings => _settings;

  /// Reads `settings.cfg`, creating the support directory if needed.
  Future<void> load() async {
    _configPath ??= await _resolveConfigPath();

    final file = File(_configPath!);
    if (!file.existsSync()) return;

    final values = <String, String>{};
    for (final rawLine in file.readAsLinesSync()) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final eq = line.indexOf('=');
      if (eq <= 0) continue;
      final key = line.substring(0, eq).trim();
      final value = line.substring(eq + 1).trim();
      if ((key == keyBpm || key == keyVolume) &&
          double.tryParse(value) == null) {
        continue;
      }
      values[key] = value;
    }

    final dirValue = values[keySamplesOutputDir];
    final bpmValue = double.tryParse(values[keyBpm] ?? '');
    final volumeValue = double.tryParse(values[keyVolume] ?? '');
    final themeValue = values[keyTheme];
    final localeValue = values[keyLocale];

    _settings = AppSettings(
      samplesOutputDir:
          dirValue != null && dirValue.isNotEmpty ? dirValue : null,
      bpm: bpmValue != null && bpmValue >= 20 && bpmValue <= 400
          ? bpmValue
          : 120,
      volume: volumeValue != null && volumeValue >= 0 && volumeValue <= 1
          ? volumeValue
          : 1,
      theme: switch (themeValue) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        'system' => ThemeMode.system,
        _ => ThemeMode.system,
      },
      locale: switch (localeValue) {
        'en' => AppLocales.en,
        'ru' => AppLocales.ru,
        _ => AppLocales.en,
      },
    );
  }

  Future<void> update({
    String? samplesOutputDir,
    bool clearSamplesOutputDir = false,
    double? bpm,
    double? volume,
    ThemeMode? theme,
    AppLocales? locale,
  }) async {
    _settings = _settings.copyWith(
      samplesOutputDir: samplesOutputDir,
      clearSamplesOutputDir: clearSamplesOutputDir,
      bpm: bpm,
      volume: volume,
      theme: theme,
      locale: locale,
    );
    await save();
  }

  Future<void> save() async {
    _configPath ??= await _resolveConfigPath();

    final s = _settings;
    final themeName = switch (s.theme) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };

    final buffer = StringBuffer()
      ..writeln('# LPLS settings')
      ..writeln('$keyBpm=${s.bpm.toStringAsFixed(2)}')
      ..writeln('$keyVolume=${s.volume.toStringAsFixed(2)}')
      ..writeln('$keyTheme=$themeName')
      ..writeln('$keyLocale=${s.locale.name}');
    if (s.samplesOutputDir != null) {
      buffer.writeln('$keySamplesOutputDir=${s.samplesOutputDir}');
    }

    final target = File(_configPath!);
    final temp = File('${_configPath!}.tmp');
    await temp.writeAsString(buffer.toString());
    if (target.existsSync()) await target.delete();
    await temp.rename(target.path);
  }

  Future<String> _resolveConfigPath() async {
    final dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    return p.join(dir.path, fileName);
  }
}
