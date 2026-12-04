import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart' show SemanticsProperties;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/chart_tool.dart';
import '../models/grid_coord.dart';
import '../repositories/chart_canvas_repository.dart';
import 'canvas_scrollbars.dart';
import 'chart_grid_painter.dart';
import 'hover_overlay_painter.dart';

enum _CanvasDragMode { none, paint, erase, pan, pinchZoom }

/// High-performance interactive chart canvas with dynamic border-adjacent
/// coordinate numbers, zoom, pan, hover highlighting, and click/drag painting.
class ChartCanvas extends StatefulWidget {
  const ChartCanvas({
    super.key,
    required this.repository,
    this.onViewportSizeChanged,
  });

  /// Central chart canvas state repository.
  final ChartCanvasRepository repository;

  /// Notifies parent widgets whenever the inner grid viewport size changes.
  final ValueChanged<Size>? onViewportSizeChanged;

  static const Key viewportKey = Key('chart_canvas_viewport');
  static const Key gridPaintKey = Key('chart_canvas_paint');

  @override
  State<ChartCanvas> createState() => _ChartCanvasState();
}

class _ChartCanvasState extends State<ChartCanvas> {
  static const double _touchSlopPx = 12.0;
  static const Duration _touchDisambiguationDelay = Duration(milliseconds: 85);
  static const Duration _touchPinchCancelWindow = Duration(milliseconds: 220);
  static const Duration _resizeSettleDelay = Duration(milliseconds: 90);

  final FocusNode _canvasFocusNode = FocusNode(debugLabel: 'chart_canvas');
  final ValueNotifier<MouseCursor> _cursorNotifier = ValueNotifier<MouseCursor>(
    SystemMouseCursors.precise,
  );

  bool _hasPerformedInitialFit = false;
  bool _viewportSyncScheduled = false;
  Size? _lastReportedViewportSize;
  double _latestRulerTextScale = 1.0;
  Timer? _resizeSettleTimer;
  bool _contextMenuDisabled = false;
  bool _isPointerInside = false;
  bool _showKeyboardFocusRing = false;

  int? _activePointer;
  _CanvasDragMode _dragMode = _CanvasDragMode.none;
  GridCoord? _lastRawCell;
  Offset? _lastPanPosition;
  double _lastTrackpadScale = 1.0;

  final Map<int, Offset> _touchPointers = <int, Offset>{};
  bool _pinchGestureActive = false;
  Offset? _lastPinchMidpoint;
  double? _lastPinchDistance;
  DateTime? _touchStrokeStartedAt;
  GridCoord? _touchStrokeStartCell;
  Offset? _touchStrokeDownPos;

  int? _pendingTouchPointer;
  _CanvasDragMode _pendingTouchMode = _CanvasDragMode.none;
  Offset? _pendingTouchDownPos;
  DateTime? _pendingTouchDownTime;
  final List<Offset> _pendingTouchPoints = <Offset>[];
  Timer? _pendingTouchTimer;

  int? _pendingTouchFillPointer;
  Offset? _pendingTouchFillDownPos;
  GridCoord? _pendingTouchFillCell;

  @override
  void initState() {
    super.initState();
    widget.repository.addListener(_onRepositoryChanged);
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
    FocusManager.instance.addListener(_handleFocusChange);
    FocusManager.instance.addHighlightModeListener(_handleHighlightModeChange);
    _updateCursor();
  }

  @override
  void didUpdateWidget(covariant ChartCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository) {
      oldWidget.repository.removeListener(_onRepositoryChanged);
      widget.repository.addListener(_onRepositoryChanged);
      _updateCursor();
    }
  }

  @override
  void dispose() {
    _pendingTouchTimer?.cancel();
    _resizeSettleTimer?.cancel();
    FocusManager.instance.removeHighlightModeListener(
      _handleHighlightModeChange,
    );
    FocusManager.instance.removeListener(_handleFocusChange);
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    widget.repository.removeListener(_onRepositoryChanged);
    _restoreBrowserContextMenu();
    _cursorNotifier.dispose();
    _canvasFocusNode.dispose();
    super.dispose();
  }

  void _onRepositoryChanged() {
    _updateCursor();
  }

  void _handleHighlightModeChange(FocusHighlightMode _) {
    _handleFocusChange();
  }

  void _handleFocusChange() {
    if (!mounted) {
      return;
    }
    _updateCursor();
    final bool shouldShowRing =
        _canvasFocusNode.hasPrimaryFocus &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    if (shouldShowRing != _showKeyboardFocusRing) {
      setState(() => _showKeyboardFocusRing = shouldShowRing);
    }
  }

  bool _isInteractiveControlFocused(BuildContext ctx) {
    bool isInteractiveWidget(Widget widget) {
      if (widget is EditableText ||
          widget is InkResponse ||
          widget is ButtonStyleButton ||
          widget is RawMaterialButton ||
          widget is MaterialButton ||
          widget is Switch ||
          widget is Checkbox ||
          widget is Radio<Object?> ||
          widget is Slider) {
        return true;
      }
      if (widget is Semantics) {
        final SemanticsProperties props = widget.properties;
        if (props.button == true ||
            props.textField == true ||
            props.slider == true) {
          return true;
        }
      }
      return false;
    }

    if (isInteractiveWidget(ctx.widget)) {
      return true;
    }
    bool foundInteractive = false;
    ctx.visitAncestorElements((Element ancestor) {
      if (isInteractiveWidget(ancestor.widget)) {
        foundInteractive = true;
        return false;
      }
      return true;
    });
    return foundInteractive;
  }

  bool _canUseSpacePan() {
    if (!mounted) {
      return false;
    }
    if (!HardwareKeyboard.instance.logicalKeysPressed.contains(
      LogicalKeyboardKey.space,
    )) {
      return false;
    }
    if (HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isAltPressed) {
      return false;
    }
    if (ModalRoute.of(context)?.isCurrent == false) {
      return false;
    }
    if (_canvasFocusNode.hasFocus) {
      return true;
    }
    final FocusNode? primary = FocusManager.instance.primaryFocus;
    final BuildContext? ctx = primary?.context;
    if (ctx == null || !ctx.mounted) {
      return false;
    }
    if (ModalRoute.of(ctx) != ModalRoute.of(context)) {
      return false;
    }
    return !_isInteractiveControlFocused(ctx);
  }

  bool get _isSpacePanActive => _canUseSpacePan();

  bool _handleHardwareKey(KeyEvent event) {
    if (event.logicalKey == LogicalKeyboardKey.space ||
        event.logicalKey == LogicalKeyboardKey.controlLeft ||
        event.logicalKey == LogicalKeyboardKey.controlRight ||
        event.logicalKey == LogicalKeyboardKey.metaLeft ||
        event.logicalKey == LogicalKeyboardKey.metaRight ||
        event.logicalKey == LogicalKeyboardKey.altLeft ||
        event.logicalKey == LogicalKeyboardKey.altRight) {
      _updateCursor();
    }
    return false;
  }

  KeyEventResult _handleCanvasKeyEvent(FocusNode node, KeyEvent event) {
    final bool hasModifier =
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isAltPressed;
    if (hasModifier) {
      return KeyEventResult.ignored;
    }

    final LogicalKeyboardKey key = event.logicalKey;
    if (key == LogicalKeyboardKey.space) {
      _updateCursor();
      if (_canvasFocusNode.hasFocus) {
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if ((event is KeyDownEvent || event is KeyRepeatEvent) &&
        _canvasFocusNode.hasFocus) {
      final double step = HardwareKeyboard.instance.isShiftPressed
          ? 96.0
          : 24.0;
      if (key == LogicalKeyboardKey.arrowLeft) {
        widget.repository.panBy(Offset(step, 0));
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowRight) {
        widget.repository.panBy(Offset(-step, 0));
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowUp) {
        widget.repository.panBy(Offset(0, step));
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowDown) {
        widget.repository.panBy(Offset(0, -step));
        return KeyEventResult.handled;
      }
    }

    return KeyEventResult.ignored;
  }

  void _updateCursor() {
    final MouseCursor next;
    if (_dragMode == _CanvasDragMode.pan ||
        _dragMode == _CanvasDragMode.pinchZoom) {
      next = SystemMouseCursors.grabbing;
    } else if (_isSpacePanActive ||
        widget.repository.activeTool == ChartTool.pan) {
      next = SystemMouseCursors.grab;
    } else {
      next = SystemMouseCursors.precise;
    }
    if (_cursorNotifier.value != next) {
      _cursorNotifier.value = next;
    }
  }

  void _disableBrowserContextMenu() {
    if (!mounted || ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    if (kIsWeb && !_contextMenuDisabled) {
      _contextMenuDisabled = true;
      unawaited(BrowserContextMenu.disableContextMenu());
    }
  }

  void _restoreBrowserContextMenu() {
    if (kIsWeb && _contextMenuDisabled) {
      _contextMenuDisabled = false;
      unawaited(BrowserContextMenu.enableContextMenu());
    }
  }

  bool _isOnClampedRuler(Offset localPosition) {
    if (!widget.repository.showLayoutNumbers) {
      return false;
    }
    final Offset panOffset = widget.repository.panOffset;
    final double cellSize = widget.repository.cellPixelSize;
    final double gridRight =
        panOffset.dx + widget.repository.columns * cellSize;
    final double gridBottom = panOffset.dy + widget.repository.rows * cellSize;
    final double topHeight = ChartRulerMetrics.topStripHeight(
      textScale: _latestRulerTextScale,
    );
    final double leftWidth = ChartRulerMetrics.leftStripWidthForRows(
      widget.repository.rows,
      textScale: _latestRulerTextScale,
    );

    final Size? vpSize =
        _lastReportedViewportSize ?? widget.repository.viewportSize;
    final ({
      bool showHorizontal,
      bool showVertical,
      double bottomReserve,
      double rightReserve,
    })
    sb = vpSize != null
        ? ChartCanvasRepository.scrollbarVisibility(
            repository: widget.repository,
            viewportSize: vpSize,
          )
        : (
            showHorizontal: false,
            showVertical: false,
            bottomReserve: 0.0,
            rightReserve: 0.0,
          );

    final bool topClamped = panOffset.dy < topHeight && gridBottom > topHeight;
    final bool leftClamped = panOffset.dx < leftWidth && gridRight > leftWidth;

    if (topClamped &&
        localPosition.dy >= 0 &&
        localPosition.dy < topHeight &&
        localPosition.dx >= panOffset.dx &&
        localPosition.dx <= gridRight) {
      return true;
    }
    if (leftClamped &&
        localPosition.dx >= 0 &&
        localPosition.dx < leftWidth &&
        localPosition.dy >= panOffset.dy &&
        localPosition.dy <= gridBottom) {
      return true;
    }

    if (vpSize != null) {
      final double bottomEdge = vpSize.height - sb.bottomReserve;
      final double rightEdge = vpSize.width - sb.rightReserve;
      final bool bottomClamped =
          panOffset.dy < bottomEdge - topHeight &&
          gridBottom > bottomEdge - topHeight;
      final bool rightClamped =
          panOffset.dx < rightEdge - leftWidth &&
          gridRight > rightEdge - leftWidth;

      if (bottomClamped &&
          localPosition.dy >= bottomEdge - topHeight &&
          localPosition.dy <= bottomEdge &&
          localPosition.dx >= panOffset.dx &&
          localPosition.dx <= gridRight) {
        return true;
      }
      if (rightClamped &&
          localPosition.dx >= rightEdge - leftWidth &&
          localPosition.dx <= rightEdge &&
          localPosition.dy >= panOffset.dy &&
          localPosition.dy <= gridBottom) {
        return true;
      }
    }
    return false;
  }

  GridCoord _rawCellCoord(Offset localPosition) {
    final double cellSize = widget.repository.cellPixelSize;
    if (cellSize <= 0) {
      return const GridCoord(-1, -1);
    }
    final Offset gridPos = localPosition - widget.repository.panOffset;
    return GridCoord(
      (gridPos.dy / cellSize).floor(),
      (gridPos.dx / cellSize).floor(),
    );
  }

  GridCoord? _hitTestCell(Offset localPosition) {
    if (_isOnClampedRuler(localPosition)) {
      return null;
    }
    final GridCoord raw = _rawCellCoord(localPosition);
    if (!widget.repository.isInBounds(raw.row, raw.col)) {
      return null;
    }
    return raw;
  }

  void _handlePointerEnter(PointerEnterEvent event) {
    _isPointerInside = true;
    _disableBrowserContextMenu();
    if (event.kind != PointerDeviceKind.touch) {
      widget.repository.setHoveredCell(_hitTestCell(event.localPosition));
    }
  }

  void _handlePointerHover(PointerHoverEvent event) {
    if (!_isPointerInside) {
      _isPointerInside = true;
      _disableBrowserContextMenu();
    }
    if (event.kind != PointerDeviceKind.touch) {
      widget.repository.setHoveredCell(_hitTestCell(event.localPosition));
    }
  }

  void _handlePointerExit(PointerExitEvent event) {
    _isPointerInside = false;
    _restoreBrowserContextMenu();
    if (_activePointer == null &&
        _pendingTouchPointer == null &&
        _pendingTouchFillPointer == null) {
      widget.repository.setHoveredCell(null);
    }
  }

  void _clearPendingTouchGestures() {
    _pendingTouchTimer?.cancel();
    _pendingTouchTimer = null;
    _pendingTouchPointer = null;
    _pendingTouchMode = _CanvasDragMode.none;
    _pendingTouchDownPos = null;
    _pendingTouchDownTime = null;
    _pendingTouchPoints.clear();
    _pendingTouchFillPointer = null;
    _pendingTouchFillDownPos = null;
    _pendingTouchFillCell = null;
  }

  void _handlePointerDown(PointerDownEvent event) {
    _disableBrowserContextMenu();
    if (!_canvasFocusNode.hasFocus) {
      _canvasFocusNode.requestFocus();
    }

    final bool isTouch = event.kind == PointerDeviceKind.touch;
    if (isTouch) {
      _touchPointers[event.pointer] = event.localPosition;
      widget.repository.setHoveredCell(null);
      if (_touchPointers.length >= 2) {
        _transitionTouchToPinch();
        return;
      }
      if (_pinchGestureActive) {
        return;
      }
    }

    if (_activePointer != null ||
        _pendingTouchPointer != null ||
        _pendingTouchFillPointer != null) {
      return;
    }

    final GridCoord? hitCell = _hitTestCell(event.localPosition);
    if (!isTouch) {
      widget.repository.setHoveredCell(hitCell);
    }

    final bool isMiddleButton = (event.buttons & kMiddleMouseButton) != 0;
    final bool isSecondaryButton = (event.buttons & kSecondaryButton) != 0;
    final bool isPrimaryButton =
        (event.buttons & kPrimaryButton) != 0 ||
        isTouch ||
        event.kind == PointerDeviceKind.stylus ||
        event.kind == PointerDeviceKind.invertedStylus;

    if (isMiddleButton || (isPrimaryButton && _isSpacePanActive)) {
      _startPan(event.pointer, event.localPosition);
      return;
    }

    if (isSecondaryButton &&
        (widget.repository.activeTool == ChartTool.paint ||
            widget.repository.activeTool == ChartTool.erase)) {
      if (_isOnClampedRuler(event.localPosition)) {
        return;
      }
      _startStrokeDrag(
        pointer: event.pointer,
        mode: _CanvasDragMode.erase,
        localPosition: event.localPosition,
        isTouch: false,
      );
      return;
    }

    if (!isPrimaryButton) {
      return;
    }

    switch (widget.repository.activeTool) {
      case ChartTool.pan:
        _startPan(event.pointer, event.localPosition);
      case ChartTool.paint:
        if (_isOnClampedRuler(event.localPosition)) {
          return;
        }
        if (isTouch) {
          _startPendingTouchStroke(
            pointer: event.pointer,
            mode: _CanvasDragMode.paint,
            localPosition: event.localPosition,
          );
        } else {
          _startStrokeDrag(
            pointer: event.pointer,
            mode: _CanvasDragMode.paint,
            localPosition: event.localPosition,
            isTouch: false,
          );
        }
      case ChartTool.erase:
        if (_isOnClampedRuler(event.localPosition)) {
          return;
        }
        if (isTouch) {
          _startPendingTouchStroke(
            pointer: event.pointer,
            mode: _CanvasDragMode.erase,
            localPosition: event.localPosition,
          );
        } else {
          _startStrokeDrag(
            pointer: event.pointer,
            mode: _CanvasDragMode.erase,
            localPosition: event.localPosition,
            isTouch: false,
          );
        }
      case ChartTool.fill:
        if (isTouch) {
          if (hitCell != null) {
            _pendingTouchFillPointer = event.pointer;
            _pendingTouchFillDownPos = event.localPosition;
            _pendingTouchFillCell = hitCell;
          }
        } else if (hitCell != null) {
          widget.repository.floodFill(hitCell.row, hitCell.col);
        }
    }
  }

  void _startPendingTouchStroke({
    required int pointer,
    required _CanvasDragMode mode,
    required Offset localPosition,
  }) {
    _pendingTouchTimer?.cancel();
    _pendingTouchPointer = pointer;
    _pendingTouchMode = mode;
    _pendingTouchDownPos = localPosition;
    _pendingTouchDownTime = DateTime.now();
    _pendingTouchPoints
      ..clear()
      ..add(localPosition);
    _pendingTouchTimer = Timer(
      _touchDisambiguationDelay,
      _promotePendingTouchStroke,
    );
  }

  void _promotePendingTouchStroke() {
    _pendingTouchTimer?.cancel();
    _pendingTouchTimer = null;
    if (!mounted ||
        _pendingTouchPointer == null ||
        _pinchGestureActive ||
        _touchPointers.length >= 2) {
      _clearPendingTouchGestures();
      return;
    }

    final int pointer = _pendingTouchPointer!;
    final _CanvasDragMode mode = _pendingTouchMode;
    final Offset downPos = _pendingTouchDownPos ?? Offset.zero;
    final DateTime downTime = _pendingTouchDownTime ?? DateTime.now();
    final List<Offset> points = List<Offset>.of(_pendingTouchPoints);

    _pendingTouchPointer = null;
    _pendingTouchMode = _CanvasDragMode.none;
    _pendingTouchDownPos = null;
    _pendingTouchDownTime = null;
    _pendingTouchPoints.clear();

    if (points.isEmpty) {
      return;
    }

    _activePointer = pointer;
    _dragMode = mode;
    _touchStrokeStartedAt = downTime;
    _touchStrokeDownPos = downPos;

    final GridCoord firstRaw = _rawCellCoord(points.first);
    _touchStrokeStartCell = firstRaw;
    _lastRawCell = firstRaw;

    widget.repository.beginStroke();
    if (widget.repository.isInBounds(firstRaw.row, firstRaw.col)) {
      if (mode == _CanvasDragMode.paint) {
        widget.repository.paintCell(firstRaw.row, firstRaw.col);
      } else {
        widget.repository.eraseCell(firstRaw.row, firstRaw.col);
      }
    }

    for (int i = 1; i < points.length; i++) {
      final GridCoord currentRaw = _rawCellCoord(points[i]);
      final GridCoord? prevRaw = _lastRawCell;
      if (prevRaw != null && prevRaw != currentRaw) {
        if (mode == _CanvasDragMode.paint) {
          widget.repository.paintLine(
            prevRaw.row,
            prevRaw.col,
            currentRaw.row,
            currentRaw.col,
          );
        } else {
          widget.repository.eraseLine(
            prevRaw.row,
            prevRaw.col,
            currentRaw.row,
            currentRaw.col,
          );
        }
      }
      _lastRawCell = currentRaw;
    }
    _updateCursor();
  }

  void _transitionTouchToPinch() {
    _clearPendingTouchGestures();

    if (_dragMode == _CanvasDragMode.paint ||
        _dragMode == _CanvasDragMode.erase) {
      final Offset? currentPos = _activePointer != null
          ? _touchPointers[_activePointer]
          : null;
      final double pointerTravel =
          (currentPos != null && _touchStrokeDownPos != null)
          ? (currentPos - _touchStrokeDownPos!).distance
          : 0.0;
      final bool isEarlyAccidentalTouch =
          _touchStrokeStartedAt != null &&
          DateTime.now().difference(_touchStrokeStartedAt!) <=
              _touchPinchCancelWindow &&
          (pointerTravel <= _touchSlopPx ||
              _lastRawCell == null ||
              _lastRawCell == _touchStrokeStartCell);
      if (isEarlyAccidentalTouch) {
        widget.repository.cancelStroke();
      } else {
        widget.repository.endStroke();
      }
    }

    _activePointer = null;
    _dragMode = _CanvasDragMode.pinchZoom;
    _lastRawCell = null;
    _lastPanPosition = null;
    _touchStrokeStartedAt = null;
    _touchStrokeStartCell = null;
    _touchStrokeDownPos = null;
    _pinchGestureActive = true;
    widget.repository.setHoveredCell(null);

    if (_touchPointers.length >= 2) {
      final Iterator<Offset> it = _touchPointers.values.iterator;
      it.moveNext();
      final Offset p1 = it.current;
      it.moveNext();
      final Offset p2 = it.current;
      _lastPinchMidpoint = (p1 + p2) / 2.0;
      _lastPinchDistance = (p1 - p2).distance;
    }
    _updateCursor();
  }

  void _startPan(int pointer, Offset localPosition) {
    _activePointer = pointer;
    _dragMode = _CanvasDragMode.pan;
    _lastPanPosition = localPosition;
    _updateCursor();
  }

  void _startStrokeDrag({
    required int pointer,
    required _CanvasDragMode mode,
    required Offset localPosition,
    bool isTouch = false,
  }) {
    _activePointer = pointer;
    _dragMode = mode;
    final GridCoord raw = _rawCellCoord(localPosition);
    _lastRawCell = raw;
    if (isTouch) {
      _touchStrokeStartedAt = DateTime.now();
      _touchStrokeStartCell = raw;
      _touchStrokeDownPos = localPosition;
    } else {
      _touchStrokeStartedAt = null;
      _touchStrokeStartCell = null;
      _touchStrokeDownPos = null;
    }
    widget.repository.beginStroke();
    if (widget.repository.isInBounds(raw.row, raw.col)) {
      if (mode == _CanvasDragMode.paint) {
        widget.repository.paintCell(raw.row, raw.col);
      } else {
        widget.repository.eraseCell(raw.row, raw.col);
      }
    }
    _updateCursor();
  }

  void _handlePointerMove(PointerMoveEvent event) {
    final bool isTouch = event.kind == PointerDeviceKind.touch;
    if (isTouch) {
      _touchPointers[event.pointer] = event.localPosition;
      if (_pinchGestureActive) {
        if (_touchPointers.length >= 2) {
          final Iterator<Offset> it = _touchPointers.values.iterator;
          it.moveNext();
          final Offset p1 = it.current;
          it.moveNext();
          final Offset p2 = it.current;
          final Offset mid = (p1 + p2) / 2.0;
          final double dist = (p1 - p2).distance;

          if (_lastPinchMidpoint != null) {
            widget.repository.panBy(mid - _lastPinchMidpoint!);
          }
          if (_lastPinchDistance != null &&
              _lastPinchDistance! > 8.0 &&
              dist > 8.0) {
            final double scale = (dist / _lastPinchDistance!).clamp(0.5, 2.0);
            if ((scale - 1.0).abs() > 1e-3) {
              widget.repository.zoomBy(scale, focalPoint: mid);
            }
          }
          _lastPinchMidpoint = mid;
          _lastPinchDistance = dist;
        }
        return;
      }

      if (_pendingTouchFillPointer == event.pointer) {
        if (_pendingTouchFillDownPos != null &&
            (event.localPosition - _pendingTouchFillDownPos!).distance >
                _touchSlopPx) {
          _clearPendingTouchGestures();
        }
        return;
      }

      if (_pendingTouchPointer == event.pointer) {
        _pendingTouchPoints.add(event.localPosition);
        if (_pendingTouchDownPos != null &&
            (event.localPosition - _pendingTouchDownPos!).distance >=
                _touchSlopPx) {
          _promotePendingTouchStroke();
        }
        return;
      }
    }

    if (event.pointer != _activePointer) {
      return;
    }

    final GridCoord? hitCell = _hitTestCell(event.localPosition);
    if (!isTouch) {
      widget.repository.setHoveredCell(hitCell);
    }

    switch (_dragMode) {
      case _CanvasDragMode.none:
      case _CanvasDragMode.pinchZoom:
        return;
      case _CanvasDragMode.pan:
        final Offset? previous = _lastPanPosition;
        if (previous != null) {
          widget.repository.panBy(event.localPosition - previous);
        }
        _lastPanPosition = event.localPosition;
      case _CanvasDragMode.paint:
        final GridCoord currentRaw = _rawCellCoord(event.localPosition);
        final GridCoord? prevRaw = _lastRawCell;
        if (prevRaw != null) {
          if (prevRaw != currentRaw) {
            widget.repository.paintLine(
              prevRaw.row,
              prevRaw.col,
              currentRaw.row,
              currentRaw.col,
            );
          }
        } else if (hitCell != null) {
          widget.repository.paintCell(hitCell.row, hitCell.col);
        }
        _lastRawCell = currentRaw;
      case _CanvasDragMode.erase:
        final GridCoord currentRaw = _rawCellCoord(event.localPosition);
        final GridCoord? prevRaw = _lastRawCell;
        if (prevRaw != null) {
          if (prevRaw != currentRaw) {
            widget.repository.eraseLine(
              prevRaw.row,
              prevRaw.col,
              currentRaw.row,
              currentRaw.col,
            );
          }
        } else if (hitCell != null) {
          widget.repository.eraseCell(hitCell.row, hitCell.col);
        }
        _lastRawCell = currentRaw;
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    final bool isTouch = event.kind == PointerDeviceKind.touch;
    if (isTouch) {
      _touchPointers.remove(event.pointer);
      if (_pinchGestureActive) {
        if (_touchPointers.length < 2) {
          _lastPinchMidpoint = null;
          _lastPinchDistance = null;
        }
        if (_touchPointers.isEmpty) {
          _pinchGestureActive = false;
          _dragMode = _CanvasDragMode.none;
          _updateCursor();
        }
        return;
      }

      if (_pendingTouchFillPointer == event.pointer) {
        final GridCoord? fillCell = _pendingTouchFillCell;
        _clearPendingTouchGestures();
        if (fillCell != null &&
            widget.repository.activeTool == ChartTool.fill) {
          widget.repository.floodFill(fillCell.row, fillCell.col);
        }
        widget.repository.setHoveredCell(null);
        return;
      }

      if (_pendingTouchPointer == event.pointer) {
        _promotePendingTouchStroke();
      }
    }

    if (event.pointer != _activePointer) {
      return;
    }
    final bool isStylus =
        event.kind == PointerDeviceKind.stylus ||
        event.kind == PointerDeviceKind.invertedStylus;
    _finishActivePointer(
      clearHoverIfOutside: !_isPointerInside || isTouch || isStylus,
    );
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    final bool isTouch = event.kind == PointerDeviceKind.touch;
    if (isTouch) {
      _touchPointers.remove(event.pointer);
      if (_pinchGestureActive) {
        if (_touchPointers.length < 2) {
          _lastPinchMidpoint = null;
          _lastPinchDistance = null;
        }
        if (_touchPointers.isEmpty) {
          _pinchGestureActive = false;
          _dragMode = _CanvasDragMode.none;
          _updateCursor();
        }
        return;
      }

      if (_pendingTouchFillPointer == event.pointer ||
          _pendingTouchPointer == event.pointer) {
        _clearPendingTouchGestures();
        widget.repository.setHoveredCell(null);
        return;
      }
    }
    if (event.pointer != _activePointer) {
      return;
    }
    _finishActivePointer(clearHoverIfOutside: true);
  }

  void _finishActivePointer({required bool clearHoverIfOutside}) {
    if (_dragMode == _CanvasDragMode.paint ||
        _dragMode == _CanvasDragMode.erase) {
      widget.repository.endStroke();
    }
    _activePointer = null;
    _dragMode = _CanvasDragMode.none;
    _lastRawCell = null;
    _lastPanPosition = null;
    _touchStrokeStartedAt = null;
    _touchStrokeStartCell = null;
    _touchStrokeDownPos = null;
    if (clearHoverIfOutside) {
      widget.repository.setHoveredCell(null);
    }
    _updateCursor();
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent) {
      final Offset delta = event.scrollDelta;
      if (delta == Offset.zero || !delta.dx.isFinite || !delta.dy.isFinite) {
        return;
      }
      GestureBinding.instance.pointerSignalResolver.register(event, (
        PointerSignalEvent resolved,
      ) {
        final PointerScrollEvent scrollEvent = resolved as PointerScrollEvent;
        final bool isZoomModifier =
            HardwareKeyboard.instance.isControlPressed ||
            HardwareKeyboard.instance.isMetaPressed;
        if (isZoomModifier && scrollEvent.scrollDelta.dy != 0) {
          final double factor = math
              .exp(-scrollEvent.scrollDelta.dy * 0.0025)
              .clamp(0.5, 2.0);
          widget.repository.zoomBy(
            factor,
            focalPoint: scrollEvent.localPosition,
          );
        } else if (HardwareKeyboard.instance.isShiftPressed &&
            scrollEvent.scrollDelta.dx == 0 &&
            scrollEvent.scrollDelta.dy != 0) {
          widget.repository.panBy(Offset(-scrollEvent.scrollDelta.dy, 0));
        } else {
          widget.repository.panBy(-scrollEvent.scrollDelta);
        }
        if (scrollEvent.kind != PointerDeviceKind.touch) {
          widget.repository.setHoveredCell(
            _hitTestCell(scrollEvent.localPosition),
          );
        }
      });
    } else if (event is PointerScaleEvent) {
      if (!event.scale.isFinite || event.scale <= 0) {
        return;
      }
      GestureBinding.instance.pointerSignalResolver.register(event, (
        PointerSignalEvent resolved,
      ) {
        final PointerScaleEvent scaleEvent = resolved as PointerScaleEvent;
        widget.repository.zoomBy(
          scaleEvent.scale,
          focalPoint: scaleEvent.localPosition,
        );
        if (scaleEvent.kind != PointerDeviceKind.touch) {
          widget.repository.setHoveredCell(
            _hitTestCell(scaleEvent.localPosition),
          );
        }
      });
    }
  }

  void _handlePanZoomStart(PointerPanZoomStartEvent event) {
    _lastTrackpadScale = 1.0;
  }

  void _handlePanZoomUpdate(PointerPanZoomUpdateEvent event) {
    if (event.panDelta != Offset.zero &&
        event.panDelta.dx.isFinite &&
        event.panDelta.dy.isFinite) {
      widget.repository.panBy(event.panDelta);
    }
    if (event.scale.isFinite &&
        event.scale > 0 &&
        _lastTrackpadScale > 0 &&
        (event.scale - _lastTrackpadScale).abs() > 1e-4) {
      final double factor = (event.scale / _lastTrackpadScale).clamp(0.5, 2.0);
      widget.repository.zoomBy(factor, focalPoint: event.localPosition);
      _lastTrackpadScale = event.scale;
    }
    widget.repository.setHoveredCell(_hitTestCell(event.localPosition));
  }

  void _handlePanZoomEnd(PointerPanZoomEndEvent event) {
    _lastTrackpadScale = 1.0;
  }

  void _scheduleViewportLayoutSync(Size viewportSize, double rulerTextScale) {
    if (viewportSize.width <= 0 || viewportSize.height <= 0) {
      return;
    }
    final bool sizeChanged = _lastReportedViewportSize != viewportSize;
    final bool textScaleChanged =
        (rulerTextScale - _latestRulerTextScale).abs() >= 1e-3;
    _latestRulerTextScale = rulerTextScale;

    if (!sizeChanged && !textScaleChanged && _hasPerformedInitialFit) {
      return;
    }
    _lastReportedViewportSize = viewportSize;
    if (_viewportSyncScheduled) {
      return;
    }
    _viewportSyncScheduled = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _viewportSyncScheduled = false;
      if (!mounted) {
        return;
      }
      final Size? latestSize = _lastReportedViewportSize;
      if (latestSize == null ||
          latestSize.width <= 0 ||
          latestSize.height <= 0) {
        return;
      }
      widget.onViewportSizeChanged?.call(latestSize);
      widget.repository.setRulerTextScale(_latestRulerTextScale);

      if (!_hasPerformedInitialFit) {
        _hasPerformedInitialFit = true;
        widget.repository.setViewportSize(latestSize);
        if (widget.repository.isAutoFitted ||
            (widget.repository.zoom == 1.0 &&
                widget.repository.panOffset == Offset.zero)) {
          widget.repository.applyPhysicalLayoutSize(latestSize);
        }
        return;
      }

      final Size? previousSize = widget.repository.viewportSize;
      final bool isLargeJump =
          previousSize == null ||
          (latestSize.width - previousSize.width).abs() >= 96.0 ||
          (latestSize.height - previousSize.height).abs() >= 96.0;

      widget.repository.setViewportSize(latestSize, deferAutoFit: !isLargeJump);

      if (widget.repository.isAutoFitted && !isLargeJump) {
        _resizeSettleTimer?.cancel();
        _resizeSettleTimer = Timer(_resizeSettleDelay, () {
          if (mounted && widget.repository.isAutoFitted) {
            widget.repository.reapplyAutoFit();
          }
        });
      } else {
        _resizeSettleTimer?.cancel();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final TextScaler textScaler = MediaQuery.textScalerOf(context);
    final double rulerTextScale = ChartRulerMetrics.clampTextScale(textScaler);
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    if (_contextMenuDisabled && ModalRoute.of(context)?.isCurrent == false) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ModalRoute.of(context)?.isCurrent == false) {
          _restoreBrowserContextMenu();
        }
      });
    }

    return Semantics(
      label: 'Interactive cross-stitch and weaving chart grid canvas',
      hint: 'Use arrow keys to pan, plus and minus to zoom, 0 to fit',
      container: true,
      child: Focus(
        focusNode: _canvasFocusNode,
        onKeyEvent: _handleCanvasKeyEvent,
        onFocusChange: (_) => _handleFocusChange(),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double totalWidth = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : 0.0;
            final double totalHeight = constraints.maxHeight.isFinite
                ? constraints.maxHeight
                : 0.0;

            if (totalWidth <= 0 || totalHeight <= 0) {
              return const SizedBox.shrink();
            }

            final Size viewportSize = Size(totalWidth, totalHeight);
            _scheduleViewportLayoutSync(viewportSize, rulerTextScale);

            return Stack(
              children: <Widget>[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                  ),
                  child: ValueListenableBuilder<MouseCursor>(
                    valueListenable: _cursorNotifier,
                    builder:
                        (
                          BuildContext context,
                          MouseCursor cursor,
                          Widget? child,
                        ) {
                          return MouseRegion(
                            key: ChartCanvas.viewportKey,
                            cursor: cursor,
                            opaque: true,
                            onEnter: _handlePointerEnter,
                            onHover: _handlePointerHover,
                            onExit: _handlePointerExit,
                            child: child,
                          );
                        },
                    child: Listener(
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: _handlePointerDown,
                      onPointerMove: _handlePointerMove,
                      onPointerUp: _handlePointerUp,
                      onPointerCancel: _handlePointerCancel,
                      onPointerSignal: _handlePointerSignal,
                      onPointerPanZoomStart: _handlePanZoomStart,
                      onPointerPanZoomUpdate: _handlePanZoomUpdate,
                      onPointerPanZoomEnd: _handlePanZoomEnd,
                      child: ClipRect(
                        child: Stack(
                          fit: StackFit.expand,
                          children: <Widget>[
                            RepaintBoundary(
                              child: CustomPaint(
                                key: ChartCanvas.gridPaintKey,
                                painter: ChartGridPainter(
                                  repository: widget.repository,
                                  colorScheme: colorScheme,
                                  textScaler: textScaler,
                                ),
                                size: Size.infinite,
                              ),
                            ),
                            IgnorePointer(
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  painter: HoverOverlayPainter(
                                    repository: widget.repository,
                                    colorScheme: colorScheme,
                                  ),
                                  size: Size.infinite,
                                ),
                              ),
                            ),
                            if (_showKeyboardFocusRing)
                              IgnorePointer(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: colorScheme.primary,
                                      width: 2.0,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                CanvasScrollbars(
                  repository: widget.repository,
                  viewportSize: viewportSize,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
