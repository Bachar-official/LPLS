import 'package:lpls/feature/audio_slicer/enum/snap_mode.dart';
import 'package:lpls/feature/audio_slicer/enum/slicer_tool.dart';
import 'package:lpls/feature/audio_slicer/native/audio_core_ffi.dart';

typedef SampleRange = ({int start, int end});

class AudioSlicerState {
  final String? filePath;
  final PeakPyramid? peaks;

  /// Sorted cut positions in frames, strictly inside (0, totalFrames).
  final List<int> cuts;
  final SlicerTool tool;
  final SnapMode snapMode;
  final double bpm;

  /// Whether Tap measures one tap per bar (multiplies detected tempo by 4)
  /// instead of one tap per beat.
  final bool tapByBars;

  /// 1.0 fits the entire file; higher values zoom in.
  final double zoom;

  /// Normalized horizontal scroll in [0, 1].
  final double scroll;

  /// Preview volume in [0, 1].
  final double volume;

  /// Start frames of intervals marked as deleted (skipped on export).
  final Set<int> excludedStarts;

  /// Index into [intervals] currently being previewed.
  final int? playingInterval;

  /// Absolute playhead position in frames while previewing.
  final int? playheadFrame;
  final bool isLoading;

  const AudioSlicerState({
    this.filePath,
    this.peaks,
    this.cuts = const [],
    this.tool = SlicerTool.razor,
    this.snapMode = SnapMode.quarter,
    this.bpm = 120,
    this.tapByBars = true,
    this.zoom = 1,
    this.scroll = 0,
    this.volume = 1,
    this.excludedStarts = const {},
    this.playingInterval,
    this.playheadFrame,
    this.isLoading = false,
  });

  AudioSlicerState.initial() : this();

  int? get totalFrames => peaks?.totalFrames;
  int? get sampleRate => peaks?.sampleRate;
  double get durationSeconds => peaks?.totalFrames == null || sampleRate == 0
      ? 0
      : peaks!.totalFrames / sampleRate!;

  /// Frame boundaries of all sample intervals: [0, cut1, ..., totalFrames].
  List<int> get intervals {
    final total = totalFrames;
    if (total == null) return const [];
    return [0, ...cuts, total];
  }

  int get totalSampleCount {
    final total = totalFrames;
    if (total == null) return 0;
    return cuts.length + 1;
  }

  int get excludedSampleCount {
    final total = totalFrames;
    if (total == null) return 0;
    final list = intervals;
    var count = 0;
    for (var i = 0; i < list.length - 1; i++) {
      if (excludedStarts.contains(list[i])) count++;
    }
    return count;
  }

  int get activeSampleCount => totalSampleCount - excludedSampleCount;

  /// Intervals that will actually be exported (deleted ones omitted).
  List<SampleRange> get exportRanges {
    if (totalFrames == null) return const [];
    final list = intervals;
    return [
      for (var i = 0; i < list.length - 1; i++)
        if (!excludedStarts.contains(list[i]))
          (start: list[i], end: list[i + 1]),
    ];
  }

  bool isIntervalExcluded(int index) {
    final list = intervals;
    if (index < 0 || index >= list.length - 1) return false;
    return excludedStarts.contains(list[index]);
  }

  /// Index of the interval containing [frame], or null.
  int? intervalAt(int frame) {
    final list = intervals;
    for (var i = 0; i < list.length - 1; i++) {
      if (frame >= list[i] && frame < list[i + 1]) return i;
    }
    return null;
  }

  /// Visible frame range for the given zoom and scroll.
  ({int start, int end}) visibleRange() {
    final total = totalFrames ?? 1;
    final visible = (total / zoom).round().clamp(1, total);
    final maxStart = total - visible;
    final start = (scroll * maxStart).round().clamp(0, maxStart);
    return (start: start, end: start + visible);
  }

  AudioSlicerState copyWith({
    String? filePath,
    bool clearFilePath = false,
    PeakPyramid? peaks,
    bool clearPeaks = false,
    List<int>? cuts,
    SlicerTool? tool,
    SnapMode? snapMode,
    double? bpm,
    bool? tapByBars,
    double? zoom,
    double? scroll,
    double? volume,
    Set<int>? excludedStarts,
    int? playingInterval,
    bool clearPlayingInterval = false,
    int? playheadFrame,
    bool clearPlayheadFrame = false,
    bool? isLoading,
  }) =>
      AudioSlicerState(
        filePath: clearFilePath ? null : filePath ?? this.filePath,
        peaks: clearPeaks ? null : peaks ?? this.peaks,
        cuts: cuts ?? this.cuts,
        tool: tool ?? this.tool,
        snapMode: snapMode ?? this.snapMode,
        bpm: bpm ?? this.bpm,
        tapByBars: tapByBars ?? this.tapByBars,
        zoom: zoom ?? this.zoom,
        scroll: scroll ?? this.scroll,
        volume: volume ?? this.volume,
        excludedStarts: excludedStarts ?? this.excludedStarts,
        playingInterval: clearPlayingInterval
            ? null
            : playingInterval ?? this.playingInterval,
        playheadFrame: clearPlayheadFrame
            ? null
            : playheadFrame ?? this.playheadFrame,
        isLoading: isLoading ?? this.isLoading,
      );
}
