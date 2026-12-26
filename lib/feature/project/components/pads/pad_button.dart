import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:lpls/domain/di/di.dart';
import 'package:lpls/domain/entiy/pad_bank.dart';
import 'package:lpls/domain/enum/mode.dart';
import 'package:lpls/domain/enum/pad.dart';
import 'package:lpls/feature/project/project_holder.dart';
import 'package:lpls/feature/project/project_state.dart';

final provider = StateNotifierProvider<ProjectHolder, ProjectState>(
  (ref) => di.projectHolder,
);

class PadButton extends ConsumerStatefulWidget {
  final int page;
  final Pad pad;
  final Mode mode;

  const PadButton({
    super.key,
    required this.mode,
    required this.pad,
    required this.page,
  });

  @override
  ConsumerState<PadButton> createState() => _PadButtonState();
}

class _PadButtonState extends ConsumerState<PadButton> {
  bool _isDragOver = false;

  Color _getPadColor(PadBank? bank) {
    if (bank == null) return Colors.black;
    if (widget.mode == Mode.audio && bank.audioFiles.isNotEmpty) {
      return Colors.black12;
    } else if (widget.mode == Mode.midi && bank.midiFiles.isNotEmpty) {
      return Colors.black12;
    }
    return Colors.grey.shade400;
  }

  void _setDragOver(bool value) => setState(() => _isDragOver = value);

  @override
  Widget build(BuildContext context) {
    // Rebuild only when this pad's bank changes.
    final bank = ref.watch(
      provider.select((state) => state.banks[widget.page]?[widget.pad]),
    );
    final manager = di.projectManager;
    final theme = Theme.of(context);
    final borderColor =
        _isDragOver
            ? theme.colorScheme.primary
            : theme.brightness == Brightness.dark
            ? Colors.white
            : Colors.black;

    return MouseRegion(
      onEnter: (_) => manager.hoverPad(widget.pad),
      onExit: (_) => manager.leavePad(),
      child: DropTarget(
        onDragEntered: (_) => _setDragOver(true),
        onDragExited: (_) => _setDragOver(false),
        onDragDone: (details) {
          _setDragOver(false);
          manager.addFilesToPad(
            widget.page,
            widget.pad,
            details.files.map((file) => File(file.path)).toList(),
          );
        },
        child: Listener(
          onPointerDown: (event) {
            if (event.buttons == kSecondaryMouseButton) {
              manager.sendCheckSignal(widget.pad);
            }
            if (event.buttons == kPrimaryMouseButton) {
              manager.selectPad(widget.pad);
            }
          },
          onPointerUp: (_) => manager.sendCheckSignal(widget.pad, stop: true),
          child: Padding(
            padding: const EdgeInsets.all(2.0),
            child: Container(
              decoration: BoxDecoration(
                color:
                    _isDragOver
                        ? theme.colorScheme.primary.withValues(alpha: 0.3)
                        : _getPadColor(bank),
                border: Border.all(
                  color: borderColor,
                  width: _isDragOver ? 3 : 1,
                ),
              ),
              child: Text(
                widget.mode == Mode.audio
                    ? (bank?.audioFiles.length ?? 0).toString()
                    : (bank?.midiFiles.length ?? 0).toString(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

