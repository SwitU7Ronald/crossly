import 'dart:collection';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/chart_models.dart';
import '../models/random_pattern_config.dart';
import '../utils/chart_export_service.dart';
import '../utils/chart_file_service.dart';
import '../utils/random_pattern_generator.dart';

class _ChartSnapshot {
  const _ChartSnapshot({required this.dimensions, required this.cells});

  final ChartDimensions dimensions;
  final List<Color?> cells;

  _ChartSnapshot withUnit(MeasurementUnit target) {
    if (dimensions.unit == target) {
      return this;
    }
    return _ChartSnapshot(
      dimensions: dimensions.convertedTo(target),
      cells: cells,
    );
  }
}

/// Central reactive state controller for Crossly charts.
class ChartController extends ChangeNotifier {
  ChartController({
    ChartDimensions? initialDimensions,
    Color? initialColor,
    MajorGridInterval initialMajorGridInterval = MajorGridInterval.none,
  }) : _dimensions = initialDimensions ?? const ChartDimensions(),
       _activeColor = ChartPalette.forceOpaque(
         initialColor ?? const Color(0xFF334E68),
       ),
       _majorGridInterval = initialMajorGridInterval {
    _cells = List<Color?>.filled(_dimensions.totalBoxes, null);
  }

  /// Maximum undo/redo history entries retained in memory.
  static const int maxHistory = 50;

  /// Maximum number of recent/custom solid swatches kept.
  static const int maxCustomColors = 16;

  /// Minimum interactive canvas zoom multiplier (5%).
  static const double minZoom = 0.05;

  /// Maximum interactive canvas zoom multiplier (1600%).
  static const double maxZoom = 16.0;

  ChartDimensions _dimensions;
  late List<Color?> _cells;
  Color _activeColor;
  ChartTool _activeTool = ChartTool.paint;
  MajorGridInterval _majorGridInterval;
  bool _showMajorNumbers = true;
  bool _showSingleNumbers = false;
  bool _showGridBorders = true;

  double _zoom = 1.0;
  Offset _panOffset = Offset.zero;
  Size? _viewportSize;

  /// Granular notifier for the currently hovered cell so hover updates
  /// do not trigger full-grid repaints or unrelated panel rebuilds.
  final ValueNotifier<GridCoord?> hoveredCellNotifier = ValueNotifier<GridCoord?>(
    null,
  );

  /// Granular notifier for pan/zoom viewport changes so pan/zoom gestures
  /// do not rebuild unrelated panels.
  final ChangeNotifier viewportNotifier = ChangeNotifier();

  final List<Color> _customColors = <Color>[];
  final List<_ChartSnapshot> _undoStack = <_ChartSnapshot>[];
  final List<_ChartSnapshot> _redoStack = <_ChartSnapshot>[];

  int _paintedCount = 0;
  final Map<Color, int> _colorCounts = <Color, int>{};

  bool _inStroke = false;
  bool _strokeModified = false;
  _ChartSnapshot? _pendingStrokeSnapshot;

  static final math.Random _seedRng = math.Random();

  static int _nextRandomSeed([int? avoidSeed]) {
    const int span =
        RandomPatternConfig.maxSeed - RandomPatternConfig.minSeed + 1;
    int candidate = RandomPatternConfig.minSeed + _seedRng.nextInt(span);
    if (avoidSeed != null && candidate == avoidSeed && span > 1) {
      candidate =
          RandomPatternConfig.minSeed +
          ((candidate - RandomPatternConfig.minSeed + 1) % span);
    }
    return candidate;
  }

  // Persistent procedural Random Pattern Generator configuration.
  RandomPatternConfig _randomPatternConfig = RandomPatternConfig.defaults(
    seed: _nextRandomSeed(),
  );

  /// Active procedural Random Pattern Generator configuration.
  RandomPatternConfig get randomPatternConfig => _randomPatternConfig;

  RandomPatternConfig _normalizeRandomPatternConfig(
    RandomPatternConfig config,
  ) {
    final RandomPatternConfig clamped = config.clamped();
    final List<Color> uniqueCustom = RandomPatternGenerator.deduplicateOpaque(
      clamped.customColors,
    );
    return uniqueCustom.length == clamped.customColors.length
        ? clamped
        : clamped.copyWith(customColors: uniqueCustom);
  }

  /// Replaces the active random pattern configuration (clamped to valid bounds).
  void setRandomPatternConfig(RandomPatternConfig config) {
    final RandomPatternConfig next = _normalizeRandomPatternConfig(config);
    if (_randomPatternConfig == next) {
      return;
    }
    _randomPatternConfig = next;
    notifyListeners();
  }

  /// Updates selected fields of [randomPatternConfig] and notifies listeners if changed.
  void updateRandomPatternConfig({
    RandomPatternAlgorithm? algorithm,
    PatternSymmetry? symmetry,
    PatternBorderStyle? borderStyle,
    int? borderThickness,
    PatternComplexity? complexity,
    PatternGroundMode? groundMode,
    int? tileWidth,
    int? tileHeight,
    bool? linkTileDimensions,
    bool? halfDropOffset,
    double? density,
    RandomPatternPaletteMode? paletteMode,
    int? colorCount,
    List<Color>? customColors,
    bool? fillEmptyOnly,
    int? seed,
    bool? lockSeed,
  }) {
    setRandomPatternConfig(
      _randomPatternConfig.copyWith(
        algorithm: algorithm,
        symmetry: symmetry,
        borderStyle: borderStyle,
        borderThickness: borderThickness,
        complexity: complexity,
        groundMode: groundMode,
        tileWidth: tileWidth,
        tileHeight: tileHeight,
        linkTileDimensions: linkTileDimensions,
        halfDropOffset: halfDropOffset,
        density: density,
        paletteMode: paletteMode,
        colorCount: colorCount,
        customColors: customColors,
        fillEmptyOnly: fillEmptyOnly,
        seed: seed,
        lockSeed: lockSeed,
      ),
    );
  }

  /// Toggles an opaque solid [color] in custom pattern colors and switches to custom palette mode.
  void toggleRandomPatternColor(Color color) {
    final Color opaque = ChartPalette.forceOpaque(color);
    final List<Color> next = List<Color>.of(
      RandomPatternGenerator.deduplicateOpaque(
        _randomPatternConfig.customColors,
      ),
    );
    final int existingIndex = next.indexWhere(
      (Color c) => c.toARGB32() == opaque.toARGB32(),
    );
    if (existingIndex >= 0) {
      next.removeAt(existingIndex);
    } else {
      next.add(opaque);
    }
    setRandomPatternConfig(
      _randomPatternConfig.copyWith(
        customColors: next,
        paletteMode: RandomPatternPaletteMode.custom,
      ),
    );
  }

  /// Replaces custom pattern colors with deduplicated opaque [colors] and switches to custom mode.
  void setRandomPatternCustomColors(List<Color> colors) {
    setRandomPatternConfig(
      _randomPatternConfig.copyWith(
        customColors: colors,
        paletteMode: RandomPatternPaletteMode.custom,
      ),
    );
  }

  /// Clears all custom pattern colors from [randomPatternConfig].
  void clearRandomPatternCustomColors() {
    if (_randomPatternConfig.customColors.isEmpty) {
      return;
    }
    setRandomPatternConfig(
      _randomPatternConfig.copyWith(customColors: const <Color>[]),
    );
  }

  /// Generates a fresh random seed in `[0, 999999]`, stores it on [randomPatternConfig],
  /// notifies listeners, and returns the new seed.
  int randomizePatternSeed() {
    final int nextSeed = _nextRandomSeed(_randomPatternConfig.seed);
    setRandomPatternConfig(_randomPatternConfig.copyWith(seed: nextSeed));
    return nextSeed;
  }

  /// Resets [randomPatternConfig] back to defaults with a fresh random seed.
  void resetRandomPatternConfig() {
    setRandomPatternConfig(
      RandomPatternConfig.defaults(seed: _nextRandomSeed()),
    );
  }

  /// Resolves the active opaque color palette for [config] (defaults to [randomPatternConfig]).
  List<Color> resolveRandomPatternPalette([RandomPatternConfig? config]) {
    final RandomPatternConfig effective = config == null
        ? _randomPatternConfig
        : _normalizeRandomPatternConfig(config);
    return RandomPatternGenerator.resolvePalette(
      config: effective,
      chartColors: _colorCounts.keys,
    );
  }

  /// Resets view options (grid numbers, borders, major counting lines) to defaults.
  void resetViewOptions() {
    _showMajorNumbers = true;
    _showSingleNumbers = false;
    _showGridBorders = true;
    _majorGridInterval = MajorGridInterval.none;
    notifyListeners();
  }

  // Persistent Export dialog configuration.
  ExportFormat _exportFormat = ExportFormat.pdf;
  String _exportFileName = const ExportSettings().fileName;

  ExportFormat get exportFormat => _exportFormat;
  String get exportFileName => _exportFileName;

  void setExportFormat(ExportFormat format) {
    if (_exportFormat == format) return;
    _exportFormat = format;
    notifyListeners();
  }

  void setExportFileName(String fileName) {
    if (_exportFileName == fileName) return;
    _exportFileName = fileName;
    notifyListeners();
  }

  void resetExportOptions() {
    _exportFormat = ExportFormat.pdf;
    _exportFileName = const ExportSettings().fileName;
    notifyListeners();
  }

  /// Active physical dimensions, measurement unit, and derived row/column counts.
  ChartDimensions get dimensions => _dimensions;

  /// Active measurement unit (`in` or `cm`).
  MeasurementUnit get unit => _dimensions.unit;

  /// Number of vertical grid rows.
  int get rows => _dimensions.rows;

  /// Number of horizontal grid columns.
  int get columns => _dimensions.columns;

  /// Total boxes in the chart (`rows * columns`).
  int get totalBoxes => _dimensions.totalBoxes;

  /// Read-only view of all grid cells in row-major order (`row * columns + col`).
  /// Every non-null color strictly has full opacity (`alpha == 0xFF`).
  List<Color?> get cells => UnmodifiableListView<Color?>(_cells);

  /// Direct backing list for high-frequency canvas painting without allocating
  /// an [UnmodifiableListView] wrapper on every frame.
  List<Color?> get rawCells => _cells;

  /// Currently selected solid opaque color (`alpha == 0xFF`).
  Color get activeColor => _activeColor;

  /// Currently active studio tool.
  ChartTool get activeTool => _activeTool;

  /// Interval for major counting grid lines (`5`, `10`, or `0` for off).
  MajorGridInterval get majorGridInterval => _majorGridInterval;

  /// Whether major (every 5/10) row and column numbers are shown on the canvas rulers.
  bool get showMajorNumbers => _showMajorNumbers;

  /// Whether individual (every single cell) row and column numbers are shown on the canvas rulers.
  bool get showSingleNumbers => _showSingleNumbers;

  /// Whether any row and column layout numbers are shown on the canvas rulers.
  bool get showLayoutNumbers => _showMajorNumbers || _showSingleNumbers;

  /// Whether individual grid box borders (minor grid lines) are drawn.
  bool get showGridBorders => _showGridBorders;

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

  /// Current canvas zoom multiplier clamped to `[minZoom, maxZoom]`.
  double get zoom => _zoom;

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

  /// Recent/custom solid opaque swatches selected outside or added by the user.
  List<Color> get customColors => UnmodifiableListView<Color>(_customColors);

  /// Number of painted boxes currently on the chart.
  int get paintedCount => _paintedCount;

  /// Percentage of boxes painted (`0.0`..`100.0`).
  double get paintedPercentage =>
      totalBoxes == 0 ? 0.0 : (_paintedCount / totalBoxes) * 100.0;

  /// Count of boxes painted per distinct solid opaque color.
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

  /// Updates the known inner grid viewport [size] and keeps centered/fitted views
  /// smoothly centered on resize without firing redundant notifications.
  void setViewportSize(Size size) {
    if (!_isValidSize(size)) {
      return;
    }
    if (_viewportSize == size) {
      return;
    }
    final Size? oldSize = _viewportSize;
    _viewportSize = size;
    if (oldSize == null) {
      return;
    }

    final double gridWidth = columns * cellPixelSize;
    final double gridHeight = rows * cellPixelSize;
    final bool fitsX = gridWidth <= size.width + 1e-3;
    final bool fitsY = gridHeight <= size.height + 1e-3;
    final bool wasCenteredX =
        (_panOffset.dx - (oldSize.width - gridWidth) / 2).abs() < 2.0;
    final bool wasCenteredY =
        (_panOffset.dy - (oldSize.height - gridHeight) / 2).abs() < 2.0;

    double nextDx = _panOffset.dx;
    double nextDy = _panOffset.dy;

    if (fitsX || wasCenteredX) {
      nextDx = (size.width - gridWidth) / 2;
    } else {
      nextDx += (size.width - oldSize.width) / 2;
      nextDx = nextDx.clamp(size.width - gridWidth, 0.0);
    }

    if (fitsY || wasCenteredY) {
      nextDy = (size.height - gridHeight) / 2;
    } else {
      nextDy += (size.height - oldSize.height) / 2;
      nextDy = nextDy.clamp(size.height - gridHeight, 0.0);
    }

    final Offset nextPan = Offset(nextDx, nextDy);
    if ((nextPan - _panOffset).distance > 1e-4) {
      _panOffset = nextPan;
      viewportNotifier.notifyListeners();
    }
  }

  /// Centers the current scaled grid inside [viewportSize] (or [this.viewportSize]).
  void centerInViewport([Size? viewportSize]) {
    final Size? targetSize = viewportSize ?? _viewportSize;
    if (targetSize == null || !_isValidSize(targetSize)) {
      return;
    }
    _viewportSize ??= targetSize;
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
      final int copyRows = math.min(oldRows, newRows);
      final int copyCols = math.min(oldCols, newCols);
      for (int r = 0; r < copyRows; r++) {
        final int oldRowOffset = r * oldCols;
        final int newRowOffset = r * newCols;
        for (int c = 0; c < copyCols; c++) {
          nextCells[newRowOffset + c] = _cells[oldRowOffset + c];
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
    if (layoutChanged && _viewportSize != null) {
      _applyFitToViewport(
        _viewportSize!,
        const EdgeInsets.all(24),
        maxAutoZoom: 1.0,
      );
    }
    notifyListeners();
  }

  /// Switches chart orientation, swapping width & height if needed to enforce
  /// Portrait (`W <= H`) or Landscape (`W >= H`), cleanly rotating painted cells 90 degrees,
  /// and updating the canvas layout proportionally.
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
    if ((oldRows != newRows || oldCols != newCols) && _viewportSize != null) {
      _applyFitToViewport(
        _viewportSize!,
        const EdgeInsets.all(24),
        maxAutoZoom: 1.0,
      );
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

  /// Sets the active solid color, strictly forcing full opacity (`alpha == 0xFF`).
  /// When [saveToCustom] is true and the color is not already in [ChartPalette.colors],
  /// it is also recorded at the front of [customColors].
  void setActiveColor(Color color, {bool saveToCustom = false}) {
    final Color opaque = ChartPalette.forceOpaque(color);
    bool changed = _activeColor != opaque;
    _activeColor = opaque;
    if (saveToCustom && !ChartPalette.containsColor(opaque)) {
      if (_recordCustomColor(opaque)) {
        changed = true;
      }
    }
    if (changed) {
      notifyListeners();
    }
  }

  /// Adds a solid opaque color to [customColors] without duplicates.
  void addCustomColor(Color color) {
    final Color opaque = ChartPalette.forceOpaque(color);
    if (_recordCustomColor(opaque)) {
      notifyListeners();
    }
  }

  /// Sets the counting interval for bold major grid lines (`5`, `10`, or `Off`).
  void setMajorGridInterval(MajorGridInterval interval) {
    if (_majorGridInterval == interval) {
      return;
    }
    _majorGridInterval = interval;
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

  /// Paints `(row, col)` with [color] (defaults to [activeColor]), forced to `alpha == 0xFF`.
  /// Returns `true` if the cell color changed.
  bool paintCell(int row, int col, {Color? color}) {
    final Color opaque = ChartPalette.forceOpaque(color ?? _activeColor);
    if (!isInBounds(row, col)) {
      return false;
    }
    if (_cells[row * columns + col] == opaque) {
      return false;
    }

    if (!_inStroke) {
      final _ChartSnapshot pre = _captureSnapshot();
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
    final Color opaque = ChartPalette.forceOpaque(color ?? _activeColor);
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
      final _ChartSnapshot pre = _captureSnapshot();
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
    final _ChartSnapshot? snapshot = _pendingStrokeSnapshot;
    _inStroke = false;
    _strokeModified = false;
    _pendingStrokeSnapshot = null;

    if (shouldCommit && snapshot != null) {
      _pushUndoSnapshot(snapshot);
      _redoStack.clear();
      notifyListeners();
    }
  }

  /// Flood-fills the 4-connected region matching `(row, col)` with solid opaque [color]
  /// (defaults to [activeColor]) using iterative breadth-first search.
  /// Returns `true` if at least one cell changed.
  bool floodFill(int row, int col, {Color? color}) {
    if (!isInBounds(row, col)) {
      return false;
    }
    final Color replacement = ChartPalette.forceOpaque(color ?? _activeColor);
    final int cols = columns;
    final int rowCount = rows;
    final Color? target = _cells[row * cols + col];
    if (target == replacement) {
      return false;
    }

    _finalizeOpenStrokeIfAny();
    final _ChartSnapshot pre = _captureSnapshot();

    final ListQueue<int> queue = ListQueue<int>();
    final int startIndex = row * cols + col;
    _setCellInternal(row, col, replacement);
    queue.addLast(startIndex);

    while (queue.isNotEmpty) {
      final int idx = queue.removeFirst();
      final int r = idx ~/ cols;
      final int c = idx % cols;

      if (r > 0) {
        final int up = idx - cols;
        if (_cells[up] == target) {
          _setCellInternal(r - 1, c, replacement);
          queue.addLast(up);
        }
      }
      if (r + 1 < rowCount) {
        final int down = idx + cols;
        if (_cells[down] == target) {
          _setCellInternal(r + 1, c, replacement);
          queue.addLast(down);
        }
      }
      if (c > 0) {
        final int left = idx - 1;
        if (_cells[left] == target) {
          _setCellInternal(r, c - 1, replacement);
          queue.addLast(left);
        }
      }
      if (c + 1 < cols) {
        final int right = idx + 1;
        if (_cells[right] == target) {
          _setCellInternal(r, c + 1, replacement);
          queue.addLast(right);
        }
      }
    }

    _pushUndoSnapshot(pre);
    _redoStack.clear();
    notifyListeners();
    return true;
  }

  /// Picks the solid color at `(row, col)` if painted, making it [activeColor].
  /// Returns the picked color, or `null` if the cell is unpainted or out of bounds.
  Color? pickColorAt(int row, int col) {
    final Color? picked = cellAt(row, col);
    if (picked == null) {
      return null;
    }
    setActiveColor(picked, saveToCustom: true);
    return _activeColor;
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

  /// Generates a deterministic procedural stitch or weave pattern on the chart (undoable).
  ///
  /// When [config] is provided it is clamped and stored before generation. When
  /// `lockSeed` is `false`, a fresh seed is rolled and saved onto [randomPatternConfig]
  /// prior to generation so the displayed seed matches the generated chart.
  void generateRandomPattern({RandomPatternConfig? config}) {
    if (totalBoxes <= 0) {
      return;
    }
    _finalizeOpenStrokeIfAny();

    RandomPatternConfig effective = _normalizeRandomPatternConfig(
      config ?? _randomPatternConfig,
    );
    if (!effective.lockSeed) {
      effective = effective.copyWith(
        seed: _nextRandomSeed(effective.seed),
      );
    }

    final bool configChanged = _randomPatternConfig != effective;
    _randomPatternConfig = effective;

    final List<Color> palette = resolveRandomPatternPalette(effective);
    final List<Color?> nextCells = RandomPatternGenerator.generate(
      rows: _dimensions.rows,
      columns: _dimensions.columns,
      config: effective,
      palette: palette,
      existingCells: effective.fillEmptyOnly ? _cells : null,
    );
    if (nextCells.length != totalBoxes) {
      if (configChanged) {
        notifyListeners();
      }
      return;
    }

    final bool cellsChanged = !_cellsEqual(_cells, nextCells);
    if (cellsChanged) {
      _pushUndoSnapshot(_captureSnapshot());
      _redoStack.clear();
      _cells = nextCells;
      _recomputeStats();
    }

    if (cellsChanged || configChanged) {
      notifyListeners();
    }
  }

  /// Reverts the most recent grid edit or dimension change.
  void undo() {
    _finalizeOpenStrokeIfAny();
    if (_undoStack.isEmpty) {
      return;
    }
    final ChartDimensions prevDims = _dimensions;
    _redoStack.add(_captureSnapshot());
    final _ChartSnapshot previous = _undoStack.removeLast();
    _restoreSnapshot(previous);
    if (prevDims != _dimensions && _viewportSize != null) {
      _applyFitToViewport(
        _viewportSize!,
        const EdgeInsets.all(24),
        maxAutoZoom: 1.0,
      );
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
    final _ChartSnapshot next = _redoStack.removeLast();
    _restoreSnapshot(next);
    if (prevDims != _dimensions && _viewportSize != null) {
      _applyFitToViewport(
        _viewportSize!,
        const EdgeInsets.all(24),
        maxAutoZoom: 1.0,
      );
    }
    notifyListeners();
  }

  /// Sets absolute zoom level clamped to `[minZoom, maxZoom]`, anchored at
  /// [focalPoint] or the viewport center when [focalPoint] is omitted.
  void setZoom(double newZoom, {Offset? focalPoint}) {
    if (!newZoom.isFinite) {
      return;
    }
    final double oldZoom = _zoom;
    final double clampedZoom = newZoom.clamp(minZoom, maxZoom).toDouble();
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
    if (!offset.dx.isFinite || !offset.dy.isFinite || offset == _panOffset) {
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
  /// scaling up to [maxAutoZoom] (defaults to [maxZoom]).
  void fitToViewport([
    Size? viewportSize,
    EdgeInsets padding = const EdgeInsets.all(24),
    double maxAutoZoom = maxZoom,
  ]) {
    final Size? targetSize = viewportSize ?? _viewportSize;
    if (targetSize == null || !_isValidSize(targetSize)) {
      return;
    }
    _viewportSize ??= targetSize;
    _applyFitToViewport(targetSize, padding, maxAutoZoom: maxAutoZoom);
    notifyListeners();
  }

  /// Renders the canvas at true `100%` (`1.0x`) physical layout size when it fits inside
  /// [viewportSize], or scales down (`< 1.0x`) to fit cleanly when larger than the viewport.
  void applyPhysicalLayoutSize([Size? viewportSize]) {
    final Size? targetSize = viewportSize ?? _viewportSize;
    if (targetSize == null || !_isValidSize(targetSize)) {
      return;
    }
    _viewportSize ??= targetSize;
    _applyFitToViewport(targetSize, const EdgeInsets.all(24), maxAutoZoom: 1.0);
    notifyListeners();
  }

  /// Resets view to `100%` (`1.0x`) true physical layout size centered in
  /// [viewportSize] (or [this.viewportSize]).
  void resetView([Size? viewportSize]) {
    final Size? targetSize = viewportSize ?? _viewportSize;
    final bool hasValidTarget = targetSize != null && _isValidSize(targetSize);
    if (hasValidTarget) {
      _viewportSize ??= targetSize;
    }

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
    notifyListeners();
  }

  bool _isValidSize(Size size) {
    return size.width.isFinite &&
        size.height.isFinite &&
        size.width > 0 &&
        size.height > 0;
  }

  void _applyFitToViewport(
    Size viewportSize,
    EdgeInsets padding, {
    double maxAutoZoom = maxZoom,
  }) {
    final double availableWidth = math.max(
      40.0,
      viewportSize.width - padding.horizontal,
    );
    final double availableHeight = math.max(
      40.0,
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
    final double effectiveMax = math.max(
      minZoom,
      math.min(maxZoom, maxAutoZoom),
    );
    final double targetZoom = math.min(fitW, fitH).clamp(minZoom, effectiveMax);

    final double fittedWidth = unscaledWidth * targetZoom;
    final double fittedHeight = unscaledHeight * targetZoom;

    _zoom = targetZoom;
    _panOffset = Offset(
      padding.left + (availableWidth - fittedWidth) / 2,
      padding.top + (availableHeight - fittedHeight) / 2,
    );
  }

  void _applyLine(int r0, int c0, int r1, int c1, Color? targetColor) {
    // Early-out if both endpoints lie outside the same side of the grid.
    if ((r0 < 0 && r1 < 0) ||
        (r0 >= rows && r1 >= rows) ||
        (c0 < 0 && c1 < 0) ||
        (c0 >= columns && c1 >= columns)) {
      return;
    }

    // Canonicalize endpoint order so A->B and B->A visit identical grid boxes on midpoint ties.
    int x0 = c0;
    int y0 = r0;
    int x1 = c1;
    int y1 = r1;
    if (y0 > y1 || (y0 == y1 && x0 > x1)) {
      x0 = c1;
      y0 = r1;
      x1 = c0;
      y1 = r0;
    }

    final _ChartSnapshot? pre = _inStroke ? null : _captureSnapshot();

    final int dx = (x1 - x0).abs();
    final int sx = x0 < x1 ? 1 : -1;
    final int dy = -(y1 - y0).abs();
    final int sy = y0 < y1 ? 1 : -1;
    int err = dx + dy;

    bool changed = false;
    int steps = 0;
    final int maxSteps = math.max(4096, dx + (-dy) + 2);

    while (steps++ < maxSteps) {
      if (_setCellInternal(y0, x0, targetColor)) {
        changed = true;
      }
      if (x0 == x1 && y0 == y1) {
        break;
      }
      final int e2 = 2 * err;
      if (e2 >= dy) {
        if (x0 == x1) {
          break;
        }
        err += dy;
        x0 += sx;
      }
      if (e2 <= dx) {
        if (y0 == y1) {
          break;
        }
        err += dx;
        y0 += sy;
      }
    }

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

  bool _recordCustomColor(Color opaque) {
    if (_customColors.isNotEmpty && _customColors.first == opaque) {
      return false;
    }
    _customColors.remove(opaque);
    _customColors.insert(0, opaque);
    if (_customColors.length > maxCustomColors) {
      _customColors.removeLast();
    }
    return true;
  }

  /// Applies an imported [ImportedChartData] according to [settings],
  /// preserving undo history so the user can revert the import if needed.
  void applyImportedChart(ImportedChartData data, ImportSettings settings) {
    _finalizeOpenStrokeIfAny();
    _pushUndoSnapshot(_captureSnapshot());
    _redoStack.clear();

    final ChartDimensions previousDims = _dimensions;
    final List<Color?> previousCells = _cells;

    if (settings.applyDimensions && data.dimensions != null) {
      _dimensions = data.dimensions!;
    }

    final List<Color?> nextCells = List<Color?>.filled(
      _dimensions.totalBoxes,
      null,
    );

    if (!settings.replaceExistingCells) {
      final int copyRows = math.min(previousDims.rows, _dimensions.rows);
      final int copyCols = math.min(previousDims.columns, _dimensions.columns);
      for (int r = 0; r < copyRows; r++) {
        for (int c = 0; c < copyCols; c++) {
          nextCells[r * _dimensions.columns + c] =
              previousCells[r * previousDims.columns + c];
        }
      }
    }

    for (final ImportedCell cell in data.cells) {
      if (cell.row >= 0 &&
          cell.row < _dimensions.rows &&
          cell.col >= 0 &&
          cell.col < _dimensions.columns) {
        nextCells[cell.row * _dimensions.columns + cell.col] = cell.color;
      }
    }

    _cells = nextCells;

    if (settings.applyGridSettings && data.majorGridInterval != null) {
      _majorGridInterval = data.majorGridInterval!;
    }

    if (settings.importCustomPalette && data.customColors.isNotEmpty) {
      for (final Color color in data.customColors) {
        final Color opaque = ChartPalette.forceOpaque(color);
        if (!_customColors.contains(opaque)) {
          _customColors.add(opaque);
          if (_customColors.length > maxCustomColors) {
            _customColors.removeAt(0);
          }
        }
      }
    }

    _recomputeStats();
    _clampHoveredCell();
    notifyListeners();
  }

  _ChartSnapshot _captureSnapshot() {
    return _ChartSnapshot(
      dimensions: _dimensions,
      cells: List<Color?>.of(_cells, growable: false),
    );
  }

  void _restoreSnapshot(_ChartSnapshot snapshot) {
    _dimensions = snapshot.dimensions;
    _cells = List<Color?>.of(snapshot.cells, growable: false);
    _recomputeStats();
    _clampHoveredCell();
  }

  void _pushUndoSnapshot(_ChartSnapshot snapshot) {
    _undoStack.add(snapshot);
    if (_undoStack.length > maxHistory) {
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

  static bool _cellsEqual(List<Color?> a, List<Color?> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i]?.toARGB32() != b[i]?.toARGB32()) {
        return false;
      }
    }
    return true;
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
