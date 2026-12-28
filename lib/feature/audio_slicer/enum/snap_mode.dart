/// Snap grid as fractions of a 4/4 bar, matching FL Studio's bar subdivisions.
enum SnapMode {
  bar(1.0),
  half(0.5),
  quarter(0.25),
  eighth(0.125),
  none(0.0);

  const SnapMode(this.barFraction);

  /// Multiplier of one bar duration. Zero means no snapping.
  final double barFraction;

  /// Bar duration in seconds for [bpm] in 4/4.
  static double barSeconds(double bpm) => 4.0 * 60.0 / bpm;

  /// Grid step in seconds for [bpm]. Returns 0 for [SnapMode.none].
  double stepSeconds(double bpm) => barSeconds(bpm) * barFraction;

  /// Snaps [seconds] to the nearest grid line anchored at t = 0.
  double snapSeconds(double seconds, double bpm) {
    final step = stepSeconds(bpm);
    if (step <= 0) return seconds;
    return (seconds / step).round() * step;
  }
}
