import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/chart_controller.dart';
import '../models/chart_models.dart';
import '../theme/app_theme.dart';

enum _CanvasDragMode { none, paint, erase, pan }

/// High-performance interactive chart canvas with dynamic border-adjacent
/// coordinate numbers, zoom, pan, hover highlighting, and click/drag painting.
class ChartCanvas extends StatefulWidget {
  const ChartCanvas({
    super.key,
    required this.controller,
    this.onViewportSizeChanged,
  });

  /// Central chart state controller.
  final ChartController controller;

  /// Notifies parent widgets whenever the inner grid viewport size changes.
  final ValueChanged<Size>? onViewportSizeChanged;

  static const double topRulerHeight = 20.0;
  static const double leftRulerWidth = 24.0;

  static const Key viewportKey = Key('chart_canvas_viewport');
  static const Key gridPaintKey = Key('chart_canvas_paint');

  static double _leftStripWidthForRows(int rows) {
    if (rows >= 1000) {
      return 34.0;
    }
    if (rows >= 100) {
      return 27.0;
    }
    return 22.0;
  }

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

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
    _updateCursor();
  }

  @override
  void didUpdateWidget(covariant ChartCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _updateCursor();
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    widget.controller.removeListener(_onControllerChanged);
    _restoreBrowserContextMenu();
    _cursorNotifier.dispose();
    _canvasFocusNode.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    _updateCursor();
  }

  bool _isTextInputFocused() {
    final FocusNode? primary = FocusManager.instance.primaryFocus;
    final BuildContext? ctx = primary?.context;
    if (ctx == null) {
      return false;
    }
    if (ctx.widget is EditableText) {
      return true;
    }
    return ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  bool get _isSpacePanActive {
    if (_isTextInputFocused()) {
      return false;
    }
    return HardwareKeyboard.instance.logicalKeysPressed.contains(
      LogicalKeyboardKey.space,
    );
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (event.logicalKey == LogicalKeyboardKey.space) {
      _updateCursor();
    }
    return false;
  }

  void _updateCursor() {
    final MouseCursor next;
    if (_dragMode == _CanvasDragMode.pan) {
      next = SystemMouseCursors.grabbing;
    } else if (_isSpacePanActive ||
        widget.controller.activeTool == ChartTool.pan) {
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
    if (!widget.controller.showLayoutNumbers) {
      return false;
    }
    final Offset panOffset = widget.controller.panOffset;
    final double cellSize = widget.controller.cellPixelSize;
    final double gridRight =
        panOffset.dx + widget.controller.columns * cellSize;
    final double gridBottom = panOffset.dy + widget.controller.rows * cellSize;
    final double leftWidth = ChartCanvas._leftStripWidthForRows(
      widget.controller.rows,
    );

    final bool topClamped =
        panOffset.dy < ChartCanvas.topRulerHeight &&
        gridBottom > ChartCanvas.topRulerHeight;
    final bool leftClamped = panOffset.dx < leftWidth && gridRight > leftWidth;

    if (topClamped &&
        localPosition.dy >= 0 &&
        localPosition.dy < ChartCanvas.topRulerHeight &&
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
    final double cellSize = widget.controller.cellPixelSize;
    if (cellSize <= 0) {
      return const GridCoord(-1, -1);
    }
    final Offset gridPos = localPosition - widget.controller.panOffset;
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
    if (!widget.controller.isInBounds(raw.row, raw.col)) {
      return null;
    }
    return raw;
  }

  void _handlePointerEnter(PointerEnterEvent event) {
    _isPointerInside = true;
    _disableBrowserContextMenu();
    widget.controller.setHoveredCell(_hitTestCell(event.localPosition));
  }

  void _handlePointerHover(PointerHoverEvent event) {
    if (!_isPointerInside) {
      _isPointerInside = true;
      _disableBrowserContextMenu();
    }
    widget.controller.setHoveredCell(_hitTestCell(event.localPosition));
  }

  void _handlePointerExit(PointerExitEvent event) {
    _isPointerInside = false;
    _restoreBrowserContextMenu();
    if (_activePointer == null) {
      widget.controller.setHoveredCell(null);
    }
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (_activePointer != null) {
      return;
    }
    _disableBrowserContextMenu();
    if (!_canvasFocusNode.hasFocus) {
      _canvasFocusNode.requestFocus();
    }

    final GridCoord? hitCell = _hitTestCell(event.localPosition);
    widget.controller.setHoveredCell(hitCell);

    final bool isMiddleButton = (event.buttons & kMiddleMouseButton) != 0;
    final bool isSecondaryButton = (event.buttons & kSecondaryButton) != 0;
    final bool isPrimaryButton =
        (event.buttons & kPrimaryButton) != 0 ||
        event.kind == PointerDeviceKind.touch ||
        event.kind == PointerDeviceKind.stylus;

    // Pan with middle mouse button or Space+drag in any tool mode.
    if (isMiddleButton || (isPrimaryButton && _isSpacePanActive)) {
      _startPan(event.pointer, event.localPosition);
      return;
    }

    // Right-click quick erase while in Paint mode (or Eraser mode).
    if (isSecondaryButton &&
        (widget.controller.activeTool == ChartTool.paint ||
            widget.controller.activeTool == ChartTool.erase)) {
      if (_isOnClampedRuler(event.localPosition)) {
        return;
      }
      _startStrokeDrag(
        pointer: event.pointer,
        mode: _CanvasDragMode.erase,
        localPosition: event.localPosition,
      );
      return;
    }

    if (!isPrimaryButton) {
      return;
    }

    switch (widget.controller.activeTool) {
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
        );
      case ChartTool.erase:
        if (_isOnClampedRuler(event.localPosition)) {
          return;
        }
        _startStrokeDrag(
          pointer: event.pointer,
          mode: _CanvasDragMode.erase,
          localPosition: event.localPosition,
        );
      case ChartTool.fill:
        if (hitCell != null) {
          widget.controller.floodFill(hitCell.row, hitCell.col);
        }
    }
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
  }) {
    _activePointer = pointer;
    _dragMode = mode;
    final GridCoord raw = _rawCellCoord(localPosition);
    _lastRawCell = raw;
    widget.controller.beginStroke();
    if (widget.controller.isInBounds(raw.row, raw.col)) {
      if (mode == _CanvasDragMode.paint) {
        widget.controller.paintCell(raw.row, raw.col);
      } else {
        widget.controller.eraseCell(raw.row, raw.col);
      }
    }
    _updateCursor();
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _activePointer) {
      return;
    }

    final GridCoord? hitCell = _hitTestCell(event.localPosition);
    widget.controller.setHoveredCell(hitCell);

    switch (_dragMode) {
      case _CanvasDragMode.none:
        return;
      case _CanvasDragMode.pan:
        final Offset? previous = _lastPanPosition;
        if (previous != null) {
          widget.controller.panBy(event.localPosition - previous);
        }
        _lastPanPosition = event.localPosition;
      case _CanvasDragMode.paint:
        final GridCoord currentRaw = _rawCellCoord(event.localPosition);
        final GridCoord? prevRaw = _lastRawCell;
        if (prevRaw != null) {
          if (prevRaw != currentRaw) {
            widget.controller.paintLine(
              prevRaw.row,
              prevRaw.col,
              currentRaw.row,
              currentRaw.col,
            );
          }
        } else if (hitCell != null) {
          widget.controller.paintCell(hitCell.row, hitCell.col);
        }
        _lastRawCell = currentRaw;
      case _CanvasDragMode.erase:
        final GridCoord currentRaw = _rawCellCoord(event.localPosition);
        final GridCoord? prevRaw = _lastRawCell;
        if (prevRaw != null) {
          if (prevRaw != currentRaw) {
            widget.controller.eraseLine(
              prevRaw.row,
              prevRaw.col,
              currentRaw.row,
              currentRaw.col,
            );
          }
        } else if (hitCell != null) {
          widget.controller.eraseCell(hitCell.row, hitCell.col);
        }
        _lastRawCell = currentRaw;
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (event.pointer != _activePointer) {
      return;
    }
    _finishActivePointer(clearHoverIfOutside: !_isPointerInside);
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (event.pointer != _activePointer) {
      return;
    }
    _finishActivePointer(clearHoverIfOutside: true);
  }

  void _finishActivePointer({required bool clearHoverIfOutside}) {
    if (_dragMode == _CanvasDragMode.paint ||
        _dragMode == _CanvasDragMode.erase) {
      widget.controller.endStroke();
    }
    _activePointer = null;
    _dragMode = _CanvasDragMode.none;
    _lastRawCell = null;
    _lastPanPosition = null;
    if (clearHoverIfOutside) {
      widget.controller.setHoveredCell(null);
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
        widget.controller.panBy(-scrollEvent.scrollDelta);
        widget.controller.setHoveredCell(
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
        widget.controller.zoomBy(
          scaleEvent.scale,
          focalPoint: scaleEvent.localPosition,
        );
        widget.controller.setHoveredCell(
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
      widget.controller.zoomBy(factor, focalPoint: event.localPosition);
      _lastTrackpadScale = event.scale;
    } else if (event.panDelta != Offset.zero) {
      widget.controller.panBy(event.panDelta);
    }
    widget.controller.setHoveredCell(_hitTestCell(event.localPosition));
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
      widget.controller.setViewportSize(latestSize);
      if (!_hasPerformedInitialFit) {
        _hasPerformedInitialFit = true;
        if (widget.controller.zoom == 1.0 &&
            widget.controller.panOffset == Offset.zero) {
          widget.controller.applyPhysicalLayoutSize(latestSize);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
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
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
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
                              painter: _ChartGridPainter(
                                controller: widget.controller,
                                colorScheme: Theme.of(context).colorScheme,
                              ),
                              size: Size.infinite,
                            ),
                          ),
                          IgnorePointer(
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: _HoverOverlayPainter(
                                  controller: widget.controller,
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
              _CanvasScrollbars(
                controller: widget.controller,
                viewportSize: viewportSize,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _RulerLabelCache {
  static final Map<int, TextPainter> _normalCache = <int, TextPainter>{};
  static final Map<int, TextPainter> _activeCache = <int, TextPainter>{};
  static final Map<int, TextPainter> _majorCache = <int, TextPainter>{};
  static final Map<int, TextPainter> _majorActiveCache = <int, TextPainter>{};

  static TextPainter getPainter(
    int number, {
    bool active = false,
    bool major = false,
    ColorScheme? colorScheme,
  }) {
    final bool isDark = colorScheme?.brightness == Brightness.dark;
    final int cacheKey = (number << 1) | (isDark ? 1 : 0);
    final Map<int, TextPainter> cache = major
        ? (active ? _majorActiveCache : _majorCache)
        : (active ? _activeCache : _normalCache);
    return cache.putIfAbsent(cacheKey, () {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: '$number',
          style: AppTheme.tabularStyle(
            fontSize: 9.5,
            fontWeight: major
                ? FontWeight.w800
                : (active ? FontWeight.w700 : FontWeight.w500),
            color: colorScheme?.onSurfaceVariant ?? AppTheme.slateMuted,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      return tp;
    });
  }
}

class _ChartGridPainter extends CustomPainter {
  _ChartGridPainter({required this.controller, required this.colorScheme})
    : super(
        repaint: Listenable.merge(<Listenable>[
          controller,
          controller.viewportNotifier,
        ]),
      );

  final ChartController controller;
  final ColorScheme colorScheme;

  final Paint _deskPaint = Paint()
    ..style = PaintingStyle.fill
    ..isAntiAlias = false;
  final Paint _shadowPaint = Paint()
    ..style = PaintingStyle.fill
    ..color = const Color(0x18232A35);
  final Paint _unpaintedPaint = Paint()
    ..style = PaintingStyle.fill
    ..isAntiAlias = false;
  final Paint _cellPaint = Paint()
    ..style = PaintingStyle.fill
    ..isAntiAlias = false;
  final Paint _minorPaint = Paint()
    ..style = PaintingStyle.stroke
    ..isAntiAlias = false;
  final Paint _majorPaint = Paint()
    ..style = PaintingStyle.stroke
    ..isAntiAlias = false;
  final Paint _outerBorderPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0
    ..isAntiAlias = false;

  final Path _minorPath = Path();
  final Path _majorPath = Path();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);

    _deskPaint.color = colorScheme.surfaceContainerHighest;
    canvas.drawRect(Offset.zero & size, _deskPaint);

    final int rows = controller.rows;
    final int columns = controller.columns;
    final double cellSize = controller.cellPixelSize;
    if (rows <= 0 || columns <= 0 || cellSize <= 0) {
      canvas.restore();
      return;
    }

    final Offset panOffset = controller.panOffset;
    final double gridLeft = panOffset.dx;
    final double gridTop = panOffset.dy;
    final double gridWidth = columns * cellSize;
    final double gridHeight = rows * cellSize;
    final Rect gridRect = Rect.fromLTWH(
      gridLeft,
      gridTop,
      gridWidth,
      gridHeight,
    );

    if (gridRect.overlaps(Offset.zero & size)) {
      _paintGrid(
        canvas: canvas,
        size: size,
        rows: rows,
        columns: columns,
        cellSize: cellSize,
        gridLeft: gridLeft,
        gridTop: gridTop,
        gridWidth: gridWidth,
        gridHeight: gridHeight,
        gridRect: gridRect,
      );
    }

    if (controller.showLayoutNumbers) {
      _paintBorderRulers(
        canvas: canvas,
        size: size,
        rows: rows,
        columns: columns,
        cellSize: cellSize,
        gridLeft: gridLeft,
        gridTop: gridTop,
        gridWidth: gridWidth,
        gridHeight: gridHeight,
      );
    }

    canvas.restore();
  }

  void _paintGrid({
    required Canvas canvas,
    required Size size,
    required int rows,
    required int columns,
    required double cellSize,
    required double gridLeft,
    required double gridTop,
    required double gridWidth,
    required double gridHeight,
    required Rect gridRect,
  }) {
    // Subtle paper elevation shadow behind the chart sheet (outside cells only).
    canvas.drawRect(gridRect.shift(const Offset(2, 3)), _shadowPaint);

    // Clean warm-linen cell surface for all unpainted boxes.
    _unpaintedPaint.color = colorScheme.surfaceContainerLowest;
    canvas.drawRect(gridRect, _unpaintedPaint);

    final int firstCol = math.max(0, ((-gridLeft) / cellSize).floor());
    final int lastCol = math.min(
      columns - 1,
      ((size.width - gridLeft) / cellSize).floor(),
    );
    final int firstRow = math.max(0, ((-gridTop) / cellSize).floor());
    final int lastRow = math.min(
      rows - 1,
      ((size.height - gridTop) / cellSize).floor(),
    );

    if (firstCol <= lastCol && firstRow <= lastRow) {
      // Strictly one solid opaque color fill per painted cell, zero AA bleed.
      final List<Color?> cells = controller.rawCells;

      for (int r = firstRow; r <= lastRow; r++) {
        final double top = gridTop + r * cellSize;
        final int rowOffset = r * columns;
        for (int c = firstCol; c <= lastCol; c++) {
          final Color? cellColor = cells[rowOffset + c];
          if (cellColor == null) {
            continue;
          }
          _cellPaint.color = cellColor;
          canvas.drawRect(
            Rect.fromLTWH(gridLeft + c * cellSize, top, cellSize, cellSize),
            _cellPaint,
          );
        }
      }

      // Clipped visible span for horizontal and vertical grid lines.
      final double visTop = math.max(0.0, gridTop);
      final double visBottom = math.min(size.height, gridTop + gridHeight);
      final double visLeft = math.max(0.0, gridLeft);
      final double visRight = math.min(size.width, gridLeft + gridWidth);

      final int majorStep = controller.majorGridInterval.step;
      final int endColLine = math.min(columns, lastCol + 1);
      final int endRowLine = math.min(rows, lastRow + 1);

      if (controller.showGridBorders && cellSize >= 2.5) {
        _minorPaint
          ..strokeWidth = cellSize < 6.0 ? 0.5 : 1.0
          ..color = colorScheme.outline;
        _minorPath.reset();

        for (int c = firstCol; c <= endColLine; c++) {
          if (c == 0 || c == columns) {
            continue;
          }
          if (majorStep > 0 && c % majorStep == 0) {
            continue;
          }
          final double x = gridLeft + c * cellSize;
          _minorPath.moveTo(x, visTop);
          _minorPath.lineTo(x, visBottom);
        }

        for (int r = firstRow; r <= endRowLine; r++) {
          if (r == 0 || r == rows) {
            continue;
          }
          if (majorStep > 0 && r % majorStep == 0) {
            continue;
          }
          final double y = gridTop + r * cellSize;
          _minorPath.moveTo(visLeft, y);
          _minorPath.lineTo(visRight, y);
        }
        canvas.drawPath(_minorPath, _minorPaint);
      }

      // Bold high-contrast Major Counting Grid Lines every 5 or 10 cells.
      if (majorStep > 0) {
        _majorPaint
          ..strokeWidth = cellSize < 6.0 ? 1.5 : 2.0
          ..color = colorScheme.onSurface.withValues(alpha: 0.45);
        _majorPath.reset();

        for (int c = firstCol; c <= endColLine; c++) {
          if (c <= 0 || c >= columns || c % majorStep != 0) {
            continue;
          }
          final double x = gridLeft + c * cellSize;
          _majorPath.moveTo(x, visTop);
          _majorPath.lineTo(x, visBottom);
        }

        for (int r = firstRow; r <= endRowLine; r++) {
          if (r <= 0 || r >= rows || r % majorStep != 0) {
            continue;
          }
          final double y = gridTop + r * cellSize;
          _majorPath.moveTo(visLeft, y);
          _majorPath.lineTo(visRight, y);
        }
        canvas.drawPath(_majorPath, _majorPaint);
      }
    }

    // Crisp outer border around the full chart boundary.
    _outerBorderPaint.color = colorScheme.onSurface.withValues(alpha: 0.75);
    canvas.drawRect(gridRect, _outerBorderPaint);
  }

  void _paintBorderRulers({
    required Canvas canvas,
    required Size size,
    required int rows,
    required int columns,
    required double cellSize,
    required double gridLeft,
    required double gridTop,
    required double gridWidth,
    required double gridHeight,
  }) {
    const double topStripHeight = ChartCanvas.topRulerHeight;
    final double leftStripWidth = ChartCanvas._leftStripWidthForRows(rows);
    final double gridRight = gridLeft + gridWidth;
    final double gridBottom = gridTop + gridHeight;

    final bool showTop =
        gridRight > 0 &&
        gridLeft < size.width &&
        gridBottom > topStripHeight &&
        gridTop <= size.height;
    final bool showLeft =
        gridBottom > 0 &&
        gridTop < size.height &&
        gridRight > leftStripWidth &&
        gridLeft <= size.width;

    final bool topClamped = showTop && gridTop < topStripHeight;
    final bool leftClamped = showLeft && gridLeft < leftStripWidth;

    if (showTop) {
      _paintTopRulerStrip(
        canvas: canvas,
        size: size,
        columns: columns,
        cellSize: cellSize,
        gridLeft: gridLeft,
        gridTop: gridTop,
        gridRight: gridRight,
        stripHeight: topStripHeight,
        clamped: topClamped,
        minClipX: (topClamped && leftClamped) ? leftStripWidth : 0.0,
      );
    }

    if (showLeft) {
      _paintLeftRulerStrip(
        canvas: canvas,
        size: size,
        rows: rows,
        cellSize: cellSize,
        gridLeft: gridLeft,
        gridTop: gridTop,
        gridBottom: gridBottom,
        stripWidth: leftStripWidth,
        clamped: leftClamped,
        minClipY: (topClamped && leftClamped) ? topStripHeight : 0.0,
      );
    }

    // Subtle corner cap when both ruler strips clamp at viewport edges.
    if (topClamped && leftClamped) {
      final Rect cornerRect = Rect.fromLTWH(
        0,
        0,
        leftStripWidth,
        topStripHeight,
      );
      final Paint cornerBg = Paint()
        ..style = PaintingStyle.fill
        ..color = colorScheme.surfaceContainerHigh.withValues(alpha: 0.96);
      canvas.drawRect(cornerRect, cornerBg);

      final Paint borderPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..isAntiAlias = false
        ..color = colorScheme.outline;
      canvas.drawLine(
        Offset(leftStripWidth - 0.5, 0),
        Offset(leftStripWidth - 0.5, topStripHeight),
        borderPaint,
      );
      canvas.drawLine(
        Offset(0, topStripHeight - 0.5),
        Offset(leftStripWidth, topStripHeight - 0.5),
        borderPaint,
      );
    }
  }

  void _paintTopRulerStrip({
    required Canvas canvas,
    required Size size,
    required int columns,
    required double cellSize,
    required double gridLeft,
    required double gridTop,
    required double gridRight,
    required double stripHeight,
    required bool clamped,
    required double minClipX,
  }) {
    final double stripBottom = clamped ? stripHeight : gridTop;
    final double stripTop = stripBottom - stripHeight;
    final double clipLeft = math.max(
      minClipX,
      clamped ? gridLeft : gridLeft - 14.0,
    );
    final double clipRight = math.min(
      size.width,
      clamped ? gridRight : gridRight + 14.0,
    );
    if (clipRight <= clipLeft) {
      return;
    }

    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(
        clipLeft,
        clamped ? 0.0 : math.max(0.0, stripTop - 4.0),
        clipRight,
        stripBottom,
      ),
    );

    if (clamped) {
      final Paint backdropPaint = Paint()
        ..style = PaintingStyle.fill
        ..color = colorScheme.surfaceContainerHigh.withValues(alpha: 0.94);
      canvas.drawRect(
        Rect.fromLTRB(
          math.max(minClipX, gridLeft),
          stripTop,
          math.min(size.width, gridRight),
          stripBottom,
        ),
        backdropPaint,
      );
    }

    final GridCoord? hovered = controller.hoveredCell;
    if (hovered != null && hovered.col >= 0 && hovered.col < columns) {
      final double colLeft = gridLeft + hovered.col * cellSize;
      final double colRight = colLeft + cellSize;
      if (colRight >= clipLeft && colLeft <= clipRight) {
        final Paint highlightPaint = Paint()
          ..style = PaintingStyle.fill
          ..color = colorScheme.primaryContainer.withValues(
            alpha: clamped ? 0.95 : 0.85,
          );
        canvas.drawRect(
          Rect.fromLTRB(colLeft, stripTop + 1.0, colRight, stripBottom),
          highlightPaint,
        );
      }
    }

    final int firstCol = math.max(
      0,
      ((clipLeft - gridLeft) / cellSize).floor(),
    );
    final int lastCol = math.min(
      columns - 1,
      ((clipRight - gridLeft) / cellSize).floor(),
    );

    final int preferredStep =
        controller.majorGridInterval == MajorGridInterval.every10 ? 10 : 5;
    int labelStep = preferredStep;
    while (labelStep * cellSize < 26.0 && labelStep < 1000) {
      labelStep *= 2;
    }

    final Paint minorTickPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..isAntiAlias = false
      ..color = colorScheme.outline;
    final Paint majorTickPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..isAntiAlias = false
      ..color = colorScheme.onSurface.withValues(alpha: 0.45);

    final int endColTick = math.min(columns, lastCol + 1);
    for (int c = firstCol; c <= endColTick; c++) {
      final double x = gridLeft + c * cellSize;
      final bool isMajor = c == 0 || c == columns || c % preferredStep == 0;
      if (isMajor) {
        canvas.drawLine(
          Offset(x, stripBottom - 4.5),
          Offset(x, stripBottom),
          majorTickPaint,
        );
      } else if (cellSize >= 6.0) {
        canvas.drawLine(
          Offset(x, stripBottom - 2.5),
          Offset(x, stripBottom),
          minorTickPaint,
        );
      }
    }

    if (controller.showSingleNumbers) {
      if (cellSize >= 14.0) {
        for (int c = firstCol; c <= lastCol; c++) {
          final int num = c + 1;
          final bool active = hovered?.col == c;
          final bool isMajor =
              controller.showMajorNumbers &&
              (num == 1 || num % preferredStep == 0);
          final TextPainter tp = _RulerLabelCache.getPainter(
            num,
            active: active,
            major: isMajor,
          );
          final double centerX = gridLeft + (c + 0.5) * cellSize;
          final double dx = centerX - tp.width / 2;
          if (dx + tp.width < clipLeft || dx > clipRight) {
            continue;
          }
          tp.paint(canvas, Offset(dx, stripBottom - 5.5 - tp.height));
        }
      }
    } else if (controller.showMajorNumbers) {
      final bool showOne =
          firstCol <= 0 && lastCol >= 0 && (labelStep - 1) * cellSize >= 24.0;
      if (showOne) {
        final bool active = hovered?.col == 0;
        final TextPainter tp = _RulerLabelCache.getPainter(
          1,
          active: active,
          major: true,
        );
        final double centerX = gridLeft + 0.5 * cellSize;
        tp.paint(
          canvas,
          Offset(centerX - tp.width / 2, stripBottom - 5.5 - tp.height),
        );
      }

      for (int num = labelStep; num <= columns; num += labelStep) {
        final int colIdx = num - 1;
        if (colIdx < firstCol - 1 || colIdx > lastCol + 1) {
          continue;
        }
        final bool active = hovered?.col == colIdx;
        final TextPainter tp = _RulerLabelCache.getPainter(
          num,
          active: active,
          major: true,
        );
        final double centerX = gridLeft + (colIdx + 0.5) * cellSize;
        final double dx = centerX - tp.width / 2;
        if (dx + tp.width < clipLeft || dx > clipRight) {
          continue;
        }
        tp.paint(canvas, Offset(dx, stripBottom - 5.5 - tp.height));
      }
    }

    if (clamped) {
      final Paint bottomBorder = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..isAntiAlias = false
        ..color = colorScheme.outline;
      canvas.drawLine(
        Offset(math.max(minClipX, gridLeft), stripBottom - 0.5),
        Offset(math.min(size.width, gridRight), stripBottom - 0.5),
        bottomBorder,
      );
    }

    canvas.restore();
  }

  void _paintLeftRulerStrip({
    required Canvas canvas,
    required Size size,
    required int rows,
    required double cellSize,
    required double gridLeft,
    required double gridTop,
    required double gridBottom,
    required double stripWidth,
    required bool clamped,
    required double minClipY,
  }) {
    final double stripRight = clamped ? stripWidth : gridLeft;
    final double stripLeft = stripRight - stripWidth;
    final double clipTop = math.max(
      minClipY,
      clamped ? gridTop : gridTop - 10.0,
    );
    final double clipBottom = math.min(
      size.height,
      clamped ? gridBottom : gridBottom + 10.0,
    );
    if (clipBottom <= clipTop) {
      return;
    }

    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(
        clamped ? 0.0 : math.max(0.0, stripLeft - 14.0),
        clipTop,
        stripRight,
        clipBottom,
      ),
    );

    if (clamped) {
      final Paint backdropPaint = Paint()
        ..style = PaintingStyle.fill
        ..color = colorScheme.surfaceContainerHigh.withValues(alpha: 0.94);
      canvas.drawRect(
        Rect.fromLTRB(
          stripLeft,
          math.max(minClipY, gridTop),
          stripRight,
          math.min(size.height, gridBottom),
        ),
        backdropPaint,
      );
    }

    final GridCoord? hovered = controller.hoveredCell;
    if (hovered != null && hovered.row >= 0 && hovered.row < rows) {
      final double rowTop = gridTop + hovered.row * cellSize;
      final double rowBottom = rowTop + cellSize;
      if (rowBottom >= clipTop && rowTop <= clipBottom) {
        final Paint highlightPaint = Paint()
          ..style = PaintingStyle.fill
          ..color = colorScheme.primaryContainer.withValues(
            alpha: clamped ? 0.95 : 0.85,
          );
        canvas.drawRect(
          Rect.fromLTRB(stripLeft + 1.0, rowTop, stripRight, rowBottom),
          highlightPaint,
        );
      }
    }

    final int firstRow = math.max(0, ((clipTop - gridTop) / cellSize).floor());
    final int lastRow = math.min(
      rows - 1,
      ((clipBottom - gridTop) / cellSize).floor(),
    );

    final int preferredStep =
        controller.majorGridInterval == MajorGridInterval.every10 ? 10 : 5;
    int labelStep = preferredStep;
    while (labelStep * cellSize < 18.0 && labelStep < 1000) {
      labelStep *= 2;
    }

    final Paint minorTickPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..isAntiAlias = false
      ..color = colorScheme.outline;
    final Paint majorTickPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..isAntiAlias = false
      ..color = colorScheme.onSurface.withValues(alpha: 0.45);

    final int endRowTick = math.min(rows, lastRow + 1);
    for (int r = firstRow; r <= endRowTick; r++) {
      final double y = gridTop + r * cellSize;
      final bool isMajor = r == 0 || r == rows || r % preferredStep == 0;
      if (isMajor) {
        canvas.drawLine(
          Offset(stripRight - 4.5, y),
          Offset(stripRight, y),
          majorTickPaint,
        );
      } else if (cellSize >= 6.0) {
        canvas.drawLine(
          Offset(stripRight - 2.5, y),
          Offset(stripRight, y),
          minorTickPaint,
        );
      }
    }

    if (controller.showSingleNumbers) {
      if (cellSize >= 12.0) {
        for (int r = firstRow; r <= lastRow; r++) {
          final int num = r + 1;
          final bool active = hovered?.row == r;
          final bool isMajor =
              controller.showMajorNumbers &&
              (num == 1 || num % preferredStep == 0);
          final TextPainter tp = _RulerLabelCache.getPainter(
            num,
            active: active,
            major: isMajor,
          );
          final double centerY = gridTop + (r + 0.5) * cellSize;
          final double dy = centerY - tp.height / 2;
          if (dy + tp.height < clipTop || dy > clipBottom) {
            continue;
          }
          tp.paint(canvas, Offset(stripRight - 6.5 - tp.width, dy));
        }
      }
    } else if (controller.showMajorNumbers) {
      final bool showOne =
          firstRow <= 0 && lastRow >= 0 && (labelStep - 1) * cellSize >= 18.0;
      if (showOne) {
        final bool active = hovered?.row == 0;
        final TextPainter tp = _RulerLabelCache.getPainter(
          1,
          active: active,
          major: true,
        );
        final double centerY = gridTop + 0.5 * cellSize;
        tp.paint(
          canvas,
          Offset(stripRight - 6.5 - tp.width, centerY - tp.height / 2),
        );
      }

      for (int num = labelStep; num <= rows; num += labelStep) {
        final int rowIdx = num - 1;
        if (rowIdx < firstRow - 1 || rowIdx > lastRow + 1) {
          continue;
        }
        final bool active = hovered?.row == rowIdx;
        final TextPainter tp = _RulerLabelCache.getPainter(
          num,
          active: active,
          major: true,
        );
        final double centerY = gridTop + (rowIdx + 0.5) * cellSize;
        final double dy = centerY - tp.height / 2;
        if (dy + tp.height < clipTop || dy > clipBottom) {
          continue;
        }
        tp.paint(canvas, Offset(stripRight - 6.5 - tp.width, dy));
      }
    }

    if (clamped) {
      final Paint rightBorder = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..isAntiAlias = false
        ..color = colorScheme.outline;
      canvas.drawLine(
        Offset(stripRight - 0.5, math.max(minClipY, gridTop)),
        Offset(stripRight - 0.5, math.min(size.height, gridBottom)),
        rightBorder,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ChartGridPainter oldDelegate) {
    return oldDelegate.controller != controller ||
        oldDelegate.colorScheme != colorScheme;
  }
}

/// Lightweight overlay painter for the hovered cell outline so pointer
/// movement never repaints the full chart grid or rulers.
class _HoverOverlayPainter extends CustomPainter {
  _HoverOverlayPainter({required this.controller, required this.colorScheme})
    : super(
        repaint: Listenable.merge(<Listenable>[
          controller.hoveredCellNotifier,
          controller.viewportNotifier,
          controller,
        ]),
      );

  final ChartController controller;
  final ColorScheme colorScheme;

  final Paint _haloPaint = Paint()
    ..style = PaintingStyle.stroke
    ..isAntiAlias = false
    ..color = Colors.white;
  final Paint _accentPaint = Paint()
    ..style = PaintingStyle.stroke
    ..isAntiAlias = false;

  @override
  void paint(Canvas canvas, Size size) {
    final GridCoord? hovered = controller.hoveredCell;
    if (hovered == null) {
      return;
    }
    final double cellSize = controller.cellPixelSize;
    if (cellSize <= 0) {
      return;
    }
    final Offset panOffset = controller.panOffset;
    final Rect cellRect = Rect.fromLTWH(
      panOffset.dx + hovered.col * cellSize,
      panOffset.dy + hovered.row * cellSize,
      cellSize,
      cellSize,
    );
    if (!cellRect.overlaps(Offset.zero & size)) {
      return;
    }

    final double inset = cellSize >= 10.0 ? 1.0 : 0.0;
    final Rect outlineRect = inset > 0 ? cellRect.deflate(inset) : cellRect;

    _haloPaint.strokeWidth = cellSize >= 10.0 ? 3.0 : 2.0;
    _accentPaint
      ..strokeWidth = cellSize >= 10.0 ? 1.6 : 1.2
      ..color = controller.activeTool == ChartTool.erase
          ? colorScheme.secondary
          : colorScheme.primary;

    canvas.drawRect(outlineRect, _haloPaint);
    canvas.drawRect(outlineRect, _accentPaint);
  }

  @override
  bool shouldRepaint(covariant _HoverOverlayPainter oldDelegate) {
    return oldDelegate.controller != controller ||
        oldDelegate.colorScheme != colorScheme;
  }
}

class _CanvasScrollbars extends StatelessWidget {
  const _CanvasScrollbars({
    required this.controller,
    required this.viewportSize,
  });

  final ChartController controller;
  final Size viewportSize;

  static const double _barThickness = 12.0;
  static const double _barMargin = 4.0;
  static const double _minThumbLength = 28.0;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        controller,
        controller.viewportNotifier,
      ]),
      builder: (BuildContext context, _) {
        final double cellSize = controller.cellPixelSize;
        final double gridWidth = controller.columns * cellSize;
        final double gridHeight = controller.rows * cellSize;
        final Offset pan = controller.panOffset;

        final bool showHorizontal =
            gridWidth > viewportSize.width ||
            pan.dx < 0 ||
            pan.dx + gridWidth > viewportSize.width;
        final bool showVertical =
            gridHeight > viewportSize.height ||
            pan.dy < 0 ||
            pan.dy + gridHeight > viewportSize.height;

        if (!showHorizontal && !showVertical) {
          return const SizedBox.shrink();
        }

        final double hTrackLength = math.max(
          0.0,
          viewportSize.width -
              _barMargin * 2 -
              (showVertical ? _barThickness + _barMargin : 0.0),
        );
        final double vTrackLength = math.max(
          0.0,
          viewportSize.height -
              _barMargin * 2 -
              (showHorizontal ? _barThickness + _barMargin : 0.0),
        );

        return Stack(
          children: <Widget>[
            if (showHorizontal && hTrackLength > _minThumbLength)
              Positioned(
                left: _barMargin,
                bottom: _barMargin,
                width: hTrackLength,
                height: _barThickness,
                child: _buildBar(
                  axis: Axis.horizontal,
                  trackLength: hTrackLength,
                  viewportSpan: viewportSize.width,
                  contentStart: pan.dx,
                  contentSpan: gridWidth,
                  colorScheme: colorScheme,
                  onPanDelta: (double delta) {
                    final double minDx = math.min(
                      0.0,
                      viewportSize.width - gridWidth,
                    );
                    final double maxDx = math.max(
                      0.0,
                      viewportSize.width - gridWidth,
                    );
                    controller.setPanOffset(
                      Offset((pan.dx + delta).clamp(minDx, maxDx), pan.dy),
                    );
                  },
                ),
              ),
            if (showVertical && vTrackLength > _minThumbLength)
              Positioned(
                top: _barMargin,
                right: _barMargin,
                width: _barThickness,
                height: vTrackLength,
                child: _buildBar(
                  axis: Axis.vertical,
                  trackLength: vTrackLength,
                  viewportSpan: viewportSize.height,
                  contentStart: pan.dy,
                  contentSpan: gridHeight,
                  colorScheme: colorScheme,
                  onPanDelta: (double delta) {
                    final double minDy = math.min(
                      0.0,
                      viewportSize.height - gridHeight,
                    );
                    final double maxDy = math.max(
                      0.0,
                      viewportSize.height - gridHeight,
                    );
                    controller.setPanOffset(
                      Offset(pan.dx, (pan.dy + delta).clamp(minDy, maxDy)),
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildBar({
    required Axis axis,
    required double trackLength,
    required double viewportSpan,
    required double contentStart,
    required double contentSpan,
    required ColorScheme colorScheme,
    required ValueChanged<double> onPanDelta,
  }) {
    final double totalStart = math.min(0.0, contentStart);
    final double totalEnd = math.max(viewportSpan, contentStart + contentSpan);
    final double totalSpan = math.max(viewportSpan, totalEnd - totalStart);
    final double maxScroll = math.max(0.0, totalSpan - viewportSpan);

    final double thumbLength = (trackLength * (viewportSpan / totalSpan)).clamp(
      _minThumbLength,
      trackLength,
    );
    final double maxThumbTravel = math.max(0.0, trackLength - thumbLength);
    final double scrollFraction = maxScroll > 0
        ? (-totalStart / maxScroll).clamp(0.0, 1.0)
        : 0.0;
    final double thumbOffset = scrollFraction * maxThumbTravel;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragUpdate: axis == Axis.horizontal
          ? (DragUpdateDetails details) {
              if (maxThumbTravel <= 0 || maxScroll <= 0) {
                return;
              }
              onPanDelta(-(details.delta.dx / maxThumbTravel) * maxScroll);
            }
          : null,
      onVerticalDragUpdate: axis == Axis.vertical
          ? (DragUpdateDetails details) {
              if (maxThumbTravel <= 0 || maxScroll <= 0) {
                return;
              }
              onPanDelta(-(details.delta.dy / maxThumbTravel) * maxScroll);
            }
          : null,
      onTapDown: (TapDownDetails details) {
        if (maxThumbTravel <= 0 || maxScroll <= 0) {
          return;
        }
        final double tapPos = axis == Axis.horizontal
            ? details.localPosition.dx
            : details.localPosition.dy;
        final double targetThumbOffset = (tapPos - thumbLength / 2).clamp(
          0.0,
          maxThumbTravel,
        );
        final double deltaThumb = targetThumbOffset - thumbOffset;
        onPanDelta(-(deltaThumb / maxThumbTravel) * maxScroll);
      },
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(_barThickness / 2),
          border: Border.all(
            color: colorScheme.outline.withValues(alpha: 0.35),
          ),
        ),
        child: Stack(
          children: <Widget>[
            Positioned(
              left: axis == Axis.horizontal ? thumbOffset : 2.0,
              top: axis == Axis.vertical ? thumbOffset : 2.0,
              width: axis == Axis.horizontal
                  ? thumbLength
                  : _barThickness - 4.0,
              height: axis == Axis.vertical ? thumbLength : _barThickness - 4.0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(
                    (_barThickness - 4.0) / 2,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
