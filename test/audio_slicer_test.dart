import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lpls/domain/entiy/app_locales.dart';
import 'package:lpls/domain/service/settings_service.dart';
import 'package:lpls/feature/audio_slicer/audio_slicer_holder.dart';
import 'package:lpls/feature/audio_slicer/components/waveform_painter.dart';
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

    test('persists preview volume and ignores invalid volume values', () async {
      final tmp = await Directory.systemTemp.createTemp('lpls_vol_test_');
      addTearDown(() => tmp.delete(recursive: true));
      final configPath = p.join(tmp.path, SettingsService.fileName);
      File(configPath).writeAsStringSync('volume=broken\n');
      final broken = SettingsService(configPath: configPath);
      await broken.load();
      expect(broken.settings.volume, 1);

      await broken.update(volume: 0.35);
      final reloaded = SettingsService(configPath: configPath);
      await reloaded.load();
      expect(reloaded.settings.volume, closeTo(0.35, 1e-9));
    });
  });

  group('WaveformPainter', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('draws visible waveform bars for non-silent peaks', () async {
      const width = 200;
      const height = 200;
      final mins = Float32List(100)..fillRange(0, 100, -0.8);
      final maxs = Float32List(100)..fillRange(0, 100, 0.8);
      final state = AudioSlicerHolder()
          .rState
          .copyWith(
            peaks: PeakPyramid(
              levels: [
                PeakLevel(stepFrames: 64, mins: mins, maxs: maxs),
              ],
              totalFrames: 6400,
              sampleRate: 44100,
            ),
          );

      const waveColor = Color(0xFF112233);
      const theme = WaveformTheme(
        background: Color(0xFF000000),
        rulerBackground: Color(0xFF000000),
        wave: waveColor,
        waveCenter: Color(0xFF333333),
        grid: Color(0xFF010101),
        bar: Color(0xFF020202),
        cut: Color(0xFFFFC83D),
        cutHover: Color(0xFFFFE28A),
        playhead: Color(0xFFE81123),
        playingHighlight: Color(0x26E81123),
        text: Color(0xFF555555),
      );

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      WaveformPainter(
        state: state,
        theme: theme,
        hoveredCutIndex: -1,
        hoveredInterval: null,
      ).paint(canvas, const Size(200, 200));
      final image = await recorder.endRecording().toImage(width, height);
      final data = await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      final bytes = data!.buffer.asUint8List();

      bool isWavePixel(int x, int y) {
        final i = (y * width + x) * 4;
        return bytes[i] == 0x11 &&
            bytes[i + 1] == 0x22 &&
            bytes[i + 2] == 0x33 &&
            bytes[i + 3] == 0xFF;
      }

      // centerY = 26 + (200 - 26 - 18) / 2 = 104; peaks span ~47 px each side.
      var foundAbove = 0;
      var foundBelow = 0;
      for (var x = 20; x < 180; x++) {
        if (isWavePixel(x, 80)) foundAbove++;
        if (isWavePixel(x, 128)) foundBelow++;
      }
      expect(foundAbove, greaterThan(100));
      expect(foundBelow, greaterThan(100));
    });
  });
}
