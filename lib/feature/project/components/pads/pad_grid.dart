import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lpls/constants/pad_structure.dart';
import 'package:lpls/domain/di/di.dart';
import 'package:lpls/domain/enum/mode.dart';
import 'package:lpls/feature/project/components/pads/pad_button.dart';
import 'package:lpls/utils/build_grid_pads.dart';

class PadGrid extends StatefulWidget {
  final PadStructure banks;
  final int page;
  final Mode mode;

  const PadGrid({
    super.key,
    required this.banks,
    required this.page,
    required this.mode,
  });

  @override
  State<PadGrid> createState() => _PadGridState();
}

class _PadGridState extends State<PadGrid> {
  final _focusNode = FocusNode(debugLabel: 'PadGrid');
  final _pads = buildGridPads();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.delete) {
      di.projectManager.clearBank();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    // Delete clears the hovered pad, so keyboard focus follows the mouse.
    return MouseRegion(
      onEnter: (_) => _focusNode.requestFocus(),
      child: Focus(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: _onKeyEvent,
        child: GridView.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 8,
            childAspectRatio: 1.0,
          ),
          itemCount: _pads.length,
          itemBuilder:
              (context, index) => PadButton(
                mode: widget.mode,
                pad: _pads[index],
                page: widget.page,
              ),
        ),
      ),
    );
  }
}

