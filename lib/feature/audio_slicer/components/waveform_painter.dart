import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:lpls/feature/audio_slicer/audio_slicer_state.dart';
import 'package:lpls/feature/audio_slicer/enum/slicer_tool.dart';
import 'package:lpls/feature/audio_slicer/enum/snap_mode.dart';
import 'package:lpls/feature/audio_slicer/native/audio_core_ffi.dart';

const double kRulerHeight = 26;
const double kFooterHeight = 18;

class WaveformTheme {
  final Color background;
  final Color rulerBackground;
  final Color wave;
  final Color waveCenter;
  final Color grid;
  final Color bar;
  final Color cut;
  final Color cutHover;
  final Color playhead;
  final Color playingHighlight;
  final Color text;
  final Color excludedStripe;

  const WaveformTheme({
    required this.background,
    required this.rulerBackground,
    required this.wave,
    required this.waveCenter,
    required this.grid,
    required this.bar,
    required this.cut,
    required this.cutHover,
    required this.playhead,
    required this.playingHighlight,
    required this.text,
    this.excludedStripe = const Color(0x99E81123),
  });
}

class WaveformPainter extends CustomPainter {
  final AudioSlicerState state;
  final WaveformTheme theme;
  final int hoveredCutIndex;
  final int? hoveredInterval;

  const WaveformPainter({
    required this.state,
    required this.theme,
    required this.hoveredCutIndex,
    required this.hoveredInterval,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final peaks = state.peaks;
    final sampleRate = state.sampleRate;
    if (peaks == null || sampleRate == null || sampleRate == 0) {
      canvas.drawRect(Offset.zero & size, Paint()..color = theme.background);
      return;
    }

    final range = state.visibleRange();
    final start = range.start;
    final end = range.end;
    final width = size.width;
    final pxPerFrame = width / math.max(1, end - start);
    final waveTop = kRulerHeight;
    final waveHeight = math.max(0.0, size.height - kRulerHeight - kFooterHeight);
    final centerY = waveTop + waveHeight / 2;

    canvas.drawRect(Offset.zero & size, Paint()..color = theme.background);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width, kRulerHeight),
      Paint()..color = theme.rulerBackground,
    );

    // Highlight the interval currently being previewed (or hovered).
    final highlightIndex = state.playingInterval ?? hoveredInterval;
    if (highlightIndex != null) {
      final intervals = state.intervals;
      if (highlightIndex >= 0 && highlightIndex < intervals.length - 1) {
        final a = (intervals[highlightIndex] - start) * pxPerFrame;
        final b = (intervals[highlightIndex + 1] - start) * pxPerFrame;
        final rect = Rect.fromLTRB(
          a.clamp(0, width),
          waveTop,
          b.clamp(0, width),
          waveTop + waveHeight,
        );
        if (rect.width > 0) {
          canvas.drawRect(rect, Paint()..color = theme.playingHighlight);
        }
      }
    }

    _drawGrid(canvas, size, start, end, pxPerFrame, sampleRate);

    if (width > 0 && waveHeight > 4 && peaks.levels.isNotEmpty) {
      _drawEnvelope(
        canvas,
        peaks: peaks,
        start: start,
        end: end,
        width: width,
        centerY: centerY,
        scale: math.max(1.0, waveHeight / 2 - 4),
      );
    }

    // Removed samples: dim waveform and hatch the region.
    _drawExcluded(canvas, start, end, pxPerFrame, waveTop, waveHeight, width);

    // Hovered interval frame (listen / delete tools).
    if (state.tool != SlicerTool.razor && hoveredInterval != null) {
      final intervals = state.intervals;
      if (hoveredInterval! >= 0 &&
          hoveredInterval! < intervals.length - 1) {
        final a = ((intervals[hoveredInterval!] - start) * pxPerFrame)
            .clamp(0.0, width);
        final b = ((intervals[hoveredInterval! + 1] - start) * pxPerFrame)
            .clamp(0.0, width);
        if (b - a > 1) {
          canvas.drawRect(
            Rect.fromLTRB(a, waveTop + 0.5, b, waveTop + waveHeight - 0.5),
            Paint()
              ..color = theme.cut
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5,
          );
        }
      }
    }

    // Cut lines and handles.
    for (var i = 0; i < state.cuts.length; i++) {
      final x = (state.cuts[i] - start) * pxPerFrame;
      if (x < -8 || x > width + 8) continue;
      final hovered = i == hoveredCutIndex;
      final color = hovered ? theme.cutHover : theme.cut;
      canvas.drawLine(
        Offset(x, waveTop),
        Offset(x, waveTop + waveHeight),
        Paint()
          ..color = color
          ..strokeWidth = hovered ? 2.5 : 1.5,
      );
      _drawMarker(canvas, x, kRulerHeight, color, hovered ? 6.0 : 4.5);
    }

    // Playhead.
    final playhead = state.playheadFrame;
    if (playhead != null) {
      final x = (playhead - start) * pxPerFrame;
      if (x >= -8 && x <= width + 8) {
        canvas.drawLine(
          Offset(x, 0),
          Offset(x, size.height),
          Paint()
            ..color = theme.playhead
            ..strokeWidth = 2,
        );
        _drawMarker(canvas, x, kRulerHeight, theme.playhead, 6.0);
      }
    }

    // Bottom border.
    canvas.drawLine(
      Offset(0, size.height - 0.5),
      Offset(width, size.height - 0.5),
      Paint()
        ..color = theme.grid
        ..strokeWidth = 1,
    );
  }

  void _drawEnvelope(
    Canvas canvas, {
    required PeakPyramid peaks,
    required int start,
    required int end,
    required double width,
    required double centerY,
    required double scale,
  }) {
    // Choose the finest pyramid level giving at least ~1.5 buckets per pixel.
    final targetStep = (end - start) / math.max(1.0, width * 1.5);
    final level = peaks.levelForStep(targetStep);
    final count = width.ceil();
    final peakTops = Float64List(count);
    final peakBottoms = Float64List(count);
    final rmsTops = Float64List(count);
    final rmsBottoms = Float64List(count);
    for (var x = 0; x < count; x++) {
      final f0 = start + (x / count) * (end - start);
      final f1 = start + ((x + 1) / count) * (end - start);
      final b0 = (f0 / level.stepFrames)
          .floor()
          .clamp(0, level.bucketCount - 1);
      final b1 = ((f1 - 0.0001) / level.stepFrames)
          .floor()
          .clamp(b0, level.bucketCount - 1);

      var min = 0.0;
      var max = 0.0;
      var rmsSq = 0.0;
      final rmsData = level.rms;
      for (var b = b0; b <= b1; b++) {
        if (level.mins[b] < min) min = level.mins[b];
        if (level.maxs[b] > max) max = level.maxs[b];
        if (rmsData != null) rmsSq += rmsData[b] * rmsData[b];
      }
      peakTops[x] = centerY - (max * scale).clamp(0.0, scale);
      peakBottoms[x] = centerY - (min * scale).clamp(-scale, 0.0);
      final rmsValue = rmsData != null
          ? math.sqrt(rmsSq / (b1 - b0 + 1))
          : (max - min) * 0.25;
      final r = (rmsValue * scale).clamp(0.0, scale);
      rmsTops[x] = centerY - r;
      rmsBottoms[x] = centerY + r;
    }

    final peakPath = _envelopePath(peakTops, peakBottoms, width);
    final rmsPath = _envelopePath(rmsTops, rmsBottoms, width);

    // Outer peak envelope (transients) + solid inner RMS body + sharp outline.
    canvas.drawPath(
      peakPath,
      Paint()
        ..color = theme.wave.withValues(alpha: 0.30)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      rmsPath,
      Paint()
        ..color = theme.wave
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      peakPath,
      Paint()
        ..color = theme.wave.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    canvas.drawLine(
      Offset(0, centerY),
      Offset(width, centerY),
      Paint()
        ..color = theme.waveCenter
        ..strokeWidth = 1,
    );
  }

  Path _envelopePath(Float64List tops, Float64List bottoms, double width) {
    final path = Path();
    final count = tops.length;
    path.moveTo(0, tops[0]);
    for (var x = 0; x < count; x++) {
      path.lineTo(x + 0.5, tops[x]);
    }
    path.lineTo(width, tops[count - 1]);
    path.lineTo(width, bottoms[count - 1]);
    for (var x = count - 1; x >= 0; x--) {
      path.lineTo(x + 0.5, bottoms[x]);
    }
    path.lineTo(0, bottoms[0]);
    path.close();
    return path;
  }

  void _drawExcluded(
    Canvas canvas,
    int start,
    int end,
    double pxPerFrame,
    double waveTop,
    double waveHeight,
    double width,
  ) {
    if (state.excludedStarts.isEmpty || waveHeight <= 0) return;
    final intervals = state.intervals;
    final overlayPaint = Paint()
      ..color = theme.background.withValues(alpha: 0.62);
    final stripePaint = Paint()
      ..color = theme.excludedStripe
      ..strokeWidth = 1.2;

    for (var i = 0; i < intervals.length - 1; i++) {
      if (!state.isIntervalExcluded(i)) continue;
      final a = ((intervals[i] - start) * pxPerFrame).clamp(0.0, width);
      final b = ((intervals[i + 1] - start) * pxPerFrame).clamp(0.0, width);
      if (b - a <= 0) continue;
      final rect = Rect.fromLTRB(a, waveTop, b, waveTop + waveHeight);
      canvas.drawRect(rect, overlayPaint);

      canvas.save();
      canvas.clipRect(rect);
      for (var d = a - waveHeight; d < b; d += 9) {
        canvas.drawLine(
          Offset(d, waveTop + waveHeight),
          Offset(d + waveHeight, waveTop),
          stripePaint,
        );
      }
      canvas.restore();

      // Ruler marker cross so removed samples stay visible when zoomed out.
      final cx = (a + b) / 2;
      if (b - a >= 14 && cx > 6 && cx < width - 6) {
        const r = 4.0;
        final cy = kRulerHeight / 2;
        canvas.drawLine(
          Offset(cx - r, cy - r),
          Offset(cx + r, cy + r),
          stripePaint,
        );
        canvas.drawLine(
          Offset(cx - r, cy + r),
          Offset(cx + r, cy - r),
          stripePaint,
        );
      }
    }
  }

  void _drawGrid(
    Canvas canvas,
    Size size,
    int start,
    int end,
    double pxPerFrame,
    int sampleRate,
  ) {
    final barFrames = SnapMode.barSeconds(state.bpm) * sampleRate;
    var step = state.snapMode == SnapMode.none
        ? barFrames
        : state.snapMode.stepSeconds(state.bpm) * sampleRate;
    if (step <= 0) step = barFrames;
    if (step <= 0) return;

    // Keep at least 6 px between grid lines when zoomed out.
    var guard = 0;
    while (step * pxPerFrame < 6 && guard++ < 64) {
      step *= 2;
    }
    final stepFrames = step.round().clamp(1, 1 << 30);

    final first = (start / stepFrames).ceil() * stepFrames;
    for (var frame = first; frame <= end; frame += stepFrames) {
      final x = (frame - start) * pxPerFrame;
      final barPos = frame / barFrames;
      final isBar = (barPos - barPos.round()).abs() < 0.001;

      canvas.drawLine(
        Offset(x, kRulerHeight),
        Offset(x, size.height - kFooterHeight),
        Paint()
          ..color = isBar ? theme.bar : theme.grid
          ..strokeWidth = isBar ? 1.5 : 1,
      );
      canvas.drawLine(
        Offset(x, kRulerHeight - (isBar ? 8 : 4)),
        Offset(x, kRulerHeight),
        Paint()
          ..color = isBar ? theme.bar : theme.grid
          ..strokeWidth = 1,
      );
    }

    // Ruler labels on their own spacing so they never overlap or disappear.
    final textPainter = TextPainter(textDirection: TextDirection.ltr);
    var labelStep = barFrames;
    if (labelStep * pxPerFrame > 90) {
      labelStep = stepFrames.toDouble();
    }
    guard = 0;
    while (labelStep * pxPerFrame < 90 && guard++ < 64) {
      labelStep *= 2;
    }
    final labelStepFrames = labelStep.round().clamp(1, 1 << 30);
    final labelFirst = (start / labelStepFrames).ceil() * labelStepFrames;
    for (var frame = labelFirst; frame <= end; frame += labelStepFrames) {
      final x = (frame - start) * pxPerFrame;
      if (x < 0 || x > size.width - 76) continue;
      final seconds = frame / sampleRate;
      final minutes = seconds ~/ 60;
      final secs = (seconds % 60).toInt();
      final isBar =
          (frame / barFrames - (frame / barFrames).round()).abs() < 0.001;
      final barNumber = (frame / barFrames).round() + 1;
      final label = isBar
          ? '$minutes:${secs.toString().padLeft(2, '0')} · $barNumber'
          : '$minutes:${secs.toString().padLeft(2, '0')}';
      textPainter.text = TextSpan(
        text: label,
        style: TextStyle(color: theme.text, fontSize: 10),
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(x + 3, (kRulerHeight - textPainter.height) / 2),
      );
    }
  }

  void _drawMarker(
    Canvas canvas,
    double x,
    double y,
    Color color,
    double radius,
  ) {
    final path = Path()
      ..moveTo(x - radius, y - radius)
      ..lineTo(x + radius, y - radius)
      ..lineTo(x, y)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant WaveformPainter oldDelegate) =>
      oldDelegate.state != state ||
      oldDelegate.theme != theme ||
      oldDelegate.hoveredCutIndex != hoveredCutIndex ||
      oldDelegate.hoveredInterval != hoveredInterval;
}
