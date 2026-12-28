import 'dart:io';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lpls/domain/entiy/app_locales.dart';
import 'package:lpls/domain/service/settings_service.dart';
import 'package:lpls/feature/audio_slicer/audio_slicer_holder.dart';
import 'package:lpls/feature/audio_slicer/enum/snap_mode.dart';
import 'package:lpls/feature/audio_slicer/native/audio_core_ffi.dart';
import 'package:lpls/feature/audio_slicer/utils/tap_tempo.dart';
import 'package:path/path.dart' as p;

PeakPyramid _peaks(int totalFrames, int sampleRate) => PeakPyramid(
      levels: const [],
      totalFrames: totalFrames,
      sampleRate: sampleRate,
    );

void main() {
  group('SnapMode', () {
    test('bar fractions at 120 BPM match 4/4 grid anchored at zero', () {
      expect(SnapMode.barSeconds(120), closeTo(2.0, 1e-9));
      expect(SnapMode.bar.stepSeconds(120), closeTo(2.0, 1e-9));
      expect(SnapMode.half.stepSeconds(120), closeTo(1.0, 1e-9));
      expect(SnapMode.quarter.stepSeconds(120), closeTo(0.5, 1e-9));
      expect(SnapMode.eighth.stepSeconds(120), closeTo(0.25, 1e-9));
      expect(SnapMode.none.stepSeconds(120), 0);

      expect(SnapMode.quarter.snapSeconds(1.3, 120), closeTo(1.5, 1e-9));
      expect(SnapMode.eighth.snapSeconds(0.3, 120), closeTo(0.25, 1e-9));
      expect(SnapMode.bar.snapSeconds(1.3, 120), closeTo(2.0, 1e-9));
      expect(SnapMode.none.snapSeconds(1.3, 120), 1.3);
    });

    test('bar duration scales with BPM', () {
      expect(SnapMode.barSeconds(60), closeTo(4.0, 1e-9));
      expect(SnapMode.quarter.stepSeconds(60), closeTo(1.0, 1e-9));
    });
  });

  group('TapTempo', () {
    test('computes BPM from recent taps and resets after a pause', () {
      final tap = TapTempo();
      final base = DateTime.fromMillisecondsSinceEpoch(10000);

      expect(tap.tap(base), isNull);
      expect(
        tap.tap(base.add(const Duration(milliseconds: 500))),
        closeTo(120, 1e-9),
      );
      expect(
        tap.tap(base.add(const Duration(milliseconds: 1000))),
        closeTo(120, 1e-9),
      );

      expect(tap.tap(base.add(const Duration(milliseconds: 5000))), isNull);
      expect(
        tap.tap(base.add(const Duration(milliseconds: 5250))),
        closeTo(240, 1e-9),
      );

      tap.reset();
      expect(tap.tap(base.add(const Duration(milliseconds: 6000))), isNull);
    });
  });

  group('AudioSlicerHolder', () {
    test('intervals and intervalAt cover [0, totalFrames]', () {
      final holder = AudioSlicerHolder()
        ..setFile('song.wav', _peaks(500, 100))
        ..setCuts(const [100, 250, 400]);
      final state = holder.rState;

      expect(state.intervals, [0, 100, 250, 400, 500]);
      expect(state.intervalAt(0), 0);
      expect(state.intervalAt(99), 0);
      expect(state.intervalAt(100), 1);
      expect(state.intervalAt(400), 3);
      expect(state.intervalAt(500), isNull);
      expect(state.durationSeconds, 5.0);
    });

    test('visibleRange respects zoom and scroll', () {
      final holder = AudioSlicerHolder()
        ..setFile('song.wav', _peaks(1000, 100))
        ..setZoom(2)
        ..setScroll(0.5);

      expect(holder.rState.visibleRange(), (start: 250, end: 750));
    });
  });

  group('SettingsService', () {
    test('persists settings and ignores unknown or broken keys', () async {
      final tmp = await Directory.systemTemp.createTemp('lpls_settings_test_');
      addTearDown(() => tmp.delete(recursive: true));
      final configPath = p.join(tmp.path, SettingsService.fileName);
      File(configPath).writeAsStringSync(
        'bpm=140.50\ntheme=dark\nlocale=ru\n'
        'samplesOutputDir=${tmp.path}\n'
        'bpm=broken\nunknownKey=123\n# comment\n',
      );

      final service = SettingsService(configPath: configPath);
      await service.load();
      expect(service.settings.bpm, 140.5);
      expect(service.settings.theme, ThemeMode.dark);
      expect(service.settings.locale, AppLocales.ru);
      expect(service.settings.samplesOutputDir, tmp.path);

      await service.update(
        samplesOutputDir: null,
        clearSamplesOutputDir: true,
        bpm: 90,
      );
      final reloaded = SettingsService(configPath: configPath);
      await reloaded.load();
      expect(reloaded.settings.bpm, 90);
      expect(reloaded.settings.samplesOutputDir, isNull);
      expect(reloaded.settings.theme, ThemeMode.dark);
      expect(reloaded.settings.locale, AppLocales.ru);
      expect(File(configPath).readAsStringSync(), isNot(contains('snapMode')));
    });
  });
}
