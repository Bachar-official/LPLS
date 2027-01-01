/// Calculates BPM from user taps using outlier-resistant averaging of the
/// last few intervals. Taps slower than [resetAfterMs] start a new session.
class TapTempo {
  static const maxTaps = 9;
  static const maxIntervals = 6;
  static const resetAfterMs = 4000;

  /// Rejects switch bounce / accidental double clicks (< 8 ms noise floor,
  /// < 120 ms is already 500 BPM).
  static const minIntervalMs = 120;

  final List<int> _taps = [];
  double? _lastBpm;

  /// Registers a tap at [now] and returns the tempo in BPM (per registered
  /// interval), or `null` until two valid taps have been collected.
  double? tap([DateTime? now]) {
    final ms = (now ?? DateTime.now()).millisecondsSinceEpoch;
    if (_taps.isNotEmpty) {
      final delta = ms - _taps.last;
      if (delta > resetAfterMs || delta < 0) {
        _taps.clear();
        _lastBpm = null;
      } else if (delta < minIntervalMs) {
        return _lastBpm;
      }
    }
    _taps.add(ms);
    if (_taps.length > maxTaps) _taps.removeAt(0);
    if (_taps.length < 2) return _lastBpm;

    var intervals = <double>[
      for (var i = 1; i < _taps.length; i++)
        (_taps[i] - _taps[i - 1]).toDouble(),
    ];
    if (intervals.length > maxIntervals) {
      intervals = intervals.sublist(intervals.length - maxIntervals);
    }

    final median = _median(intervals);
    // Ignore isolated pauses or double hits (outside +/-20..25% of median).
    final inliers = intervals
        .where((v) => v >= median * 0.8 && v <= median * 1.25)
        .toList();
    final used = inliers.isEmpty ? <double>[median] : inliers;
    final avg = used.fold<double>(0, (a, b) => a + b) / used.length;
    if (avg <= 0) return _lastBpm;

    final bpm = 60000.0 / avg;
    if (bpm < 5 || bpm > 600) return _lastBpm;
    _lastBpm = bpm;
    return bpm;
  }

  double _median(List<double> values) {
    final sorted = [...values]..sort();
    final mid = sorted.length ~/ 2;
    if (sorted.length.isOdd) return sorted[mid];
    return (sorted[mid - 1] + sorted[mid]) / 2;
  }

  void reset() {
    _taps.clear();
    _lastBpm = null;
  }
}
