import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../chart_canvas/models/chart_tool.dart';
import '../../chart_canvas/repositories/chart_canvas_repository.dart';

/// Keyboard shortcut dispatcher for the studio workspace.
abstract final class StudioShortcuts {
  static bool isTextInputFocused() {
    final FocusNode? primary = FocusManager.instance.primaryFocus;
    final BuildContext? ctx = primary?.context;
    if (ctx == null || !ctx.mounted) {
      return false;
    }
    if (ctx.widget is EditableText) {
      return true;
    }
    return ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  static KeyEventResult handleKeyEvent({
    required KeyEvent event,
    required ChartCanvasRepository chart,
    required VoidCallback onFitToViewport,
    required Offset? viewportCenter,
  }) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (isTextInputFocused()) {
      return KeyEventResult.ignored;
    }

    final Set<LogicalKeyboardKey> pressed =
        HardwareKeyboard.instance.logicalKeysPressed;
    final bool hasPrimaryModifier =
        pressed.contains(LogicalKeyboardKey.controlLeft) ||
        pressed.contains(LogicalKeyboardKey.controlRight) ||
        pressed.contains(LogicalKeyboardKey.metaLeft) ||
        pressed.contains(LogicalKeyboardKey.metaRight);
    final bool hasShift =
        pressed.contains(LogicalKeyboardKey.shiftLeft) ||
        pressed.contains(LogicalKeyboardKey.shiftRight);
    final bool hasAlt =
        pressed.contains(LogicalKeyboardKey.altLeft) ||
        pressed.contains(LogicalKeyboardKey.altRight);

    final LogicalKeyboardKey key = event.logicalKey;

    if (hasPrimaryModifier && !hasAlt && key == LogicalKeyboardKey.keyZ) {
      if (hasShift) {
        chart.redo();
      } else {
        chart.undo();
      }
      return KeyEventResult.handled;
    }
    if (hasPrimaryModifier && !hasAlt && key == LogicalKeyboardKey.keyY) {
      chart.redo();
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.equal ||
        key == LogicalKeyboardKey.add ||
        key == LogicalKeyboardKey.numpadAdd) {
      chart.zoomBy(1.25, focalPoint: viewportCenter);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.minus ||
        key == LogicalKeyboardKey.numpadSubtract) {
      chart.zoomBy(1 / 1.25, focalPoint: viewportCenter);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit0 || key == LogicalKeyboardKey.numpad0) {
      onFitToViewport();
      return KeyEventResult.handled;
    }

    if (!hasPrimaryModifier && !hasAlt && event is KeyDownEvent) {
      if (key == LogicalKeyboardKey.keyB) {
        chart.setTool(ChartTool.paint);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyE) {
        chart.setTool(ChartTool.erase);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyG) {
        chart.setTool(ChartTool.fill);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyH) {
        chart.setTool(ChartTool.pan);
        return KeyEventResult.handled;
      }
    }

    return KeyEventResult.ignored;
  }
}
