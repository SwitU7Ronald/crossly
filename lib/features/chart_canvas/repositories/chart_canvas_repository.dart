import 'dart:collection';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/models/measurement_unit.dart';
import '../../../core/utils/color_utils.dart';
import '../../../core/utils/measurement_utils.dart';
import '../../color_palette/repositories/color_palette_repository.dart';
import '../../dimensions/models/chart_dimensions.dart';
import '../../dimensions/models/chart_orientation.dart';
import '../../dimensions/repositories/dimensions_repository.dart';
import '../models/cell_count_mode.dart';
import '../models/chart_snapshot.dart';
import '../models/chart_tool.dart';
import '../models/chart_view_settings.dart';
import '../models/grid_coord.dart';
import '../models/major_grid_interval.dart';
import '../utils/grid_drawing_utils.dart';

/// Central reactive repository for chart grid state, dimensions/orientation,
/// tools, undo/redo history, viewport pan/zoom, and view options.
class ChartCanvasRepository extends ChangeNotifier
    implements DimensionsRepository, ColorUsageProvider {
  ChartCanvasRepository({
    required this._colorPalette,
    ChartDimensions? initialDimensions,
    MajorGridInterval initialMajorGridInterval = MajorGridInterval.none,
  }) : _dimensions = initialDimensions ?? const ChartDimensions(),
       _majorGridInterval = initialMajorGridInterval {
    _cells = List<Color?>.filled(_dimensions.totalBoxes, null);
  }

  /// Maximum undo/redo history entries retained in memory.
  static const int maxHistory = 50;

  /// Minimum interactive canvas zoom multiplier (5%).
  static const double minZoom = 0.05;

  /// Maximum interactive canvas zoom multiplier (1600%).
  static const double maxZoom = 16.0;

  final ColorPaletteRepository _colorPalette;

  ChartDimensions _dimensions;
  late List<Color?> _cells;
  ChartTool _activeTool = ChartTool.paint;
  MajorGridInterval _majorGridInterval;
  CellCountMode _cellCountMode = CellCountMode.off;
  bool _showMajorNumbers = true;
  bool _showSingleNumbers = true;
  bool _showGridBorders = true;

  double _zoom = 1.0;
  Offset _panOffset = Offset.zero;
  Size? _viewportSize;
  double _rulerTextScale = 1.0;
  bool _isAutoFitted = true;

  /// Granular notifier for the currently hovered cell so hover updates
  /// do not trigger full-grid repaints or unrelated panel rebuilds.
  final ValueNotifier<GridCoord?> hoveredCellNotifier =
      ValueNotifier<GridCoord?>(null);

  /// Granular notifier for pan/zoom viewport changes so pan/zoom gestures
  /// do not rebuild unrelated panels.
  final ChangeNotifier viewportNotifier = ChangeNotifier();

  final List<ChartSnapshot> _undoStack = <ChartSnapshot>[];
  final List<ChartSnapshot> _redoStack = <ChartSnapshot>[];

  int _paintedCount = 0;
  final Map<Color, int> _colorCounts = <Color, int>{};

  bool _inStroke = false;
  bool _strokeModified = false;
  ChartSnapshot? _pendingStrokeSnapshot;

  /// Active physical dimensions, measurement unit, and derived row/column counts.
  @override
  ChartDimensions get dimensions => _dimensions;

  /// Active measurement unit (`in` or `cm`).
  @override
  MeasurementUnit get unit => _dimensions.unit;

  /// Number of vertical grid rows.
  int get rows => _dimensions.rows;

  /// Number of horizontal grid columns.
  int get columns => _dimensions.columns;

  /// Total boxes in the chart (`rows * columns`).
  int get totalBoxes => _dimensions.totalBoxes;

  /// Read-only view of all grid cells in row-major order (`row * columns + col`).
  List<Color?> get cells => UnmodifiableListView<Color?>(_cells);

  /// Direct backing list for high-frequency canvas painting without allocating
  /// an [UnmodifiableListView] wrapper on every frame.
  List<Color?> get rawCells => _cells;

  /// Currently active studio tool.
  ChartTool get activeTool => _activeTool;

  /// Interval for major counting grid lines (`5`, `10`, or `Off`).
  MajorGridInterval get majorGridInterval => _majorGridInterval;

  /// Mode for displaying consecutive same-color run counts inside cells.
  CellCountMode get cellCountMode => _cellCountMode;

  /// Whether major (every 5/10) row and column numbers are shown on the canvas rulers.
  bool get showMajorNumbers => _showMajorNumbers;

  /// Whether individual (every single cell) row and column numbers are shown on the canvas rulers.
  bool get showSingleNumbers => _showSingleNumbers;

  /// Whether any row and column layout numbers are shown on the canvas rulers.
  bool get showLayoutNumbers => _showMajorNumbers || _showSingleNumbers;

  /// Whether individual grid box borders (minor grid lines) are drawn.
  bool get showGridBorders => _showGridBorders;

  /// Current snapshot of all user-configurable canvas view options.
  ChartViewSettings get viewSettings => ChartViewSettings(
    showMajorNumbers: _showMajorNumbers,
    showSingleNumbers: _showSingleNumbers,
    showGridBorders: _showGridBorders,
    majorGridInterval: _majorGridInterval,
    cellCountMode: _cellCountMode,
  );

  /// Current canvas zoom multiplier clamped to `[effectiveMinZoom, effectiveMaxZoom]`.
  double get zoom => _zoom;

  /// Dynamic minimum zoom allowing even huge charts to fit narrow mobile viewports.
  double get effectiveMinZoom {
    final double unscaledW =
        _dimensions.actualWidthInches * MeasurementUtils.basePixelsPerInch;
    final double unscaledH =
        _dimensions.actualHeightInches * MeasurementUtils.basePixelsPerInch;
    final double maxUnscaledSide = math.max(unscaledW, unscaledH);
    if (!maxUnscaledSide.isFinite || maxUnscaledSide <= 0) {
      return minZoom;
    }
    final double floorByPixels = math.max(0.0005, 24.0 / maxUnscaledSide);
    final Size? vp = _viewportSize;
    if (vp == null || !_isValidSize(vp)) {
      return math.min(
        minZoom,
        math.max(floorByPixels, 120.0 / maxUnscaledSide),
      );
    }
    final double fitZoom = _computeRawFitZoom(vp, _responsiveFitPadding(vp));
    return math.min(minZoom, math.max(floorByPixels, fitZoom * 0.75));
  }

  /// Dynamic maximum zoom ensuring fine physical box sizes can zoom comfortably
  /// past single-number readability.
  double get effectiveMaxZoom {
    final double unscaledCell = _unscaledCellSize;
    if (!unscaledCell.isFinite || unscaledCell <= 0) {
      return maxZoom;
    }
    final double fineBoxZoom = (240.0 / unscaledCell).clamp(maxZoom, 1024.0);
    return math.max(maxZoom, fineBoxZoom);
  }

  /// Whether the chart can be zoomed out further from the current [zoom].
  bool get canZoomOut => _zoom > effectiveMinZoom + 1e-6;

  /// Whether the chart can be zoomed in further from the current [zoom].
  bool get canZoomIn => _zoom < effectiveMaxZoom - 1e-6;

  /// Whether the current viewport transform is in automatic fit mode (no manual
  /// pan/zoom overrides since the last fit/dimension reset).
  bool get isAutoFitted => _isAutoFitted;

  /// Clamped text scale factor currently used to size canvas coordinate rulers.
  double get rulerTextScale => _rulerTextScale;

  /// Computes whether horizontal and vertical scrollbars are active for
  /// [viewportSize], along with outer edge reserves (`16.0` px) so clamped
  /// bottom and right rulers never collide with scrollbar thumbs.
  static ({
    bool showHorizontal,
    bool showVertical,
    double bottomReserve,
    double rightReserve,
  })
  scrollbarVisibility({
    required ChartCanvasRepository repository,
    required Size viewportSize,
  }) {
    final double cellSize = repository.cellPixelSize;
    final double gridWidth = repository.columns * cellSize;
    final double gridHeight = repository.rows * cellSize;
    final Offset pan = repository.panOffset;
    final double hGuard = repository.showLayoutNumbers
        ? leftRulerWidthForRows(
            repository.rows,
            textScale: repository.rulerTextScale,
          )
        : 0.0;
    final double vGuard = repository.showLayoutNumbers
        ? topRulerHeight(textScale: repository.rulerTextScale)
        : 0.0;

    final bool showHorizontal =
        gridWidth + hGuard * 2 > viewportSize.width ||
        pan.dx < hGuard ||
        pan.dx + gridWidth > viewportSize.width - hGuard;
    final bool showVertical =
        gridHeight + vGuard * 2 > viewportSize.height ||
        pan.dy < vGuard ||
        pan.dy + gridHeight > viewportSize.height - vGuard;

    const double trackReserve = 16.0;
    return (
      showHorizontal: showHorizontal,
      showVertical: showVertical,
      bottomReserve: showHorizontal ? trackReserve : 0.0,
      rightReserve: showVertical ? trackReserve : 0.0,
    );
  }

  /// Height of the top/bottom column-ruler strip in logical pixels for [textScale].
  static double topRulerHeight({double textScale = 1.0}) {
    final double clamped = textScale.clamp(0.9, 1.45);
    return (20.0 + (clamped - 1.0) * 14.0).clamp(18.0, 28.0).ceilToDouble();
  }

  /// Width of the left row-ruler strip in logical pixels for [rows] and [textScale].
  static double leftRulerWidthForRows(int rows, {double textScale = 1.0}) {
    final double baseWidth;
    if (rows >= 1000) {
      baseWidth = 34.0;
    } else if (rows >= 100) {
      baseWidth = 27.0;
    } else {
      baseWidth = 22.0;
    }
    final double clamped = textScale.clamp(0.9, 1.45);
    if (clamped <= 1.0) {
      return baseWidth;
    }
    return ((baseWidth - 6.5) * clamped + 7.5).ceilToDouble();
  }

  double get _unscaledCellSize =>
      _dimensions.boxSizeInches * MeasurementUtils.basePixelsPerInch;

  /// Logical pixel size of one grid box at the current [zoom], scaled from physical box size.
  double get cellPixelSize => _unscaledCellSize * _zoom;

  /// Top-left offset of the chart grid inside the canvas viewport.
  Offset get panOffset => _panOffset;

  /// Last reported inner grid viewport size, or `null` before first layout.
  Size? get viewportSize => _viewportSize;

  /// Currently hovered grid coordinate, or `null` when pointer is outside.
  GridCoord? get hoveredCell => hoveredCellNotifier.value;

  /// Number of painted boxes currently on the chart.
  @override
  int get paintedCount => _paintedCount;

  /// Percentage of boxes painted (`0.0`..`100.0`).
  double get paintedPercentage =>
      totalBoxes == 0 ? 0.0 : (_paintedCount / totalBoxes) * 100.0;

  /// Count of boxes painted per distinct solid opaque color.
  @override
  Map<Color, int> get colorCounts =>
      UnmodifiableMapView<Color, int>(_colorCounts);

  /// Whether an undo step is available.
  bool get canUndo => _undoStack.isNotEmpty;

  /// Whether a redo step is available.
  bool get canRedo => _redoStack.isNotEmpty;

  /// Returns whether `(row, col)` lies within current grid bounds.
  bool isInBounds(int row, int col) {
    return row >= 0 && row < rows && col >= 0 && col < columns;
  }

  /// Returns the solid color at `(row, col)`, or `null` if unpainted or out of bounds.
  Color? cellAt(int row, int col) {
    if (!isInBounds(row, col)) {
      return null;
    }
    return _cells[row * columns + col];
  }

  /// Toggles visibility of major (every 5/10) row and column numbers.
  void toggleMajorNumbers() {
    _showMajorNumbers = !_showMajorNumbers;
    notifyListeners();
  }

  /// Toggles visibility of individual (every single cell) row and column numbers.
  void toggleSingleNumbers() {
    _showSingleNumbers = !_showSingleNumbers;
    notifyListeners();
  }

  /// Toggles visibility of individual grid box borders (minor grid lines).
  void toggleGridBorders() {
    _showGridBorders = !_showGridBorders;
    notifyListeners();
  }

  /// Sets the counting interval for bold major grid lines (`5`, `10`, or `Off`).
  void setMajorGridInterval(MajorGridInterval interval) {
    if (_majorGridInterval == interval) {
      return;
    }
    _majorGridInterval = interval;
    notifyListeners();
  }

  /// Sets the mode for displaying consecutive same-color run counts inside cells.
  void setCellCountMode(CellCountMode mode) {
    if (_cellCountMode == mode) {
      return;
    }
    _cellCountMode = mode;
    notifyListeners();
  }

  /// Resets view options (grid numbers, borders, major counting lines, cell run counts) to defaults.
  void resetViewOptions() {
    _showMajorNumbers = true;
    _showSingleNumbers = true;
    _showGridBorders = true;
    _majorGridInterval = MajorGridInterval.none;
    _cellCountMode = CellCountMode.off;
    notifyListeners();
  }

  /// Updates the clamped ruler text scale factor so fit clearance matches active
  /// accessibility text scaling without clipping ruler labels.
  void setRulerTextScale(double textScale) {
    if (!textScale.isFinite) {
      return;
    }
    final double next = textScale.clamp(0.9, 1.45).toDouble();
    if ((next - _rulerTextScale).abs() < 1e-3) {
      return;
    }
    _rulerTextScale = next;
    if (_isAutoFitted &&
        _viewportSize != null &&
        _isValidSize(_viewportSize!)) {
      final bool changed = _applyAutoFit(_viewportSize!);
      if (changed) {
        viewportNotifier.notifyListeners();
      }
    }
  }

  /// Updates the known inner grid viewport [size]. In auto-fit mode, re-fits
  /// smoothly (optionally deferring intermediate small animation steps via
  /// [deferAutoFit]); in manual pan/zoom mode, preserves the viewport focal center.
  void setViewportSize(Size size, {bool deferAutoFit = false}) {
    if (!_isValidSize(size) || _viewportSize == size) {
      return;
    }
    final Size? oldSize = _viewportSize;
    _viewportSize = size;
    if (oldSize == null) {
      return;
    }

    if (_isAutoFitted) {
      final bool stillFitsInside = _gridFitsComfortablyIn(size);
      if (deferAutoFit && stillFitsInside) {
        final double gridWidth = columns * cellPixelSize;
        final double gridHeight = rows * cellPixelSize;
        final EdgeInsets pad = _responsiveFitPadding(size);
        final double availW = math.max(40.0, size.width - pad.horizontal);
        final double availH = math.max(40.0, size.height - pad.vertical);
        final Offset nextPan = Offset(
          pad.left + (availW - gridWidth) / 2,
          pad.top + (availH - gridHeight) / 2,
        );
        if ((nextPan - _panOffset).distance > 1e-4) {
          _panOffset = nextPan;
          viewportNotifier.notifyListeners();
        }
        return;
      }

      if (_applyAutoFit(size)) {
        viewportNotifier.notifyListeners();
      }
      return;
    }

    final double gridWidth = columns * cellPixelSize;
    final double gridHeight = rows * cellPixelSize;
    double nextDx = _panOffset.dx + (size.width - oldSize.width) / 2;
    double nextDy = _panOffset.dy + (size.height - oldSize.height) / 2;

    final double leftGuard = showLayoutNumbers
        ? leftRulerWidthForRows(rows, textScale: _rulerTextScale)
        : 0.0;
    final double topGuard = showLayoutNumbers
        ? topRulerHeight(textScale: _rulerTextScale)
        : 0.0;
    final double rightGuard = leftGuard;
    final double bottomGuard = topGuard;

    if (gridWidth > size.width) {
      final double minDx = size.width - gridWidth - rightGuard - 24.0;
      final double maxDx = math.max(minDx, leftGuard + 16.0);
      nextDx = nextDx.clamp(minDx, maxDx);
    } else {
      final double minDx = math.min(0.0, 40.0 - gridWidth);
      final double maxDx = math.max(minDx, size.width - 40.0);
      nextDx = nextDx.clamp(minDx, maxDx);
    }

    if (gridHeight > size.height) {
      final double minDy = size.height - gridHeight - bottomGuard - 24.0;
      final double maxDy = math.max(minDy, topGuard + 16.0);
      nextDy = nextDy.clamp(minDy, maxDy);
    } else {
      final double minDy = math.min(0.0, 40.0 - gridHeight);
      final double maxDy = math.max(minDy, size.height - 40.0);
      nextDy = nextDy.clamp(minDy, maxDy);
    }

    final Offset nextPan = Offset(nextDx, nextDy);
    if ((nextPan - _panOffset).distance > 1e-4) {
      _panOffset = nextPan;
      viewportNotifier.notifyListeners();
    }
  }

  /// Re-applies automatic fit using current viewport dimensions if [isAutoFitted]
  /// is active (for example after a sidebar slide animation settles).
  void reapplyAutoFit() {
    if (!_isAutoFitted ||
        _viewportSize == null ||
        !_isValidSize(_viewportSize!)) {
      return;
    }
    if (_applyAutoFit(_viewportSize!)) {
      viewportNotifier.notifyListeners();
      notifyListeners();
    }
  }

  /// Centers the current scaled grid inside [viewportSize] (or [this.viewportSize]).
  void centerInViewport([Size? viewportSize]) {
    final Size? targetSize = viewportSize ?? _viewportSize;
    if (targetSize == null || !_isValidSize(targetSize)) {
      return;
    }
    _viewportSize ??= targetSize;
    _isAutoFitted = false;
    final double gridWidth = columns * cellPixelSize;
    final double gridHeight = rows * cellPixelSize;
    final Offset centered = Offset(
      (targetSize.width - gridWidth) / 2,
      (targetSize.height - gridHeight) / 2,
    );
    if ((centered - _panOffset).distance < 1e-6) {
      return;
    }
    _panOffset = centered;
    viewportNotifier.notifyListeners();
  }

  /// Converts active physical lengths and box size between inches and centimeters
  /// (`1 in = 2.54 cm`) while keeping grid rows, columns, and painted cells intact.
  @override
  void setMeasurementUnit(MeasurementUnit unit) {
    if (_dimensions.unit == unit) {
      return;
    }
    _finalizeOpenStrokeIfAny();
    _dimensions = _dimensions.convertedTo(unit);

    for (int i = 0; i < _undoStack.length; i++) {
      _undoStack[i] = _undoStack[i].withUnit(unit);
    }
    for (int i = 0; i < _redoStack.length; i++) {
      _redoStack[i] = _redoStack[i].withUnit(unit);
    }
    notifyListeners();
  }

  /// Updates physical length inputs and/or single box size in the active [unit],
  /// preserving overlapping painted cells, syncing [ChartOrientation], and scaling
  /// the canvas layout proportionally to the entered physical size.
  @override
  void updateDimensions({double? width, double? height, double? boxSize}) {
    if (width != null && (!width.isFinite || width <= 0)) {
      return;
    }
    if (height != null && (!height.isFinite || height <= 0)) {
      return;
    }
    if (boxSize != null && (!boxSize.isFinite || boxSize <= 0)) {
      return;
    }

    final double nextW = width ?? _dimensions.width;
    final double nextH = height ?? _dimensions.height;
    final double nextBox = boxSize ?? _dimensions.boxSize;

    final ChartOrientation nextOrientation;
    if ((nextW - nextH).abs() < 1e-9) {
      nextOrientation = _dimensions.orientation;
    } else if (nextW < nextH) {
      nextOrientation = ChartOrientation.portrait;
    } else {
      nextOrientation = ChartOrientation.landscape;
    }

    final ChartDimensions nextDimensions = ChartDimensions(
      width: nextW,
      height: nextH,
      boxSize: nextBox,
      unit: _dimensions.unit,
      orientation: nextOrientation,
    );

    if (nextDimensions == _dimensions) {
      return;
    }

    _finalizeOpenStrokeIfAny();
    _pushUndoSnapshot(_captureSnapshot());
    _redoStack.clear();

    final ChartDimensions oldDimensions = _dimensions;
    final int oldRows = oldDimensions.rows;
    final int oldCols = oldDimensions.columns;
    final int newRows = nextDimensions.rows;
    final int newCols = nextDimensions.columns;

    if (oldRows != newRows || oldCols != newCols) {
      final List<Color?> nextCells = List<Color?>.filled(
        newRows * newCols,
        null,
      );
      if (oldRows > 0 && oldCols > 0) {
        final int rowShift = (newRows - oldRows) ~/ 2;
        final int colShift = (newCols - oldCols) ~/ 2;
        for (int r = 0; r < oldRows; r++) {
          final int dstR = r + rowShift;
          if (dstR < 0 || dstR >= newRows) continue;
          final int oldRowOffset = r * oldCols;
          final int newRowOffset = dstR * newCols;
          for (int c = 0; c < oldCols; c++) {
            final int dstC = c + colShift;
            if (dstC < 0 || dstC >= newCols) continue;
            nextCells[newRowOffset + dstC] = _cells[oldRowOffset + c];
          }
        }
      }
      _cells = nextCells;
    }

    _dimensions = nextDimensions;
    _recomputeStats();
    _clampHoveredCell();

    final bool layoutChanged =
        oldRows != newRows ||
        oldCols != newCols ||
        (oldDimensions.actualWidthInches - nextDimensions.actualWidthInches)
                .abs() >
            1e-9 ||
        (oldDimensions.actualHeightInches - nextDimensions.actualHeightInches)
                .abs() >
            1e-9;
    bool viewportChanged = false;
    if (layoutChanged && _viewportSize != null) {
      viewportChanged = _applyAutoFit(_viewportSize!);
    }
    if (viewportChanged) {
      viewportNotifier.notifyListeners();
    }
    notifyListeners();
  }

  /// Switches chart orientation, swapping width & height if needed to enforce
  /// Portrait (`W <= H`) or Landscape (`W >= H`), cleanly rotating painted cells 90 degrees,
  /// and updating the canvas layout proportionally.
  @override
  void setOrientation(ChartOrientation orientation) {
    final bool needsSwap =
        (orientation == ChartOrientation.portrait &&
            _dimensions.width > _dimensions.height) ||
        (orientation == ChartOrientation.landscape &&
            _dimensions.width < _dimensions.height);

    if (!needsSwap && _dimensions.orientation == orientation) {
      return;
    }

    _finalizeOpenStrokeIfAny();
    _pushUndoSnapshot(_captureSnapshot());
    _redoStack.clear();

    if (!needsSwap) {
      _dimensions = _dimensions.copyWith(orientation: orientation);
      notifyListeners();
      return;
    }

    final int oldRows = _dimensions.rows;
    final int oldCols = _dimensions.columns;
    final ChartDimensions nextDimensions = ChartDimensions(
      width: _dimensions.height,
      height: _dimensions.width,
      boxSize: _dimensions.boxSize,
      unit: _dimensions.unit,
      orientation: orientation,
    );
    final int newRows = nextDimensions.rows;
    final int newCols = nextDimensions.columns;

    final List<Color?> rotatedCells = List<Color?>.filled(
      newRows * newCols,
      null,
    );
    final bool rotateClockwise = orientation == ChartOrientation.landscape;

    for (int r = 0; r < oldRows; r++) {
      for (int c = 0; c < oldCols; c++) {
        final Color? color = _cells[r * oldCols + c];
        if (color == null) {
          continue;
        }
        final int nr = rotateClockwise ? c : (oldCols - 1 - c);
        final int nc = rotateClockwise ? (oldRows - 1 - r) : r;
        if (nr >= 0 && nr < newRows && nc >= 0 && nc < newCols) {
          rotatedCells[nr * newCols + nc] = color;
        }
      }
    }

    _dimensions = nextDimensions;
    _cells = rotatedCells;
    _recomputeStats();
    _clampHoveredCell();
    bool viewportChanged = false;
    if ((oldRows != newRows || oldCols != newCols) && _viewportSize != null) {
      viewportChanged = _applyAutoFit(_viewportSize!);
    }
    if (viewportChanged) {
      viewportNotifier.notifyListeners();
    }
    notifyListeners();
  }

  /// Sets the active studio interaction tool.
  void setTool(ChartTool tool) {
    if (_activeTool == tool) {
      return;
    }
    _activeTool = tool;
    notifyListeners();
  }

  /// Updates the hovered grid coordinate, or clears it when `null` or out of bounds.
  void setHoveredCell(GridCoord? coord) {
    final GridCoord? normalized =
        (coord != null && isInBounds(coord.row, coord.col)) ? coord : null;
    if (hoveredCellNotifier.value == normalized) {
      return;
    }
    hoveredCellNotifier.value = normalized;
  }

  /// Begins a batched paint or erase drag stroke so all cells modified before [endStroke]
  /// become a single undo step.
  void beginStroke() {
    _finalizeOpenStrokeIfAny();
    _pendingStrokeSnapshot = _captureSnapshot();
    _inStroke = true;
    _strokeModified = false;
  }

  /// Paints `(row, col)` with [color] (defaults to active palette color),
  /// forced to `alpha == 0xFF`. Returns `true` if the cell color changed.
  bool paintCell(int row, int col, {Color? color}) {
    final Color opaque = ColorUtils.forceOpaque(
      color ?? _colorPalette.activeColor,
    );
    if (!isInBounds(row, col)) {
      return false;
    }
    if (_cells[row * columns + col] == opaque) {
      return false;
    }

    if (!_inStroke) {
      final ChartSnapshot pre = _captureSnapshot();
      _setCellInternal(row, col, opaque);
      _pushUndoSnapshot(pre);
      _redoStack.clear();
      notifyListeners();
      return true;
    }

    _setCellInternal(row, col, opaque);
    _strokeModified = true;
    notifyListeners();
    return true;
  }

  /// Paints a continuous Bresenham grid line from `(r0, c0)` to `(r1, c1)`.
  void paintLine(int r0, int c0, int r1, int c1, {Color? color}) {
    final Color opaque = ColorUtils.forceOpaque(
      color ?? _colorPalette.activeColor,
    );
    _applyLine(r0, c0, r1, c1, opaque);
  }

  /// Erases `(row, col)` back to unpainted (`null`).
  /// Returns `true` if the cell changed.
  bool eraseCell(int row, int col) {
    if (!isInBounds(row, col)) {
      return false;
    }
    if (_cells[row * columns + col] == null) {
      return false;
    }

    if (!_inStroke) {
      final ChartSnapshot pre = _captureSnapshot();
      _setCellInternal(row, col, null);
      _pushUndoSnapshot(pre);
      _redoStack.clear();
      notifyListeners();
      return true;
    }

    _setCellInternal(row, col, null);
    _strokeModified = true;
    notifyListeners();
    return true;
  }

  /// Erases a continuous Bresenham grid line from `(r0, c0)` to `(r1, c1)`.
  void eraseLine(int r0, int c0, int r1, int c1) {
    _applyLine(r0, c0, r1, c1, null);
  }

  /// Finalizes an interactive drag stroke started via [beginStroke].
  void endStroke() {
    if (!_inStroke) {
      return;
    }
    final bool shouldCommit = _strokeModified && _pendingStrokeSnapshot != null;
    final ChartSnapshot? snapshot = _pendingStrokeSnapshot;
    _inStroke = false;
    _strokeModified = false;
    _pendingStrokeSnapshot = null;

    if (shouldCommit && snapshot != null) {
      _pushUndoSnapshot(snapshot);
      _redoStack.clear();
      notifyListeners();
    }
  }

  /// Cancels an in-progress drag stroke and reverts its tentative edits without
  /// pushing an undo step (for example when a single touch transitions to pinch).
  void cancelStroke() {
    if (!_inStroke) {
      return;
    }
    final ChartSnapshot? snapshot = _pendingStrokeSnapshot;
    final bool wasModified = _strokeModified;
    _inStroke = false;
    _strokeModified = false;
    _pendingStrokeSnapshot = null;

    if (wasModified && snapshot != null) {
      _restoreSnapshot(snapshot);
      notifyListeners();
    }
  }

  /// Flood-fills the 4-connected region matching `(row, col)` with solid opaque [color]
  /// (defaults to active palette color) using iterative breadth-first search.
  /// Returns `true` if at least one cell changed.
  bool floodFill(int row, int col, {Color? color}) {
    if (!isInBounds(row, col)) {
      return false;
    }
    final Color replacement = ColorUtils.forceOpaque(
      color ?? _colorPalette.activeColor,
    );
    if (_cells[row * columns + col] == replacement) {
      return false;
    }

    _finalizeOpenStrokeIfAny();
    final ChartSnapshot pre = _captureSnapshot();

    GridDrawingUtils.floodFill(
      startRow: row,
      startCol: col,
      rows: rows,
      columns: columns,
      cells: _cells,
      replacement: replacement,
      setCell: (int r, int c, Color colVal) => _setCellInternal(r, c, colVal),
    );

    _pushUndoSnapshot(pre);
    _redoStack.clear();
    notifyListeners();
    return true;
  }

  /// Picks the solid color at `(row, col)` if painted, making it the active color.
  Color? pickColorAt(int row, int col) {
    final Color? picked = cellAt(row, col);
    if (picked == null) {
      return null;
    }
    _colorPalette.setActiveColor(picked, saveToCustom: true);
    return _colorPalette.activeColor;
  }

  /// Clears all painted boxes in the grid (undoable).
  void clearGrid() {
    if (_paintedCount == 0) {
      return;
    }
    _finalizeOpenStrokeIfAny();
    _pushUndoSnapshot(_captureSnapshot());
    _redoStack.clear();
    _cells = List<Color?>.filled(totalBoxes, null);
    _paintedCount = 0;
    _colorCounts.clear();
    notifyListeners();
  }

  /// Applies a full generated cell grid as a single undoable edit.
  /// Returns `true` if the grid changed.
  bool applyGeneratedCells(List<Color?> nextCells) {
    if (nextCells.length != totalBoxes) {
      return false;
    }
    _finalizeOpenStrokeIfAny();
    if (GridDrawingUtils.cellsEqual(_cells, nextCells)) {
      return false;
    }
    _pushUndoSnapshot(_captureSnapshot());
    _redoStack.clear();
    _cells = List<Color?>.of(nextCells, growable: false);
    _recomputeStats();
    notifyListeners();
    return true;
  }

  /// Applies an imported or restored chart state with undo support.
  void applyImportedSnapshot({
    ChartDimensions? dimensions,
    MajorGridInterval? majorGridInterval,
    bool? showMajorNumbers,
    bool? showSingleNumbers,
    bool? showGridBorders,
    CellCountMode? cellCountMode,
    required List<({int row, int col, Color color})> cells,
    List<Color> customColors = const <Color>[],
    bool applyDimensions = true,
    bool applyGridSettings = true,
    bool importCustomPalette = true,
    bool replaceExistingCells = true,
    bool recordUndo = true,
  }) {
    _finalizeOpenStrokeIfAny();
    if (recordUndo) {
      _pushUndoSnapshot(_captureSnapshot());
    } else {
      _undoStack.clear();
    }
    _redoStack.clear();

    final ChartDimensions previousDims = _dimensions;
    final List<Color?> previousCells = _cells;
    final bool previousShowLayoutNumbers = showLayoutNumbers;

    if (applyDimensions && dimensions != null) {
      _dimensions = dimensions;
    }

    final List<Color?> nextCells = List<Color?>.filled(
      _dimensions.totalBoxes,
      null,
    );

    if (!replaceExistingCells) {
      final int copyRows = math.min(previousDims.rows, _dimensions.rows);
      final int copyCols = math.min(previousDims.columns, _dimensions.columns);
      for (int r = 0; r < copyRows; r++) {
        for (int c = 0; c < copyCols; c++) {
          nextCells[r * _dimensions.columns + c] =
              previousCells[r * previousDims.columns + c];
        }
      }
    }

    for (final ({int row, int col, Color color}) cell in cells) {
      if (cell.row >= 0 &&
          cell.row < _dimensions.rows &&
          cell.col >= 0 &&
          cell.col < _dimensions.columns) {
        nextCells[cell.row * _dimensions.columns + cell.col] = cell.color;
      }
    }

    _cells = nextCells;

    if (applyGridSettings) {
      if (majorGridInterval != null) {
        _majorGridInterval = majorGridInterval;
      }
      if (showMajorNumbers != null) {
        _showMajorNumbers = showMajorNumbers;
      }
      if (showSingleNumbers != null) {
        _showSingleNumbers = showSingleNumbers;
      }
      if (showGridBorders != null) {
        _showGridBorders = showGridBorders;
      }
      if (cellCountMode != null) {
        _cellCountMode = cellCountMode;
      }
    }

    if (importCustomPalette && customColors.isNotEmpty) {
      _colorPalette.importCustomColors(customColors);
    }

    _recomputeStats();
    _clampHoveredCell();

    final bool dimensionsChanged =
        previousDims.rows != _dimensions.rows ||
        previousDims.columns != _dimensions.columns ||
        (previousDims.actualWidthInches - _dimensions.actualWidthInches).abs() >
            1e-9 ||
        (previousDims.actualHeightInches - _dimensions.actualHeightInches)
                .abs() >
            1e-9;
    final bool layoutNumbersChanged =
        previousShowLayoutNumbers != showLayoutNumbers;
    bool viewportChanged = false;
    if ((dimensionsChanged || (layoutNumbersChanged && _isAutoFitted)) &&
        _viewportSize != null) {
      viewportChanged = _applyAutoFit(_viewportSize!);
    }
    if (viewportChanged) {
      viewportNotifier.notifyListeners();
    }
    notifyListeners();
  }

  /// Reverts the most recent grid edit or dimension change.
  void undo() {
    _finalizeOpenStrokeIfAny();
    if (_undoStack.isEmpty) {
      return;
    }
    final ChartDimensions prevDims = _dimensions;
    _redoStack.add(_captureSnapshot());
    final ChartSnapshot previous = _undoStack.removeLast();
    _restoreSnapshot(previous);
    bool viewportChanged = false;
    if (prevDims != _dimensions && _viewportSize != null) {
      viewportChanged = _applyAutoFit(_viewportSize!);
    }
    if (viewportChanged) {
      viewportNotifier.notifyListeners();
    }
    notifyListeners();
  }

  /// Re-applies the most recently undone grid edit or dimension change.
  void redo() {
    _finalizeOpenStrokeIfAny();
    if (_redoStack.isEmpty) {
      return;
    }
    final ChartDimensions prevDims = _dimensions;
    _pushUndoSnapshot(_captureSnapshot());
    final ChartSnapshot next = _redoStack.removeLast();
    _restoreSnapshot(next);
    bool viewportChanged = false;
    if (prevDims != _dimensions && _viewportSize != null) {
      viewportChanged = _applyAutoFit(_viewportSize!);
    }
    if (viewportChanged) {
      viewportNotifier.notifyListeners();
    }
    notifyListeners();
  }

  /// Sets absolute zoom level clamped to `[effectiveMinZoom, effectiveMaxZoom]`,
  /// anchored at [focalPoint] or the viewport center when [focalPoint] is omitted.
  void setZoom(double newZoom, {Offset? focalPoint}) {
    if (!newZoom.isFinite) {
      return;
    }
    final double oldZoom = _zoom;
    final double clampedZoom = newZoom
        .clamp(effectiveMinZoom, effectiveMaxZoom)
        .toDouble();
    _isAutoFitted = false;
    if ((clampedZoom - oldZoom).abs() < 1e-6) {
      return;
    }

    final Size? vp = _viewportSize;
    final bool hasExplicitFocal =
        focalPoint != null && focalPoint.dx.isFinite && focalPoint.dy.isFinite;
    final Offset? anchor = hasExplicitFocal
        ? focalPoint
        : (vp != null ? Offset(vp.width / 2, vp.height / 2) : null);

    Offset nextPan = _panOffset;
    if (anchor != null) {
      final double scaleRatio = clampedZoom / oldZoom;
      nextPan = anchor - (anchor - _panOffset) * scaleRatio;
    }

    _zoom = clampedZoom;
    _panOffset = nextPan;
    viewportNotifier.notifyListeners();
  }

  /// Multiplies current zoom by [factor], anchored around [focalPoint] or the
  /// viewport center when [focalPoint] is omitted.
  void zoomBy(double factor, {Offset? focalPoint}) {
    if (!factor.isFinite || factor <= 0) {
      return;
    }
    setZoom(_zoom * factor, focalPoint: focalPoint);
  }

  /// Sets the canvas grid top-left offset.
  void setPanOffset(Offset offset) {
    if (!offset.dx.isFinite || !offset.dy.isFinite) {
      return;
    }
    _isAutoFitted = false;
    if (offset == _panOffset) {
      return;
    }
    _panOffset = offset;
    viewportNotifier.notifyListeners();
  }

  /// Translates [panOffset] by [delta].
  void panBy(Offset delta) {
    setPanOffset(_panOffset + delta);
  }

  /// Fits and centers the full grid inside [viewportSize] (or [this.viewportSize]),
  /// scaling up to [maxAutoZoom] (or an adaptive ceiling when omitted).
  void fitToViewport([
    Size? viewportSize,
    EdgeInsets? padding,
    double? maxAutoZoom,
  ]) {
    final Size? targetSize = viewportSize ?? _viewportSize;
    if (targetSize == null || !_isValidSize(targetSize)) {
      return;
    }
    _viewportSize ??= targetSize;
    final EdgeInsets resolvedPadding =
        padding ?? _responsiveFitPadding(targetSize);
    final double resolvedMaxAutoZoom =
        maxAutoZoom ?? _adaptiveAutoFitMaxZoom(cellCeilingPixels: 240.0);
    final bool changed = _applyFitToViewport(
      targetSize,
      resolvedPadding,
      maxAutoZoom: resolvedMaxAutoZoom,
    );
    if (changed) {
      viewportNotifier.notifyListeners();
      notifyListeners();
    }
  }

  /// Scales and centers the canvas to fit [viewportSize] cleanly without
  /// capping small/fine-box charts to `1.0x` when pixels fit comfortably.
  void applyPhysicalLayoutSize([Size? viewportSize]) {
    final Size? targetSize = viewportSize ?? _viewportSize;
    if (targetSize == null || !_isValidSize(targetSize)) {
      return;
    }
    _viewportSize ??= targetSize;
    final bool changed = _applyAutoFit(targetSize);
    if (changed) {
      viewportNotifier.notifyListeners();
      notifyListeners();
    }
  }

  /// Resets view to `100%` (`1.0x`) true physical layout size centered in
  /// [viewportSize] (or [this.viewportSize]).
  void resetView([Size? viewportSize]) {
    final Size? targetSize = viewportSize ?? _viewportSize;
    final bool hasValidTarget = targetSize != null && _isValidSize(targetSize);
    if (hasValidTarget) {
      _viewportSize ??= targetSize;
    }

    _isAutoFitted = false;
    const double nextZoom = 1.0;
    final double gridWidth =
        _dimensions.actualWidthInches * MeasurementUtils.basePixelsPerInch;
    final double gridHeight =
        _dimensions.actualHeightInches * MeasurementUtils.basePixelsPerInch;
    final Offset nextPan = hasValidTarget
        ? Offset(
            (targetSize.width - gridWidth) / 2,
            (targetSize.height - gridHeight) / 2,
          )
        : Offset.zero;

    if ((_zoom - nextZoom).abs() < 1e-6 &&
        (_panOffset - nextPan).distance < 1e-6) {
      return;
    }
    _zoom = nextZoom;
    _panOffset = nextPan;
    viewportNotifier.notifyListeners();
    notifyListeners();
  }

  bool _isValidSize(Size size) {
    return size.width.isFinite &&
        size.height.isFinite &&
        size.width > 0 &&
        size.height > 0;
  }

  double _adaptiveAutoFitMaxZoom({double cellCeilingPixels = 200.0}) {
    final double unscaledCell = _unscaledCellSize;
    if (!unscaledCell.isFinite || unscaledCell <= 0) {
      return effectiveMaxZoom;
    }
    return math
        .max(1.0, cellCeilingPixels / unscaledCell)
        .clamp(effectiveMinZoom, effectiveMaxZoom);
  }

  EdgeInsets _responsiveFitPadding(Size viewportSize) {
    final double w = viewportSize.width;
    final double h = viewportSize.height;
    final double minSide = math.min(w, h);

    final double baseMargin;
    if (w < 380.0 || minSide < 280.0) {
      baseMargin = 8.0;
    } else if (w < 680.0 || minSide < 460.0) {
      baseMargin = 12.0;
    } else if (w < 1200.0) {
      baseMargin = 18.0;
    } else if (w < 1700.0) {
      baseMargin = 24.0;
    } else {
      baseMargin = 32.0;
    }

    final double leftRuler = showLayoutNumbers
        ? leftRulerWidthForRows(rows, textScale: _rulerTextScale)
        : 0.0;
    final double topRuler = showLayoutNumbers
        ? topRulerHeight(textScale: _rulerTextScale)
        : 0.0;

    final double rulerMargin = math.max(4.0, baseMargin * 0.65);
    double left = showLayoutNumbers ? leftRuler + rulerMargin : baseMargin;
    double top = showLayoutNumbers ? topRuler + rulerMargin : baseMargin;
    double right = showLayoutNumbers ? leftRuler + rulerMargin : baseMargin;
    double bottom = showLayoutNumbers ? topRuler + rulerMargin : baseMargin;

    final double maxHorizontalPad = math.max(0.0, w - 40.0);
    if (left + right > maxHorizontalPad) {
      final double scale = maxHorizontalPad / (left + right);
      left = math.min(maxHorizontalPad, math.max(leftRuler, left * scale));
      right = math.max(0.0, maxHorizontalPad - left);
    }

    final double maxVerticalPad = math.max(0.0, h - 40.0);
    if (top + bottom > maxVerticalPad) {
      final double scale = maxVerticalPad / (top + bottom);
      top = math.min(maxVerticalPad, math.max(topRuler, top * scale));
      bottom = math.max(0.0, maxVerticalPad - top);
    }

    return EdgeInsets.fromLTRB(left, top, right, bottom);
  }

  double _computeRawFitZoom(Size viewportSize, EdgeInsets padding) {
    final double availableWidth = math.max(
      24.0,
      viewportSize.width - padding.horizontal,
    );
    final double availableHeight = math.max(
      24.0,
      viewportSize.height - padding.vertical,
    );
    final double unscaledWidth =
        _dimensions.actualWidthInches * MeasurementUtils.basePixelsPerInch;
    final double unscaledHeight =
        _dimensions.actualHeightInches * MeasurementUtils.basePixelsPerInch;
    final double fitW = unscaledWidth > 0
        ? availableWidth / unscaledWidth
        : 1.0;
    final double fitH = unscaledHeight > 0
        ? availableHeight / unscaledHeight
        : 1.0;
    return math.min(fitW, fitH);
  }

  bool _gridFitsComfortablyIn(Size viewportSize) {
    final EdgeInsets pad = _responsiveFitPadding(viewportSize);
    final double availableWidth = math.max(
      24.0,
      viewportSize.width - pad.horizontal,
    );
    final double availableHeight = math.max(
      24.0,
      viewportSize.height - pad.vertical,
    );
    final double gridWidth = columns * cellPixelSize;
    final double gridHeight = rows * cellPixelSize;
    return gridWidth <= availableWidth + 1.0 &&
        gridHeight <= availableHeight + 1.0;
  }

  bool _applyAutoFit(Size viewportSize) {
    return _applyFitToViewport(
      viewportSize,
      _responsiveFitPadding(viewportSize),
      maxAutoZoom: _adaptiveAutoFitMaxZoom(),
    );
  }

  bool _applyFitToViewport(
    Size viewportSize,
    EdgeInsets padding, {
    double? maxAutoZoom,
  }) {
    final double availableWidth = math.max(
      24.0,
      viewportSize.width - padding.horizontal,
    );
    final double availableHeight = math.max(
      24.0,
      viewportSize.height - padding.vertical,
    );

    final double unscaledWidth =
        _dimensions.actualWidthInches * MeasurementUtils.basePixelsPerInch;
    final double unscaledHeight =
        _dimensions.actualHeightInches * MeasurementUtils.basePixelsPerInch;
    final double rawFit = _computeRawFitZoom(viewportSize, padding);
    final double minAllowed = effectiveMinZoom;
    final double maxAllowed = effectiveMaxZoom;
    final double effectiveMax = math.max(
      minAllowed,
      math.min(maxAllowed, maxAutoZoom ?? maxAllowed),
    );
    final double targetZoom = rawFit.clamp(minAllowed, effectiveMax).toDouble();

    final double fittedWidth = unscaledWidth * targetZoom;
    final double fittedHeight = unscaledHeight * targetZoom;
    final Offset nextPan = Offset(
      padding.left + (availableWidth - fittedWidth) / 2,
      padding.top + (availableHeight - fittedHeight) / 2,
    );

    _isAutoFitted = true;
    final bool changed =
        (targetZoom - _zoom).abs() > 1e-6 ||
        (nextPan - _panOffset).distance > 1e-4;
    _zoom = targetZoom;
    _panOffset = nextPan;
    return changed;
  }

  void _applyLine(int r0, int c0, int r1, int c1, Color? targetColor) {
    final ChartSnapshot? pre = _inStroke ? null : _captureSnapshot();
    final bool changed = GridDrawingUtils.applyBresenhamLine(
      r0: r0,
      c0: c0,
      r1: r1,
      c1: c1,
      rows: rows,
      columns: columns,
      visitCell: (int r, int c) => _setCellInternal(r, c, targetColor),
    );

    if (!changed) {
      return;
    }

    if (_inStroke) {
      _strokeModified = true;
    } else if (pre != null) {
      _pushUndoSnapshot(pre);
      _redoStack.clear();
    }
    notifyListeners();
  }

  bool _setCellInternal(int row, int col, Color? newColor) {
    if (!isInBounds(row, col)) {
      return false;
    }
    final int index = row * columns + col;
    final Color? oldColor = _cells[index];
    if (oldColor == newColor) {
      return false;
    }

    _cells[index] = newColor;
    if (oldColor != null) {
      _paintedCount--;
      final int remaining = (_colorCounts[oldColor] ?? 1) - 1;
      if (remaining <= 0) {
        _colorCounts.remove(oldColor);
      } else {
        _colorCounts[oldColor] = remaining;
      }
    }
    if (newColor != null) {
      _paintedCount++;
      _colorCounts[newColor] = (_colorCounts[newColor] ?? 0) + 1;
    }
    return true;
  }

  ChartSnapshot _captureSnapshot() {
    return ChartSnapshot(
      dimensions: _dimensions,
      cells: List<Color?>.of(_cells, growable: false),
    );
  }

  void _restoreSnapshot(ChartSnapshot snapshot) {
    _dimensions = snapshot.dimensions;
    _cells = List<Color?>.of(snapshot.cells, growable: false);
    _recomputeStats();
    _clampHoveredCell();
  }

  void _pushUndoSnapshot(ChartSnapshot snapshot) {
    final int cellCount = math.max(1, totalBoxes);
    final int effectiveMaxHistory = cellCount > 250000
        ? math.max(5, math.min(maxHistory, 12500000 ~/ cellCount))
        : maxHistory;
    _undoStack.add(snapshot);
    while (_undoStack.length > effectiveMaxHistory) {
      _undoStack.removeAt(0);
    }
  }

  void _finalizeOpenStrokeIfAny() {
    if (_inStroke) {
      endStroke();
    }
  }

  void _recomputeStats() {
    _paintedCount = 0;
    _colorCounts.clear();
    for (final Color? cell in _cells) {
      if (cell != null) {
        _paintedCount++;
        _colorCounts[cell] = (_colorCounts[cell] ?? 0) + 1;
      }
    }
  }

  void _clampHoveredCell() {
    final GridCoord? current = hoveredCellNotifier.value;
    if (current != null && !isInBounds(current.row, current.col)) {
      hoveredCellNotifier.value = null;
    }
  }

  @override
  void dispose() {
    hoveredCellNotifier.dispose();
    viewportNotifier.dispose();
    super.dispose();
  }
}
