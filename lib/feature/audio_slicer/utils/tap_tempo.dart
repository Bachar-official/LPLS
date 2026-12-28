/// Calculates BPM from user taps using the average of the last few intervals.
class TapTempo {
  static const maxTaps = 8;
  static const maxIntervals = 4;
  static const resetAfterMs = 2000;

  final List<int> _taps = [];

  /// Registers a tap at [now] and returns the new BPM once at least two taps
  /// are within the reset window, or `null` otherwise.
  double? tap([DateTime? now]) {
    final ms = (now ?? DateTime.now()).millisecondsSinceEpoch;
    if (_taps.isNotEmpty && ms - _taps.last > resetAfterMs) {
      _taps.clear();
    }
    _taps.add(ms);
    if (_taps.length > maxTaps) _taps.removeAt(0);
    if (_taps.length < 2) return null;

    final intervals = <int>[];
    for (var i = 1; i < _taps.length; i++) {
      intervals.add(_taps[i] - _taps[i - 1]);
    }
    final recent = intervals.length > maxIntervals
        ? intervals.sublist(intervals.length - maxIntervals)
        : intervals;
    final avg = recent.fold<int>(0, (a, b) => a + b) / recent.length;
    if (avg <= 0) return null;
    return 60000.0 / avg;
  }

  void reset() => _taps.clear();
}
