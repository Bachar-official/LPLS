import 'dart:math' as math;

import 'package:fluent_ui/fluent_ui.dart';
import 'package:lpls/feature/audio_slicer/audio_slicer_state.dart';
import 'package:lpls/feature/audio_slicer/enum/snap_mode.dart';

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
    final pxPerFrame = width / (end - start);
    final waveTop = kRulerHeight;
    final waveHeight = math.max(0.0, size.height - kRulerHeight - kFooterHeight);
    final centerY = waveTop + waveHeight / 2;

    canvas.drawRect(Offset.zero & size, Paint()..color = theme.background);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width, kRulerHeight),
      Paint()..color = theme.rulerBackground,
    );

    // Highlight the interval currently being previewed (or hovered in listen mode).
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

    // Envelope waveform. Draw vertical min/max bars with stroke style:
    // PaintingStyle.fill leaves open line segments invisible.
    if (width > 0 && waveHeight > 4) {
      final level = peaks.levelFor(width.round() * 2);
      final scale = math.max(1.0, waveHeight / 2 - 4);
      final wavePath = Path();
      final fillPath = Path();
      for (var x = 0; x < width; x++) {
        final f0 = start + (x / width) * (end - start);
        final f1 = start + ((x + 1) / width) * (end - start);
        final b0 = (f0 / level.stepFrames)
            .floor()
            .clamp(0, level.bucketCount - 1);
        final b1 = (f1 / level.stepFrames)
            .ceil()
            .clamp(b0, level.bucketCount - 1);

        var min = 0.0;
        var max = 0.0;
        for (var b = b0; b <= b1; b++) {
          if (level.mins[b] < min) min = level.mins[b];
          if (level.maxs[b] > max) max = level.maxs[b];
        }
        final yTop = centerY - (max * scale).clamp(0.0, scale);
        final yBottom = centerY - (min * scale).clamp(-scale, 0.0);
        final px = x.toDouble();
        wavePath.moveTo(px + 0.5, yTop);
        wavePath.lineTo(px + 0.5, yBottom);
        fillPath
          ..moveTo(px, yTop)
          ..lineTo(px + 1, yTop)
          ..lineTo(px + 1, yBottom)
          ..lineTo(px, yBottom)
          ..close();
      }
      canvas.drawPath(
        fillPath,
        Paint()
          ..color = theme.wave.withValues(alpha: 0.35)
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        wavePath,
        Paint()
          ..color = theme.wave
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
    canvas.drawLine(
      Offset(0, centerY),
      Offset(width, centerY),
      Paint()
        ..color = theme.waveCenter
        ..strokeWidth = 1,
    );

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
