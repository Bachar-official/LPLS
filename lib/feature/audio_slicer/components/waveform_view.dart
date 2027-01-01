import 'dart:io';
import 'dart:math' as math;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:lpls/feature/audio_slicer/audio_slicer_manager.dart';
import 'package:lpls/feature/audio_slicer/audio_slicer_state.dart';
import 'package:lpls/feature/audio_slicer/components/waveform_painter.dart';
import 'package:lpls/feature/audio_slicer/enum/slicer_tool.dart';
import 'package:lpls/l10n/app_localizations.dart';

class WaveformView extends StatefulWidget {
  final AudioSlicerState state;
  final AudioSlicerManager manager;

  const WaveformView({
    super.key,
    required this.state,
    required this.manager,
  });

  @override
  State<WaveformView> createState() => _WaveformViewState();
}

class _WaveformViewState extends State<WaveformView> {
  final FocusNode _focusNode = FocusNode(debugLabel: 'WaveformView');
  int _hoveredCut = -1;
  int? _hoveredInterval;
  int? _hoverFrame;
  Offset? _panStart;
  bool _isDragOver = false;

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  AudioSlicerState get _state => widget.state;
  AudioSlicerManager get _manager => widget.manager;

  int _frameAt(Offset local, Size size) {
    final range = _state.visibleRange();
    final x = local.dx.clamp(0.0, size.width);
    return (range.start + (x / size.width) * (range.end - range.start)).round();
  }

  int _toleranceFrames(Size size) {
    final range = _state.visibleRange();
    return math.max(
      1,
      (10 * (range.end - range.start) / size.width).round(),
    );
  }

  void _hoverAt(Offset local, Size size) {
    final frame = _frameAt(local, size);
    final tolerance = _toleranceFrames(size);
    setState(() {
      _hoverFrame = frame;
      _hoveredCut = _nearestCutIndex(frame, tolerance);
      _hoveredInterval = _state.tool == SlicerTool.razor
          ? null
          : _state.intervalAt(frame);
    });
  }

  int _nearestCutIndex(int frame, int tolerance) {
    var best = -1;
    var bestDistance = tolerance;
    for (var i = 0; i < _state.cuts.length; i++) {
      final distance = (_state.cuts[i] - frame).abs();
      if (distance <= bestDistance) {
        bestDistance = distance;
        best = i;
      }
    }
    return best;
  }

  void _onPrimary(Offset local, Size size) {
    final frame = _frameAt(local, size);
    switch (_state.tool) {
      case SlicerTool.razor:
        _manager.addCut(frame);
      case SlicerTool.listen:
        final index = _state.intervalAt(frame);
        if (index != null) _manager.previewInterval(index);
      case SlicerTool.delete:
        final index = _state.intervalAt(frame);
        if (index != null) _manager.toggleIntervalExcluded(index);
    }
  }

  void _onSecondary(Offset local, Size size) {
    switch (_state.tool) {
      case SlicerTool.razor:
        final frame = _frameAt(local, size);
        _manager.removeNearestCut(
          frame,
          toleranceFrames: _toleranceFrames(size),
        );
      case SlicerTool.listen:
        _manager.stopPreview();
      case SlicerTool.delete:
        final frame = _frameAt(local, size);
        final index = _state.intervalAt(frame);
        if (index != null) _manager.toggleIntervalExcluded(index);
    }
  }

  void _panByVisibleFraction(double fraction) {
    final total = _state.totalFrames ?? 1;
    final visible = total / _state.zoom;
    final maxStart = total - visible;
    if (maxStart <= 0) return;
    final nextStart = _state.scroll * maxStart + visible * fraction;
    _manager.setScroll(nextStart / maxStart);
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final shift = HardwareKeyboard.instance.isShiftPressed;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowLeft:
        _panByVisibleFraction(shift ? -0.05 : -0.2);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowRight:
        _panByVisibleFraction(shift ? 0.05 : 0.2);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowUp:
        _manager.setZoom(_state.zoom * 1.25);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowDown:
        _manager.setZoom(_state.zoom / 1.25);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.delete:
        final frame = _hoverFrame;
        if (frame != null) {
          final index = _state.intervalAt(frame);
          if (index != null) {
            _manager.toggleIntervalExcluded(index);
            return KeyEventResult.handled;
          }
        }
    }
    return KeyEventResult.ignored;
  }

  void _setScrollForAnchor(int anchorFrame, double xFraction, double zoom) {
    final total = _state.totalFrames ?? 1;
    final visible = total / zoom;
    final maxStart = total - visible;
    if (maxStart <= 0) {
      _manager.setScroll(0);
      return;
    }
    final desiredStart = anchorFrame - xFraction * visible;
    _manager.setScroll(desiredStart / maxStart);
  }

  WaveformTheme _themeOf(BuildContext context) {
    final theme = FluentTheme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return WaveformTheme(
      background: dark ? const Color(0xFF1F1F1F) : const Color(0xFFF5F5F5),
      rulerBackground: dark ? const Color(0xFF2C2C2C) : const Color(0xFFE8E8E8),
      wave: theme.accentColor,
      waveCenter: dark ? const Color(0x33FFFFFF) : const Color(0x33000000),
      grid: dark ? const Color(0x22FFFFFF) : const Color(0x22000000),
      bar: dark ? const Color(0x55FFFFFF) : const Color(0x55000000),
      cut: const Color(0xFFFFC83D),
      cutHover: const Color(0xFFFFE28A),
      playhead: const Color(0xFFE81123),
      playingHighlight: const Color(0x26E81123),
      text: dark ? const Color(0xFFCCCCCC) : const Color(0xFF555555),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locale = AppLocalizations.of(context);
    final painterTheme = _themeOf(context);
    final hasFile = _state.peaks != null;

    return DropTarget(
      onDragEntered: (_) => setState(() => _isDragOver = true),
      onDragExited: (_) => setState(() => _isDragOver = false),
      onDragDone: (details) {
        setState(() => _isDragOver = false);
        _manager.onFilesDropped(
          details.files.map((f) => File(f.path)).toList(),
        );
      },
      child: MouseRegion(
        cursor:
            _state.tool == SlicerTool.razor
                ? SystemMouseCursors.precise
                : SystemMouseCursors.click,
        onHover: (event) {
          if (hasFile) _hoverAt(event.localPosition, context.size ?? Size.zero);
        },
        onExit: (_) => setState(() {
          _hoveredCut = -1;
          _hoveredInterval = null;
          _hoverFrame = null;
        }),
        child: Focus(
          focusNode: _focusNode,
          onKeyEvent: _onKeyEvent,
          child: Listener(
            onPointerDown: (event) {
              if (!hasFile) return;
              _focusNode.requestFocus();
              final size = context.size ?? Size.zero;
              if (event.buttons == kPrimaryMouseButton) {
                _onPrimary(event.localPosition, size);
                _hoverAt(event.localPosition, size);
              } else if (event.buttons == kSecondaryMouseButton) {
                _onSecondary(event.localPosition, size);
                _hoverAt(event.localPosition, size);
              } else if (event.buttons == kMiddleMouseButton) {
                _panStart = event.localPosition;
              }
            },
            onPointerMove: (event) {
              if (!hasFile) return;
              final size = context.size ?? Size.zero;
              if (event.buttons == kMiddleMouseButton && _panStart != null) {
                final dx = event.localPosition.dx - _panStart!.dx;
                _panStart = event.localPosition;
                final zoom = _state.zoom;
                if (zoom > 1) {
                  _manager.setScroll(
                    _state.scroll - dx / (size.width * (zoom - 1)),
                  );
                }
                return;
              }
              _hoverAt(event.localPosition, size);
            },
            onPointerUp: (_) => _panStart = null,
            onPointerSignal: (event) {
              if (!hasFile || event is! PointerScrollEvent) return;
              _focusNode.requestFocus();
              final size = context.size ?? Size.zero;
              if (size.width <= 0) return;
              final xFraction =
                  (event.localPosition.dx / size.width).clamp(0.0, 1.0);
              final range = _state.visibleRange();
              final anchor =
                  range.start + xFraction * (range.end - range.start);

              if (event.scrollDelta.dx.abs() > event.scrollDelta.dy.abs() ||
                  HardwareKeyboard.instance.isShiftPressed) {
                final delta = event.scrollDelta.dx != 0
                    ? event.scrollDelta.dx
                    : event.scrollDelta.dy;
                final zoom = _state.zoom;
                if (zoom > 1) {
                  _manager.setScroll(
                    _state.scroll + delta / (size.width * (zoom - 1)),
                  );
                }
                return;
              }

              final factor = event.scrollDelta.dy > 0 ? 1 / 1.15 : 1.15;
              final zoom = (_state.zoom * factor).clamp(1.0, 64.0);
              _setScrollForAnchor(anchor.round(), xFraction, zoom);
              _manager.setZoom(zoom);
            },
            child: Container(
              decoration: BoxDecoration(
                border: _isDragOver
                    ? Border.all(color: painterTheme.wave, width: 3)
                    : null,
              ),
              child: hasFile
                  ? CustomPaint(
                    painter: WaveformPainter(
                      state: _state,
                      theme: painterTheme,
                      hoveredCutIndex: _hoveredCut,
                      hoveredInterval: _hoveredInterval,
                    ),
                    size: Size.infinite,
                  )
                  : Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 12,
                      children: [
                        Icon(FluentIcons.music_note, size: 48),
                        Text(locale.slicer_drop_hint),
                      ],
                    ),
                  ),
            ),
          ),
        ),
      ),
    );
  }
}
