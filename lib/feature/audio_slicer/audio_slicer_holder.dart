import 'package:flutter_riverpod/legacy.dart';
import 'package:lpls/feature/audio_slicer/audio_slicer_state.dart';
import 'package:lpls/feature/audio_slicer/enum/snap_mode.dart';
import 'package:lpls/feature/audio_slicer/enum/slicer_tool.dart';
import 'package:lpls/feature/audio_slicer/native/audio_core_ffi.dart';

class AudioSlicerHolder extends StateNotifier<AudioSlicerState> {
  AudioSlicerHolder({double initialBpm = 120})
      : super(AudioSlicerState(bpm: initialBpm));

  AudioSlicerState get rState => state;

  void setFile(String path, PeakPyramid peaks) {
    state = state.copyWith(
      filePath: path,
      peaks: peaks,
      cuts: const [],
      excludedStarts: const {},
      zoom: 1,
      scroll: 0,
      clearPlayingInterval: true,
      clearPlayheadFrame: true,
    );
  }

  void clearFile() {
    state = state.copyWith(
      clearFilePath: true,
      clearPeaks: true,
      cuts: const [],
      excludedStarts: const {},
      zoom: 1,
      scroll: 0,
      clearPlayingInterval: true,
      clearPlayheadFrame: true,
    );
  }

  void setCuts(List<int> cuts) => state = state.copyWith(cuts: cuts);

  void toggleIntervalExcluded(int index) {
    final list = state.intervals;
    if (index < 0 || index >= list.length - 1) return;
    final start = list[index];
    final next = {...state.excludedStarts};
    if (!next.add(start)) next.remove(start);
    state = state.copyWith(excludedStarts: next);
  }

  void clearExcluded() => state = state.copyWith(excludedStarts: const {});

  void setTapByBars(bool value) => state = state.copyWith(tapByBars: value);

  void setTool(SlicerTool tool) => state = state.copyWith(tool: tool);

  void setSnapMode(SnapMode mode) =>
      state = state.copyWith(snapMode: mode);

  void setBpm(double bpm) => state = state.copyWith(bpm: bpm);

  void setZoom(double zoom) => state = state.copyWith(zoom: zoom);

  void setScroll(double scroll) => state = state.copyWith(scroll: scroll);

  void setVolume(double volume) =>
      state = state.copyWith(volume: volume.clamp(0.0, 1.0));

  void setPlaying({required int interval, required int frame}) => state =
      state.copyWith(playingInterval: interval, playheadFrame: frame);

  void updatePlayhead(int frame) =>
      state = state.copyWith(playheadFrame: frame);

  void stopPlaying() => state = state.copyWith(
    clearPlayingInterval: true,
    clearPlayheadFrame: true,
  );

  void setLoading(bool value) => state = state.copyWith(isLoading: value);
}
