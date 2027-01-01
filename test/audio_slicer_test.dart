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

      expect(tap.tap(base.add(const Duration(milliseconds: 6000))), isNull);
      expect(
        tap.tap(base.add(const Duration(milliseconds: 6250))),
        closeTo(240, 1e-9),
      );

      tap.reset();
      expect(tap.tap(base.add(const Duration(milliseconds: 7000))), isNull);
    });

    test('tapping full bars of a ~128 BPM track stays in bar mode', () {
      final tap = TapTempo();
      var now = DateTime.fromMillisecondsSinceEpoch(0);
      // Bar of 128 BPM in 4/4 = 1875 ms; simulate human jitter up to ~2.05 s.
      const gaps = [1875, 1920, 1840, 2050, 1860, 1890, 1900];
      double? bpm;
      for (final gap in gaps) {
        now = now.add(Duration(milliseconds: gap));
        final raw = tap.tap(now);
        if (raw != null) bpm = raw;
      }
      expect(bpm, isNotNull);
      // Bar rate ~32 BPM; multiplied by 4 beats per bar gives ~128 BPM.
      expect(bpm! * 4, closeTo(128, 3));
    });

    test('rejects occasional off-beat pause and double-click bounce', () {
      final tap = TapTempo();
      var now = DateTime.fromMillisecondsSinceEpoch(0);
      double? bpm;
      for (var i = 0; i < 6; i++) {
        final gap = i == 3 ? 1100 : 469; // one missed beat gap
        now = now.add(Duration(milliseconds: gap));
        bpm = tap.tap(now);
        if (i == 4) {
          // Accidental double click 40 ms after the real tap is ignored.
          expect(tap.tap(now.add(const Duration(milliseconds: 40))), bpm);
        }
      }
      expect(bpm, isNotNull);
      expect(bpm!, closeTo(128, 2));
    });
  });

  group('Excluded samples', () {
    test('excluded intervals are skipped in exportRanges and survive cuts', () {
      final holder = AudioSlicerHolder()
        ..setFile('song.wav', _peaks(1000, 100))
        ..setCuts(const [200, 500]);

      holder.toggleIntervalExcluded(1); // [200, 500)
      expect(holder.rState.isIntervalExcluded(1), isTrue);
      expect(holder.rState.totalSampleCount, 3);
      expect(holder.rState.excludedSampleCount, 1);
      expect(holder.rState.activeSampleCount, 2);
      expect(holder.rState.exportRanges, [
        (start: 0, end: 200),
        (start: 500, end: 1000),
      ]);

      // Adding an unrelated cut after it keeps [200, 500) excluded.
      holder.setCuts(const [200, 350, 500]);
      expect(holder.rState.excludedStarts, {200});

      holder.toggleIntervalExcluded(1); // restore [200, 350)
      expect(holder.rState.isIntervalExcluded(1), isFalse);
      expect(holder.rState.exportRanges, hasLength(4));

      for (var i = 0; i < holder.rState.totalSampleCount; i++) {
        holder.toggleIntervalExcluded(i);
      }
      expect(holder.rState.exportRanges, isEmpty);
      holder.clearExcluded();
      expect(holder.rState.exportRanges, hasLength(4));
    });

    test('levelForStep picks the level matching pixel resolution', () {
      Float32List zeros(int n) => Float32List(n);
      PeakLevel lvl(int step, int count) => PeakLevel(
            stepFrames: step,
            mins: zeros(count),
            maxs: zeros(count),
          );
      final pyramid = PeakPyramid(
        levels: [lvl(1024, 100), lvl(256, 400), lvl(64, 1600)],
        totalFrames: 102400,
        sampleRate: 44100,
      );
      expect(pyramid.levelForStep(300).stepFrames, 256);
      expect(pyramid.levelForStep(10).stepFrames, 64);
      expect(pyramid.levelForStep(5000).stepFrames, 1024);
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
      final rms = Float32List(100)..fillRange(0, 100, 0.4);
      final state = AudioSlicerHolder()
          .rState
          .copyWith(
            peaks: PeakPyramid(
              levels: [
                PeakLevel(
                  stepFrames: 64,
                  mins: mins,
                  maxs: maxs,
                  rms: rms,
                ),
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

      // centerY = 104, scale = 74. Peak tops ~44.8/163.2; RMS band 74.4..133.6.
      var foundAbove = 0;
      var foundBelow = 0;
      for (var x = 20; x < 180; x++) {
        if (isWavePixel(x, 90)) foundAbove++;
        if (isWavePixel(x, 120)) foundBelow++;
      }
      expect(foundAbove, greaterThan(100));
      expect(foundBelow, greaterThan(100));
    });
  });
}
