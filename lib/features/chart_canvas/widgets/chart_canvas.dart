import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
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
  final FocusNode _canvasFocusNode = FocusNode(debugLabel: 'chart_canvas');
  final ValueNotifier<MouseCursor> _cursorNotifier = ValueNotifier<MouseCursor>(
    SystemMouseCursors.precise,
  );

  bool _hasPerformedInitialFit = false;
  bool _viewportSyncScheduled = false;
  Size? _lastReportedViewportSize;
  bool _contextMenuDisabled = false;
  bool _isPointerInside = false;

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

  @override
  void initState() {
    super.initState();
    widget.repository.addListener(_onRepositoryChanged);
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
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

  bool _isTextInputFocused() {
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

  bool get _isSpacePanActive {
    if (!HardwareKeyboard.instance.logicalKeysPressed.contains(
      LogicalKeyboardKey.space,
    )) {
      return false;
    }
    return !_isTextInputFocused();
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (event.logicalKey == LogicalKeyboardKey.space) {
      _updateCursor();
    }
    return false;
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
    final double leftWidth = ChartRulerMetrics.leftStripWidthForRows(
      widget.repository.rows,
    );

    final bool topClamped =
        panOffset.dy < ChartRulerMetrics.topRulerHeight &&
        gridBottom > ChartRulerMetrics.topRulerHeight;
    final bool leftClamped = panOffset.dx < leftWidth && gridRight > leftWidth;

    if (topClamped &&
        localPosition.dy >= 0 &&
        localPosition.dy < ChartRulerMetrics.topRulerHeight &&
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
    widget.repository.setHoveredCell(_hitTestCell(event.localPosition));
  }

  void _handlePointerHover(PointerHoverEvent event) {
    if (!_isPointerInside) {
      _isPointerInside = true;
      _disableBrowserContextMenu();
    }
    widget.repository.setHoveredCell(_hitTestCell(event.localPosition));
  }

  void _handlePointerExit(PointerExitEvent event) {
    _isPointerInside = false;
    _restoreBrowserContextMenu();
    if (_activePointer == null) {
      widget.repository.setHoveredCell(null);
    }
  }

  void _handlePointerDown(PointerDownEvent event) {
    _disableBrowserContextMenu();
    if (!_canvasFocusNode.hasFocus) {
      _canvasFocusNode.requestFocus();
    }

    if (event.kind == PointerDeviceKind.touch) {
      _touchPointers[event.pointer] = event.localPosition;
      if (_touchPointers.length >= 2) {
        _transitionTouchToPinch();
        return;
      }
      if (_pinchGestureActive) {
        return;
      }
    }

    if (_activePointer != null) {
      return;
    }

    final GridCoord? hitCell = _hitTestCell(event.localPosition);
    widget.repository.setHoveredCell(hitCell);

    final bool isMiddleButton = (event.buttons & kMiddleMouseButton) != 0;
    final bool isSecondaryButton = (event.buttons & kSecondaryButton) != 0;
    final bool isPrimaryButton =
        (event.buttons & kPrimaryButton) != 0 ||
        event.kind == PointerDeviceKind.touch ||
        event.kind == PointerDeviceKind.stylus;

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
        isTouch: event.kind == PointerDeviceKind.touch,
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
        _startStrokeDrag(
          pointer: event.pointer,
          mode: _CanvasDragMode.paint,
          localPosition: event.localPosition,
          isTouch: event.kind == PointerDeviceKind.touch,
        );
      case ChartTool.erase:
        if (_isOnClampedRuler(event.localPosition)) {
          return;
        }
        _startStrokeDrag(
          pointer: event.pointer,
          mode: _CanvasDragMode.erase,
          localPosition: event.localPosition,
          isTouch: event.kind == PointerDeviceKind.touch,
        );
      case ChartTool.fill:
        if (hitCell != null) {
          widget.repository.floodFill(hitCell.row, hitCell.col);
        }
    }
  }

  void _transitionTouchToPinch() {
    if (_dragMode == _CanvasDragMode.paint ||
        _dragMode == _CanvasDragMode.erase) {
      final bool isEarlyTap =
          _touchStrokeStartedAt != null &&
          DateTime.now().difference(_touchStrokeStartedAt!) <=
              const Duration(milliseconds: 220) &&
          (_lastRawCell == null || _lastRawCell == _touchStrokeStartCell);
      if (isEarlyTap) {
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
    } else {
      _touchStrokeStartedAt = null;
      _touchStrokeStartCell = null;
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
    if (event.kind == PointerDeviceKind.touch) {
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
    }

    if (event.pointer != _activePointer) {
      return;
    }

    final GridCoord? hitCell = _hitTestCell(event.localPosition);
    widget.repository.setHoveredCell(hitCell);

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
    if (event.kind == PointerDeviceKind.touch) {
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
    }
    if (event.pointer != _activePointer) {
      return;
    }
    _finishActivePointer(
      clearHoverIfOutside:
          !_isPointerInside || event.kind == PointerDeviceKind.touch,
    );
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (event.kind == PointerDeviceKind.touch) {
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
        } else {
          widget.repository.panBy(-scrollEvent.scrollDelta);
        }
        widget.repository.setHoveredCell(
          _hitTestCell(scrollEvent.localPosition),
        );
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
        widget.repository.setHoveredCell(
          _hitTestCell(scaleEvent.localPosition),
        );
      });
    }
  }

  void _handlePanZoomStart(PointerPanZoomStartEvent event) {
    _lastTrackpadScale = 1.0;
  }

  void _handlePanZoomUpdate(PointerPanZoomUpdateEvent event) {
    if (event.scale.isFinite &&
        event.scale > 0 &&
        _lastTrackpadScale > 0 &&
        (event.scale - _lastTrackpadScale).abs() > 1e-4) {
      final double factor = (event.scale / _lastTrackpadScale).clamp(0.5, 2.0);
      widget.repository.zoomBy(factor, focalPoint: event.localPosition);
      _lastTrackpadScale = event.scale;
    } else if (event.panDelta != Offset.zero) {
      widget.repository.panBy(event.panDelta);
    }
    widget.repository.setHoveredCell(_hitTestCell(event.localPosition));
  }

  void _handlePanZoomEnd(PointerPanZoomEndEvent event) {
    _lastTrackpadScale = 1.0;
  }

  void _scheduleViewportLayoutSync(Size viewportSize) {
    if (viewportSize.width <= 0 || viewportSize.height <= 0) {
      return;
    }
    final bool sizeChanged = _lastReportedViewportSize != viewportSize;
    if (!sizeChanged && _hasPerformedInitialFit) {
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
      widget.repository.setViewportSize(latestSize);
      if (!_hasPerformedInitialFit) {
        _hasPerformedInitialFit = true;
        if (widget.repository.zoom == 1.0 &&
            widget.repository.panOffset == Offset.zero) {
          widget.repository.applyPhysicalLayoutSize(latestSize);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Interactive cross-stitch and weaving chart grid canvas',
      container: true,
      child: Focus(
        focusNode: _canvasFocusNode,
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
            _scheduleViewportLayoutSync(viewportSize);

            return Stack(
              children: <Widget>[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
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
                                  colorScheme: Theme.of(context).colorScheme,
                                ),
                                size: Size.infinite,
                              ),
                            ),
                            IgnorePointer(
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  painter: HoverOverlayPainter(
                                    repository: widget.repository,
                                    colorScheme: Theme.of(context).colorScheme,
                                  ),
                                  size: Size.infinite,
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
