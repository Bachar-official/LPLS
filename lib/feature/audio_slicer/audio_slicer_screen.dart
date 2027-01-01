import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:lpls/domain/di/di.dart';
import 'package:lpls/feature/audio_slicer/audio_slicer_holder.dart';
import 'package:lpls/feature/audio_slicer/audio_slicer_state.dart';
import 'package:lpls/feature/audio_slicer/components/waveform_view.dart';
import 'package:lpls/feature/audio_slicer/enum/snap_mode.dart';
import 'package:lpls/feature/audio_slicer/enum/slicer_tool.dart';
import 'package:lpls/l10n/app_localizations.dart';
import 'package:lpls/utils/file_utils.dart';

final audioSlicerProvider =
    StateNotifierProvider<AudioSlicerHolder, AudioSlicerState>(
      (ref) => di.audioSlicerHolder,
    );

class AudioSlicerScreen extends ConsumerWidget {
  const AudioSlicerScreen({super.key});

  String _snapLabel(AppLocalizations locale, SnapMode mode) => switch (mode) {
    SnapMode.bar => locale.slicer_snap_bar,
    SnapMode.half => locale.slicer_snap_half,
    SnapMode.quarter => locale.slicer_snap_quarter,
    SnapMode.eighth => locale.slicer_snap_eighth,
    SnapMode.none => locale.slicer_snap_none,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(audioSlicerProvider);
    final manager = di.audioSlicerManager;
    final locale = AppLocalizations.of(context);
    final file = state.filePath;

    return ScaffoldPage(
      header: PageHeader(title: Text(locale.audio_slicer)),
      content: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Button(
                  child: Text(locale.open),
                  onPressed: () => manager.openFile(),
                ),
                ToggleButton(
                  checked: state.tool == SlicerTool.razor,
                  onChanged: (_) => manager.setTool(SlicerTool.razor),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      Icon(FluentIcons.cut, size: 16),
                      Text(locale.slicer_razor),
                    ],
                  ),
                ),
                ToggleButton(
                  checked: state.tool == SlicerTool.listen,
                  onChanged: (_) => manager.setTool(SlicerTool.listen),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      Icon(FluentIcons.play, size: 16),
                      Text(locale.slicer_listen),
                    ],
                  ),
                ),
                ToggleButton(
                  checked: state.tool == SlicerTool.delete,
                  onChanged: (_) => manager.setTool(SlicerTool.delete),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      Icon(FluentIcons.delete, size: 16),
                      Text(locale.slicer_delete_tool),
                    ],
                  ),
                ),
                Text(locale.slicer_snap),
                SizedBox(
                  // Russian "Без снаппинга" is wider than the numeric labels.
                  width: 160,
                  child: ComboBox<SnapMode>(
                    value: state.snapMode,
                    onChanged: (value) {
                      if (value != null) manager.setSnapMode(value);
                    },
                    items: [
                      for (final mode in SnapMode.values)
                        ComboBoxItem<SnapMode>(
                          value: mode,
                          child: Text(_snapLabel(locale, mode)),
                        ),
                    ],
                  ),
                ),
                Text(locale.slicer_bpm),
                SizedBox(
                  width: 104,
                  child: NumberBox<double>(
                    value: state.bpm,
                    onChanged: (value) {
                      if (value != null) manager.setBpm(value);
                    },
                    min: 20,
                    max: 400,
                    clearButton: false,
                  ),
                ),
                Tooltip(
                  message: locale.slicer_tap_hint,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 4,
                    children: [
                      SizedBox(
                        width: 96,
                        child: ComboBox<bool>(
                          value: state.tapByBars,
                          onChanged: (value) {
                            if (value != null) manager.setTapByBars(value);
                          },
                          items: [
                            ComboBoxItem<bool>(
                              value: false,
                              child: Text(locale.slicer_tap_beats),
                            ),
                            ComboBoxItem<bool>(
                              value: true,
                              child: Text(locale.slicer_tap_bars),
                            ),
                          ],
                        ),
                      ),
                      Button(
                        onPressed: manager.tapBpm,
                        child: Text(locale.slicer_tap),
                      ),
                    ],
                  ),
                ),
                if (state.playingInterval != null)
                  Button(
                    onPressed: manager.stopPreview,
                    child: Text(locale.slicer_stop),
                  ),
                if (state.cuts.isNotEmpty)
                  Button(
                    onPressed: manager.undoLastCut,
                    child: Text(locale.slicer_undo_cut),
                  ),
                if (state.excludedSampleCount > 0)
                  Button(
                    onPressed: manager.restoreExcludedSamples,
                    child: Text(locale.slicer_restore_samples),
                  ),
                Tooltip(
                  message: locale.slicer_volume,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 4,
                    children: [
                      IconButton(
                        icon: Icon(_volumeIcon(state.volume), size: 18),
                        onPressed: manager.toggleMute,
                      ),
                      SizedBox(
                        width: 90,
                        child: Slider(
                          value: state.volume,
                          min: 0,
                          max: 1,
                          onChanged: manager.setVolume,
                        ),
                      ),
                      SizedBox(
                        width: 38,
                        child: Text('${(state.volume * 100).round()}%'),
                      ),
                    ],
                  ),
                ),
                if (file != null && state.peaks != null) ...[
                  Tooltip(
                    message: locale.slicer_zoom,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 4,
                      children: [
                        IconButton(
                          icon: Icon(FluentIcons.remove, size: 16),
                          onPressed: () => manager.setZoom(state.zoom / 1.5),
                        ),
                        SizedBox(
                          width: 110,
                          child: Slider(
                            value: state.zoom,
                            min: 1,
                            max: 64,
                            onChanged: manager.setZoom,
                          ),
                        ),
                        IconButton(
                          icon: Icon(FluentIcons.add, size: 16),
                          onPressed: () => manager.setZoom(state.zoom * 1.5),
                        ),
                      ],
                    ),
                  ),
                  if (state.zoom > 1.01)
                    Button(
                      onPressed: () {
                        manager.setZoom(1);
                        manager.setScroll(0);
                      },
                      child: Text(
                        '${state.zoom.toStringAsFixed(1)}x',
                      ),
                    ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Expanded(
              child: state.isLoading
                  ? const Center(child: ProgressRing())
                  : DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: FluentTheme.of(
                          context,
                        ).resources.cardStrokeColorDefault,
                      ),
                    ),
                    child: WaveformView(state: state, manager: manager),
                  ),
            ),
            if (file != null && state.zoom > 1.01) ...[
              const SizedBox(height: 6),
              Row(
                spacing: 8,
                children: [
                  IconButton(
                    icon: Icon(FluentIcons.chevron_left, size: 16),
                    onPressed: () => manager.setScroll(
                      state.scroll - 0.2 / (state.zoom - 1),
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      value: state.scroll,
                      min: 0,
                      max: 1,
                      onChanged: manager.setScroll,
                    ),
                  ),
                  IconButton(
                    icon: Icon(FluentIcons.chevron_right, size: 16),
                    onPressed: () => manager.setScroll(
                      state.scroll + 0.2 / (state.zoom - 1),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Row(
              spacing: 12,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        file == null
                            ? locale.slicer_no_file
                            : '${FileUtils.getBaseName(file)} · '
                                '${_formatDuration(state.durationSeconds)} · '
                                '${state.excludedSampleCount > 0 ? '${state.activeSampleCount}/${state.totalSampleCount}' : '${state.totalSampleCount}'} '
                                '${locale.slicer_samples}',
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        _toolHint(locale, state.tool),
                        style: TextStyle(
                          fontSize: 11,
                          color: FluentTheme.of(
                            context,
                          ).typography.caption?.color,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Text(
                  manager.fileManager.configuredOutputDir == null
                      ? locale.slicer_output_not_set
                      : '${locale.slicer_output_dir}: '
                          '${manager.fileManager.configuredOutputDir}',
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _toolHint(AppLocalizations locale, SlicerTool tool) =>
      switch (tool) {
        SlicerTool.razor => locale.slicer_nav_hint,
        SlicerTool.listen => locale.slicer_listen_hint,
        SlicerTool.delete => locale.slicer_delete_hint,
      };

  IconData _volumeIcon(double volume) {
    if (volume <= 0.001) return FluentIcons.volume_disabled;
    if (volume < 0.34) return FluentIcons.volume0;
    if (volume < 0.67) return FluentIcons.volume1;
    return FluentIcons.volume2;
  }

  String _formatDuration(double seconds) {
    final total = seconds.round();
    final minutes = total ~/ 60;
    final secs = total % 60;
    return '$minutes:${secs.toString().padLeft(2, '0')}';
  }
}
