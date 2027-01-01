import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:lpls/domain/entiy/manager_deps.dart';
import 'package:lpls/domain/service/settings_service.dart';
import 'package:lpls/feature/audio_slicer/audio_slicer_file_manager.dart';
import 'package:lpls/feature/audio_slicer/audio_slicer_holder.dart';
import 'package:lpls/feature/audio_slicer/audio_slicer_state.dart';
import 'package:lpls/feature/audio_slicer/enum/snap_mode.dart';
import 'package:lpls/feature/audio_slicer/enum/slicer_tool.dart';
import 'package:lpls/feature/audio_slicer/native/audio_core_ffi.dart';
import 'package:lpls/feature/audio_slicer/utils/tap_tempo.dart';
import 'package:lpls/feature/home/home_manager.dart';
import 'package:lpls/l10n/app_localizations.dart';
import 'package:lpls/utils/file_utils.dart';
import 'package:lpls/utils/ui_utils.dart';
import 'package:minisound/player_flutter.dart' as minisound;
import 'package:path/path.dart' as p;

/// Keeps preview sounds alive on Windows to avoid a minisound_ffi heap crash
/// when they are garbage collected (see PadBank._retiredSounds).
final _retiredPreviewSounds = <minisound.LoadedSound>[];

class AudioSlicerManager {
  static const allowedExtensions = ['wav', 'mp3'];

  final AudioSlicerHolder holder;
  final AudioSlicerFileManager fileManager;
  final SettingsService settings;
  final ManagerDeps deps;
  final HomeManager homeManager;
  final minisound.Player audioEngine;
  final TapTempo tapTempo = TapTempo();

  AudioDecoder? _decoder;
  minisound.LoadedSound? _previewSound;
  Timer? _previewTimer;
  Timer? _volumeSaveTimer;
  File? _previewFile;

  AudioSlicerManager({
    required this.holder,
    required this.fileManager,
    required this.settings,
    required this.deps,
    required this.homeManager,
    required this.audioEngine,
  });

  AudioSlicerState get state => holder.rState;

  AppLocalizations get _locale =>
      AppLocalizations.of(deps.navigatorKey.currentContext!);

  /// Opens a WAV/MP3 file via picker, or loads [path] / dropped [file] directly.
  Future<void> openFile({String? path, File? file}) async {
    String? target = path ?? file?.path;
    if (target == null) {
      final result = await FilePicker.pickFile(
        dialogTitle: _locale.open,
        type: FileType.custom,
        allowedExtensions: allowedExtensions,
      );
      if (result == null) {
        debug(deps, 'Audio slicer open cancelled');
        return;
      }
      target = result.path;
    }
    final pathToOpen = target!;

    if (!allowedExtensions.contains(FileUtils.getExtension(pathToOpen))) {
      warning(
        deps,
        'Unsupported audio format: ${FileUtils.getExtension(pathToOpen)}',
        scaffoldMessage: _locale.slicer_unsupported_format,
      );
      return;
    }

    stopPreview();
    tapTempo.reset();
    holder.setLoading(true);
    try {
      // Yield one frame so the progress indicator can paint before decoding.
      await Future<void>.delayed(Duration.zero);
      final decoder = AudioDecoder.open(pathToOpen);
      _decoder?.dispose();
      _decoder = decoder;
      final peaks = PeakPyramid.build(decoder);
      holder.setFile(pathToOpen, peaks);
      debug(
        deps,
        'Loaded ${p.basename(pathToOpen)}: ${peaks.totalFrames} frames @ ${peaks.sampleRate} Hz',
      );
    } catch (e, s) {
      catchException(deps, e, stackTrace: s);
    } finally {
      holder.setLoading(false);
    }
  }

  Future<void> onFilesDropped(List<File> files) async {
    for (final file in files) {
      if (allowedExtensions.contains(FileUtils.getExtension(file.path))) {
        await openFile(file: file);
        return;
      }
    }
    warning(
      deps,
      'No supported audio files dropped',
      scaffoldMessage: _locale.slicer_unsupported_format,
    );
  }

  /// Adds a cut at [frame], snapped to the current grid.
  void addCut(int frame) {
    final decoder = _decoder;
    if (decoder == null) return;
    final total = decoder.totalFrames;
    if (total <= 1) return;

    final seconds = frame / decoder.sampleRate;
    final snapped = state.snapMode.snapSeconds(seconds, state.bpm);
    var target = (snapped * decoder.sampleRate).round().clamp(1, total - 1);

    // Avoid duplicate cuts within 1 ms.
    const minDistanceMs = 1;
    final minDistance = (decoder.sampleRate * minDistanceMs / 1000).round();
    if (state.cuts.any((cut) => (cut - target).abs() <= minDistance) ||
        target <= minDistance ||
        total - target <= minDistance) {
      return;
    }

    final cuts = [...state.cuts, target]..sort();
    holder.setCuts(cuts);
  }

  /// Removes the cut closest to [frame] within [toleranceFrames].
  void removeNearestCut(int frame, {required int toleranceFrames}) {
    final cuts = state.cuts;
    if (cuts.isEmpty) return;

    var bestIndex = -1;
    var bestDistance = toleranceFrames;
    for (var i = 0; i < cuts.length; i++) {
      final distance = (cuts[i] - frame).abs();
      if (distance <= bestDistance) {
        bestDistance = distance;
        bestIndex = i;
      }
    }
    if (bestIndex == -1) return;

    holder.setCuts([...cuts]..removeAt(bestIndex));
  }

  void undoLastCut() {
    final cuts = state.cuts;
    if (cuts.isEmpty) return;
    holder.setCuts(cuts.sublist(0, cuts.length - 1));
  }

  void setTool(SlicerTool tool) {
    if (tool == state.tool) return;
    stopPreview();
    holder.setTool(tool);
  }

  void setSnapMode(SnapMode mode) => holder.setSnapMode(mode);

  void setBpm(double bpm) {
    final clamped = bpm.clamp(20.0, 400.0);
    holder.setBpm(clamped);
    unawaited(settings.update(bpm: clamped));
  }

  void tapBpm() {
    final raw = tapTempo.tap();
    if (raw == null) return;
    // In bar mode one tap spans a full 4/4 bar (4 quarter-note beats).
    final bpm = state.tapByBars ? raw * 4 : raw;
    setBpm(bpm.roundToDouble());
  }

  void setTapByBars(bool value) => holder.setTapByBars(value);

  void toggleIntervalExcluded(int index) {
    if (state.totalFrames == null) return;
    holder.toggleIntervalExcluded(index);
    if (state.isIntervalExcluded(index) &&
        state.playingInterval == index) {
      stopPreview();
    }
  }

  void restoreExcludedSamples() => holder.clearExcluded();

  void setZoom(double zoom) => holder.setZoom(zoom.clamp(1.0, 64.0));

  void setScroll(double scroll) => holder.setScroll(scroll.clamp(0.0, 1.0));

  double _volumeBeforeMute = 1;

  void setVolume(double volume) {
    final clamped = volume.clamp(0.0, 1.0);
    if (clamped > 0) _volumeBeforeMute = clamped;
    holder.setVolume(clamped);
    final sound = _previewSound;
    if (sound != null) sound.volume = clamped;
    _volumeSaveTimer?.cancel();
    _volumeSaveTimer = Timer(const Duration(milliseconds: 300), () {
      unawaited(settings.update(volume: clamped));
    });
  }

  void toggleMute() {
    if (state.volume > 0.001) {
      _volumeBeforeMute = state.volume;
      setVolume(0);
    } else {
      setVolume(_volumeBeforeMute > 0 ? _volumeBeforeMute : 1);
    }
  }

  /// Previews [intervalIndex] by exporting it to a temporary WAV and playing
  /// it through minisound, so the preview matches the saved sample exactly.
  Future<void> previewInterval(int intervalIndex) async {
    final decoder = _decoder;
    final intervals = state.intervals;
    if (decoder == null ||
        intervalIndex < 0 ||
        intervalIndex >= intervals.length - 1 ||
        state.isIntervalExcluded(intervalIndex)) {
      return;
    }
    if (state.playingInterval == intervalIndex) {
      stopPreview();
      return;
    }

    stopPreview();
    final start = intervals[intervalIndex];
    final length = intervals[intervalIndex + 1] - start;
    if (length <= 0) return;

    try {
      final temp = File(
        p.join(
          Directory.systemTemp.path,
          'lpls_preview_${DateTime.now().microsecondsSinceEpoch}.wav',
        ),
      );
      decoder.export(start, length, temp.path);
      _previewFile = temp;

      final sound = await audioEngine.loadSoundFile(temp.path);
      _previewSound = sound;
      sound.volume = state.volume;
      holder.setPlaying(interval: intervalIndex, frame: start);
      sound.play();

      _previewTimer = Timer.periodic(const Duration(milliseconds: 33), (_) {
        final active = _previewSound;
        if (active == null) return;
        final elapsedFrames =
            (active.cursor.inMilliseconds * decoder.sampleRate / 1000).round();
        final frame = start + elapsedFrames;
        if (frame >= start + length) {
          stopPreview();
        } else {
          holder.updatePlayhead(frame);
        }
      });
    } catch (e, s) {
      stopPreview();
      catchException(deps, e, stackTrace: s);
    }
  }

  void stopPreview() {
    _previewTimer?.cancel();
    _previewTimer = null;
    final sound = _previewSound;
    _previewSound = null;
    if (sound != null) {
      sound.stop();
      if (Platform.isWindows) _retiredPreviewSounds.add(sound);
    }
    final temp = _previewFile;
    _previewFile = null;
    if (temp != null && temp.existsSync()) {
      try {
        temp.deleteSync();
      } catch (_) {}
    }
    if (state.playingInterval != null) holder.stopPlaying();
  }

  /// Saves all current intervals as WAV files into the configured directory.
  Future<void> save({bool saveAs = false}) async {
    final decoder = _decoder;
    final filePath = state.filePath;
    if (decoder == null || filePath == null) {
      warning(
        deps,
        'No audio file loaded',
        scaffoldMessage: _locale.slicer_no_file,
      );
      return;
    }

    final ranges = state.exportRanges;
    if (ranges.isEmpty) {
      warning(
        deps,
        'All samples excluded from export',
        scaffoldMessage: _locale.slicer_all_excluded,
      );
      return;
    }

    final dir = await fileManager.resolveOutputDir(
      saveAs: saveAs,
      dialogTitle: _locale.slicer_pick_output_dir,
    );
    if (dir == null) {
      debug(deps, 'Samples output directory selection cancelled');
      return;
    }

    stopPreview();
    holder.setLoading(true);
    try {
      await Future<void>.delayed(Duration.zero);
      final paths = await fileManager.exportSlices(
        decoder: decoder,
        sourcePath: filePath,
        ranges: ranges,
        outputDir: dir,
      );
      debug(deps, 'Saved ${paths.length} samples to $dir');
      success(
        deps,
        'Saved ${paths.length} samples',
        scaffoldMessage: _locale.slicer_saved(paths.length),
      );
    } catch (e, s) {
      catchException(deps, e, stackTrace: s);
    } finally {
      holder.setLoading(false);
    }
  }

  void clear() {
    stopPreview();
    _decoder?.dispose();
    _decoder = null;
    tapTempo.reset();
    holder.clearFile();
  }
}
