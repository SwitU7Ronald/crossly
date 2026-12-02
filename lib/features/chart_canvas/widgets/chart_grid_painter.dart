import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/color_utils.dart';
import '../models/cell_count_mode.dart';
import '../models/grid_coord.dart';
import '../models/major_grid_interval.dart';
import '../repositories/chart_canvas_repository.dart';
import '../utils/grid_drawing_utils.dart';

/// Shared ruler layout dimensions used by both [ChartGridPainter] and hit-testing.
abstract final class ChartRulerMetrics {
  static const double topRulerHeight = 20.0;

  /// Clamps accessibility text scaling for coordinate rulers so labels stay
  /// crisp and legible without crowding the canvas.
  static double clampTextScale(TextScaler scaler) {
    final double scaled = scaler.scale(10.0) / 10.0;
    if (!scaled.isFinite) {
      return 1.0;
    }
    return scaled.clamp(0.9, 1.45).toDouble();
  }

  /// Dynamic top ruler strip height accounting for [textScale].
  static double topStripHeight({double textScale = 1.0}) {
    return ChartCanvasRepository.topRulerHeight(textScale: textScale);
  }

  /// Left row-ruler strip width sized for [rows] digits and [textScale].
  static double leftStripWidthForRows(int rows, {double textScale = 1.0}) {
    return ChartCanvasRepository.leftRulerWidthForRows(
      rows,
      textScale: textScale,
    );
  }
}

class _RulerLabelCache {
  static const int _maxEntries = 1800;
  static final Map<(int, int, int, int), TextPainter> _cache =
      <(int, int, int, int), TextPainter>{};

  static TextPainter getPainter(
    int number, {
    bool active = false,
    bool major = false,
    ColorScheme? colorScheme,
    double textScale = 1.0,
  }) {
    final Color color = active
        ? (colorScheme?.onPrimaryContainer ?? AppTheme.slateInk)
        : (colorScheme?.onSurfaceVariant ?? AppTheme.slateMuted);
    final FontWeight fontWeight = major
        ? FontWeight.w800
        : (active ? FontWeight.w700 : FontWeight.w500);
    final int fontSizeTenths = (9.5 * textScale.clamp(0.9, 1.45) * 10).round();
    final (int, int, int, int) cacheKey = (
      number,
      color.toARGB32(),
      fontWeight.value,
      fontSizeTenths,
    );

    final TextPainter? existing = _cache[cacheKey];
    if (existing != null) {
      return existing;
    }
    if (_cache.length >= _maxEntries) {
      _cache.clear();
    }
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: '$number',
        style: AppTheme.tabularStyle(
          fontSize: fontSizeTenths / 10.0,
          fontWeight: fontWeight,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    _cache[cacheKey] = tp;
    return tp;
  }
}

class _CellCountLabelCache {
  static const int _maxEntries = 2400;
  static final Map<(int, int, int), TextPainter> _cache =
      <(int, int, int), TextPainter>{};

  static TextPainter getPainter({
    required int count,
    required Color textColor,
    required double fontSize,
  }) {
    final int sizeTenths = (fontSize * 10).round();
    final (int, int, int) cacheKey = (count, textColor.toARGB32(), sizeTenths);
    final TextPainter? existing = _cache[cacheKey];
    if (existing != null) {
      return existing;
    }
    if (_cache.length >= _maxEntries) {
      _cache.clear();
    }
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: '$count',
        style: AppTheme.tabularStyle(
          fontSize: sizeTenths / 10.0,
          fontWeight: FontWeight.w700,
          color: textColor,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    _cache[cacheKey] = tp;
    return tp;
  }
}

/// High-performance `CustomPainter` that draws the visible grid cells,
/// minor/major lines, outer border, and dynamic border-adjacent rulers.
class ChartGridPainter extends CustomPainter {
  ChartGridPainter({
    required this.repository,
    required this.colorScheme,
    this.textScaler = TextScaler.noScaling,
  }) : super(
         repaint: Listenable.merge(<Listenable>[
           repository,
           repository.viewportNotifier,
         ]),
       );

  final ChartCanvasRepository repository;
  final ColorScheme colorScheme;
  final TextScaler textScaler;

  final Paint _deskPaint = Paint()
    ..style = PaintingStyle.fill
    ..isAntiAlias = false;
  final Paint _shadowPaint = Paint()..style = PaintingStyle.fill;
  final Paint _unpaintedPaint = Paint()
    ..style = PaintingStyle.fill
    ..isAntiAlias = false;
  final Paint _cellPaint = Paint()
    ..style = PaintingStyle.fill
    ..isAntiAlias = false;
  final Paint _minorContrastPaint = Paint()
    ..style = PaintingStyle.stroke
    ..isAntiAlias = false;
  final Paint _minorPaint = Paint()
    ..style = PaintingStyle.stroke
    ..isAntiAlias = false;
  final Paint _majorContrastPaint = Paint()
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

  double get _rulerTextScale => ChartRulerMetrics.clampTextScale(textScaler);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);

    _deskPaint.color = colorScheme.surfaceContainerHighest;
    canvas.drawRect(Offset.zero & size, _deskPaint);

    final int rows = repository.rows;
    final int columns = repository.columns;
    final double cellSize = repository.cellPixelSize;
    if (rows <= 0 || columns <= 0 || cellSize <= 0) {
      canvas.restore();
      return;
    }

    final Offset panOffset = repository.panOffset;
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

    if (repository.showLayoutNumbers) {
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
    final bool isDark = colorScheme.brightness == Brightness.dark;
    _shadowPaint.color = colorScheme.shadow.withValues(
      alpha: isDark ? 0.38 : 0.12,
    );
    canvas.drawRect(gridRect.shift(const Offset(2, 3)), _shadowPaint);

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
      final List<Color?> cells = repository.rawCells;

      if (cellSize < 0.75) {
        final int stride = (1.0 / cellSize).floor().clamp(1, 32);
        for (int r = firstRow; r <= lastRow; r += stride) {
          final int rEnd = math.min(rows, r + stride);
          final double top = gridTop + r * cellSize;
          final double bottom = gridTop + rEnd * cellSize;
          for (int c = firstCol; c <= lastCol; c += stride) {
            final int cEnd = math.min(columns, c + stride);
            Color? sampleColor;
            for (int sr = r; sr < rEnd && sampleColor == null; sr++) {
              final int rowOffset = sr * columns;
              for (int sc = c; sc < cEnd; sc++) {
                final Color? found = cells[rowOffset + sc];
                if (found != null) {
                  sampleColor = found;
                  break;
                }
              }
            }
            if (sampleColor == null) {
              continue;
            }
            _cellPaint.color = sampleColor;
            canvas.drawRect(
              Rect.fromLTRB(
                gridLeft + c * cellSize,
                top,
                gridLeft + cEnd * cellSize,
                bottom,
              ),
              _cellPaint,
            );
          }
        }
      } else {
        for (int r = firstRow; r <= lastRow; r++) {
          final double top = gridTop + r * cellSize;
          final double bottom = top + cellSize;
          final int rowOffset = r * columns;
          int c = firstCol;
          while (c <= lastCol) {
            final Color? cellColor = cells[rowOffset + c];
            if (cellColor == null) {
              c++;
              continue;
            }
            final int argb = cellColor.toARGB32();
            int runEnd = c + 1;
            while (runEnd <= lastCol) {
              final Color? nextColor = cells[rowOffset + runEnd];
              if (nextColor == null || nextColor.toARGB32() != argb) {
                break;
              }
              runEnd++;
            }
            _cellPaint.color = cellColor;
            canvas.drawRect(
              Rect.fromLTRB(
                gridLeft + c * cellSize,
                top,
                gridLeft + runEnd * cellSize,
                bottom,
              ),
              _cellPaint,
            );
            c = runEnd;
          }
        }
      }

      final double visTop = math.max(0.0, gridTop);
      final double visBottom = math.min(size.height, gridTop + gridHeight);
      final double visLeft = math.max(0.0, gridLeft);
      final double visRight = math.min(size.width, gridLeft + gridWidth);

      final int majorStep = repository.majorGridInterval.step;
      int effectiveMajorStep = majorStep;
      if (effectiveMajorStep > 0) {
        while (effectiveMajorStep * cellSize < 4.0 &&
            effectiveMajorStep < 10000) {
          effectiveMajorStep *= 2;
        }
      }
      final int endColLine = math.min(columns, lastCol + 1);
      final int endRowLine = math.min(rows, lastRow + 1);

      if (repository.showGridBorders && cellSize >= 2.5) {
        final double minorWidth = cellSize < 6.0 ? 0.5 : 1.0;
        _minorPaint
          ..strokeWidth = minorWidth
          ..color = colorScheme.onSurface.withValues(
            alpha: isDark ? 0.22 : 0.18,
          );
        _minorPath.reset();

        for (int c = firstCol; c <= endColLine; c++) {
          if (c == 0 || c == columns) {
            continue;
          }
          if (effectiveMajorStep > 0 && c % effectiveMajorStep == 0) {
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
          if (effectiveMajorStep > 0 && r % effectiveMajorStep == 0) {
            continue;
          }
          final double y = gridTop + r * cellSize;
          _minorPath.moveTo(visLeft, y);
          _minorPath.lineTo(visRight, y);
        }
        if (cellSize >= 7.0 && repository.paintedCount > 0) {
          _minorContrastPaint
            ..strokeWidth = minorWidth + 0.8
            ..color = isDark
                ? const Color(0x33000000)
                : const Color(0x47FFFFFF);
          canvas.drawPath(_minorPath, _minorContrastPaint);
        }
        canvas.drawPath(_minorPath, _minorPaint);
      }

      if (effectiveMajorStep > 0) {
        final double majorWidth = cellSize < 6.0 ? 1.5 : 2.0;
        _majorContrastPaint
          ..strokeWidth = majorWidth + 1.0
          ..color = isDark ? const Color(0x4D000000) : const Color(0x6BFFFFFF);
        _majorPaint
          ..strokeWidth = majorWidth
          ..color = colorScheme.onSurface.withValues(
            alpha: isDark ? 0.55 : 0.50,
          );
        _majorPath.reset();

        final int firstMajorCol = firstCol <= effectiveMajorStep
            ? effectiveMajorStep
            : (((firstCol + effectiveMajorStep - 1) ~/ effectiveMajorStep) *
                  effectiveMajorStep);
        for (
          int c = firstMajorCol;
          c <= endColLine && c < columns;
          c += effectiveMajorStep
        ) {
          final double x = gridLeft + c * cellSize;
          _majorPath.moveTo(x, visTop);
          _majorPath.lineTo(x, visBottom);
        }

        final int firstMajorRow = firstRow <= effectiveMajorStep
            ? effectiveMajorStep
            : (((firstRow + effectiveMajorStep - 1) ~/ effectiveMajorStep) *
                  effectiveMajorStep);
        for (
          int r = firstMajorRow;
          r <= endRowLine && r < rows;
          r += effectiveMajorStep
        ) {
          final double y = gridTop + r * cellSize;
          _majorPath.moveTo(visLeft, y);
          _majorPath.lineTo(visRight, y);
        }
        canvas.drawPath(_majorPath, _majorContrastPaint);
        canvas.drawPath(_majorPath, _majorPaint);
      }

      if (repository.cellCountMode != CellCountMode.off &&
          cellSize >= 12.0 &&
          repository.paintedCount > 0) {
        _paintCellRunNumbers(
          canvas: canvas,
          cells: repository.rawCells,
          rows: rows,
          columns: columns,
          firstRow: firstRow,
          lastRow: lastRow,
          firstCol: firstCol,
          lastCol: lastCol,
          cellSize: cellSize,
          gridLeft: gridLeft,
          gridTop: gridTop,
          mode: repository.cellCountMode,
        );
      }
    }

    _outerBorderPaint.color = colorScheme.onSurface.withValues(alpha: 0.78);
    canvas.drawRect(gridRect, _outerBorderPaint);
  }

  void _paintCellRunNumbers({
    required Canvas canvas,
    required List<Color?> cells,
    required int rows,
    required int columns,
    required int firstRow,
    required int lastRow,
    required int firstCol,
    required int lastCol,
    required double cellSize,
    required double gridLeft,
    required double gridTop,
    required CellCountMode mode,
  }) {
    final double fontSize =
        (((cellSize * 0.42).clamp(7.5, 16.0)) * 2.0).round() / 2.0;
    final double maxLabelWidth = math.max(4.0, cellSize - 3.0);

    void drawCount(int row, int col, Color cellColor, int count) {
      final Color textColor = ColorUtils.relativeLuminance(cellColor) > 0.36
          ? const Color(0xFF111418)
          : const Color(0xFFFDFDFD);
      final TextPainter tp = _CellCountLabelCache.getPainter(
        count: count,
        textColor: textColor,
        fontSize: fontSize,
      );
      final double cx = gridLeft + (col + 0.5) * cellSize;
      final double cy = gridTop + (row + 0.5) * cellSize;
      if (tp.width > maxLabelWidth) {
        final double scale = maxLabelWidth / tp.width;
        canvas.save();
        canvas.translate(cx, cy);
        canvas.scale(scale);
        tp.paint(canvas, Offset(-tp.width * 0.5, -tp.height * 0.5));
        canvas.restore();
      } else {
        tp.paint(canvas, Offset(cx - tp.width * 0.5, cy - tp.height * 0.5));
      }
    }

    if (mode == CellCountMode.horizontal) {
      for (int r = firstRow; r <= lastRow; r++) {
        final int rowOffset = r * columns;
        int? prevArgb;
        int runCount = 0;

        final Color? firstColor = cells[rowOffset + firstCol];
        if (firstColor != null) {
          final int targetArgb = firstColor.toARGB32();
          int priorCount = 0;
          for (int k = firstCol - 1; k >= 0; k--) {
            final Color? cPrev = cells[rowOffset + k];
            if (cPrev == null || cPrev.toARGB32() != targetArgb) {
              break;
            }
            priorCount++;
          }
          prevArgb = targetArgb;
          runCount = priorCount;
        }

        for (int c = firstCol; c <= lastCol; c++) {
          final Color? cellColor = cells[rowOffset + c];
          if (cellColor == null) {
            prevArgb = null;
            runCount = 0;
            continue;
          }
          final int argb = cellColor.toARGB32();
          if (argb == prevArgb) {
            runCount++;
          } else {
            prevArgb = argb;
            runCount = 1;
          }
          drawCount(r, c, cellColor, runCount);
        }
      }
      return;
    }

    if (mode == CellCountMode.vertical) {
      for (int c = firstCol; c <= lastCol; c++) {
        int? prevArgb;
        int runCount = 0;

        final Color? firstColor = cells[firstRow * columns + c];
        if (firstColor != null) {
          final int targetArgb = firstColor.toARGB32();
          int priorCount = 0;
          for (int k = firstRow - 1; k >= 0; k--) {
            final Color? cPrev = cells[k * columns + c];
            if (cPrev == null || cPrev.toARGB32() != targetArgb) {
              break;
            }
            priorCount++;
          }
          prevArgb = targetArgb;
          runCount = priorCount;
        }

        for (int r = firstRow; r <= lastRow; r++) {
          final Color? cellColor = cells[r * columns + c];
          if (cellColor == null) {
            prevArgb = null;
            runCount = 0;
            continue;
          }
          final int argb = cellColor.toARGB32();
          if (argb == prevArgb) {
            runCount++;
          } else {
            prevArgb = argb;
            runCount = 1;
          }
          drawCount(r, c, cellColor, runCount);
        }
      }
    }
  }

  int _computeLabelStep({
    required int preferredStep,
    required double cellSize,
    required double minSpacing,
  }) {
    return GridDrawingUtils.computeRulerLabelStep(
      preferredStep: preferredStep,
      cellSize: cellSize,
      minSpacing: minSpacing,
    );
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
    final double textScale = _rulerTextScale;
    final double topStripHeight = ChartRulerMetrics.topStripHeight(
      textScale: textScale,
    );
    final double leftStripWidth = ChartRulerMetrics.leftStripWidthForRows(
      rows,
      textScale: textScale,
    );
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
        textScale: textScale,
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
        textScale: textScale,
      );
    }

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
    required double textScale,
  }) {
    final TextPainter maxColPainter = _RulerLabelCache.getPainter(
      columns,
      major: true,
      colorScheme: colorScheme,
      textScale: textScale,
    );
    final double edgeSlack = clamped
        ? 8.0
        : math.max(14.0, maxColPainter.width * 0.65);

    final double stripBottom = clamped ? stripHeight : gridTop;
    final double stripTop = stripBottom - stripHeight;
    final double clipLeft = math.max(minClipX, gridLeft - edgeSlack);
    final double clipRight = math.min(size.width, gridRight + edgeSlack);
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

    final GridCoord? hovered = repository.hoveredCell;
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
        repository.majorGridInterval == MajorGridInterval.every10 ? 10 : 5;
    final double minMajorSpacing = math.max(28.0, maxColPainter.width + 8.0);
    final int labelStep = _computeLabelStep(
      preferredStep: preferredStep,
      cellSize: cellSize,
      minSpacing: minMajorSpacing,
    );

    final Paint minorTickPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..isAntiAlias = false
      ..color = colorScheme.outline;
    final Paint majorTickPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..isAntiAlias = false
      ..color = colorScheme.onSurface.withValues(alpha: 0.48);

    final int endColTick = math.min(columns, lastCol + 1);
    if (cellSize >= 6.0) {
      for (int c = firstCol; c <= endColTick; c++) {
        final double x = gridLeft + c * cellSize;
        final bool isMajor = c == 0 || c == columns || c % preferredStep == 0;
        if (isMajor) {
          canvas.drawLine(
            Offset(x, stripBottom - 4.5),
            Offset(x, stripBottom),
            majorTickPaint,
          );
        } else {
          canvas.drawLine(
            Offset(x, stripBottom - 2.5),
            Offset(x, stripBottom),
            minorTickPaint,
          );
        }
      }
    } else {
      final int tickStep = preferredStep * cellSize >= 4.0
          ? preferredStep
          : labelStep;
      final int startTick = ((firstCol + tickStep - 1) ~/ tickStep) * tickStep;
      if (firstCol == 0) {
        canvas.drawLine(
          Offset(gridLeft, stripBottom - 4.5),
          Offset(gridLeft, stripBottom),
          majorTickPaint,
        );
      }
      for (
        int c = math.max(tickStep, startTick);
        c < endColTick;
        c += tickStep
      ) {
        final double x = gridLeft + c * cellSize;
        canvas.drawLine(
          Offset(x, stripBottom - 4.5),
          Offset(x, stripBottom),
          majorTickPaint,
        );
      }
      if (endColTick == columns) {
        final double x = gridLeft + columns * cellSize;
        canvas.drawLine(
          Offset(x, stripBottom - 4.5),
          Offset(x, stripBottom),
          majorTickPaint,
        );
      }
    }

    final double minSingleCellSize = math.max(14.0, maxColPainter.width + 4.0);
    final bool drawSingleNumbers =
        repository.showSingleNumbers && cellSize >= minSingleCellSize;

    if (drawSingleNumbers) {
      for (int c = firstCol; c <= lastCol; c++) {
        final int num = c + 1;
        final bool active = hovered?.col == c;
        final bool isMajor =
            repository.showMajorNumbers &&
            (num == 1 || num % preferredStep == 0);
        final TextPainter tp = _RulerLabelCache.getPainter(
          num,
          active: active,
          major: isMajor,
          colorScheme: colorScheme,
          textScale: textScale,
        );
        final double centerX = gridLeft + (c + 0.5) * cellSize;
        final double dx = centerX - tp.width / 2;
        if (dx + tp.width < clipLeft || dx > clipRight) {
          continue;
        }
        tp.paint(canvas, Offset(dx, stripBottom - 5.5 - tp.height));
      }
    } else if (repository.showMajorNumbers) {
      final TextPainter onePainter = _RulerLabelCache.getPainter(
        1,
        active: hovered?.col == 0,
        major: true,
        colorScheme: colorScheme,
        textScale: textScale,
      );
      final TextPainter firstStepPainter = _RulerLabelCache.getPainter(
        labelStep,
        major: true,
        colorScheme: colorScheme,
        textScale: textScale,
      );
      final double minOneClearance =
          onePainter.width / 2 + firstStepPainter.width / 2 + 6.0;
      final bool showOne =
          firstCol <= 0 &&
          lastCol >= 0 &&
          (labelStep - 1) * cellSize >= minOneClearance;
      if (showOne) {
        final double centerX = gridLeft + 0.5 * cellSize;
        final double dx = centerX - onePainter.width / 2;
        if (dx + onePainter.width >= clipLeft && dx <= clipRight) {
          onePainter.paint(
            canvas,
            Offset(dx, stripBottom - 5.5 - onePainter.height),
          );
        }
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
          colorScheme: colorScheme,
          textScale: textScale,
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
    required double textScale,
  }) {
    final TextPainter maxRowPainter = _RulerLabelCache.getPainter(
      rows,
      major: true,
      colorScheme: colorScheme,
      textScale: textScale,
    );
    final double edgeSlack = clamped
        ? 6.0
        : math.max(10.0, maxRowPainter.height * 0.65);

    final double stripRight = clamped ? stripWidth : gridLeft;
    final double stripLeft = stripRight - stripWidth;
    final double clipTop = math.max(minClipY, gridTop - edgeSlack);
    final double clipBottom = math.min(size.height, gridBottom + edgeSlack);
    if (clipBottom <= clipTop) {
      return;
    }

    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(
        clamped ? 0.0 : math.max(0.0, stripLeft - 4.0),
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

    final GridCoord? hovered = repository.hoveredCell;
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
        repository.majorGridInterval == MajorGridInterval.every10 ? 10 : 5;
    final double minMajorSpacing = math.max(18.0, maxRowPainter.height + 6.0);
    final int labelStep = _computeLabelStep(
      preferredStep: preferredStep,
      cellSize: cellSize,
      minSpacing: minMajorSpacing,
    );

    final Paint minorTickPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..isAntiAlias = false
      ..color = colorScheme.outline;
    final Paint majorTickPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..isAntiAlias = false
      ..color = colorScheme.onSurface.withValues(alpha: 0.48);

    final int endRowTick = math.min(rows, lastRow + 1);
    if (cellSize >= 6.0) {
      for (int r = firstRow; r <= endRowTick; r++) {
        final double y = gridTop + r * cellSize;
        final bool isMajor = r == 0 || r == rows || r % preferredStep == 0;
        if (isMajor) {
          canvas.drawLine(
            Offset(stripRight - 4.5, y),
            Offset(stripRight, y),
            majorTickPaint,
          );
        } else {
          canvas.drawLine(
            Offset(stripRight - 2.5, y),
            Offset(stripRight, y),
            minorTickPaint,
          );
        }
      }
    } else {
      final int tickStep = preferredStep * cellSize >= 4.0
          ? preferredStep
          : labelStep;
      final int startTick = ((firstRow + tickStep - 1) ~/ tickStep) * tickStep;
      if (firstRow == 0) {
        canvas.drawLine(
          Offset(stripRight - 4.5, gridTop),
          Offset(stripRight, gridTop),
          majorTickPaint,
        );
      }
      for (
        int r = math.max(tickStep, startTick);
        r < endRowTick;
        r += tickStep
      ) {
        final double y = gridTop + r * cellSize;
        canvas.drawLine(
          Offset(stripRight - 4.5, y),
          Offset(stripRight, y),
          majorTickPaint,
        );
      }
      if (endRowTick == rows) {
        final double y = gridTop + rows * cellSize;
        canvas.drawLine(
          Offset(stripRight - 4.5, y),
          Offset(stripRight, y),
          majorTickPaint,
        );
      }
    }

    final double minSingleCellHeight = math.max(
      12.0,
      maxRowPainter.height + 3.0,
    );
    final bool drawSingleNumbers =
        repository.showSingleNumbers && cellSize >= minSingleCellHeight;

    if (drawSingleNumbers) {
      for (int r = firstRow; r <= lastRow; r++) {
        final int num = r + 1;
        final bool active = hovered?.row == r;
        final bool isMajor =
            repository.showMajorNumbers &&
            (num == 1 || num % preferredStep == 0);
        final TextPainter tp = _RulerLabelCache.getPainter(
          num,
          active: active,
          major: isMajor,
          colorScheme: colorScheme,
          textScale: textScale,
        );
        final double centerY = gridTop + (r + 0.5) * cellSize;
        final double dy = centerY - tp.height / 2;
        if (dy + tp.height < clipTop || dy > clipBottom) {
          continue;
        }
        tp.paint(canvas, Offset(stripRight - 6.5 - tp.width, dy));
      }
    } else if (repository.showMajorNumbers) {
      final TextPainter onePainter = _RulerLabelCache.getPainter(
        1,
        active: hovered?.row == 0,
        major: true,
        colorScheme: colorScheme,
        textScale: textScale,
      );
      final double minOneClearance = onePainter.height + 4.0;
      final bool showOne =
          firstRow <= 0 &&
          lastRow >= 0 &&
          (labelStep - 1) * cellSize >= minOneClearance;
      if (showOne) {
        final double centerY = gridTop + 0.5 * cellSize;
        final double dy = centerY - onePainter.height / 2;
        if (dy + onePainter.height >= clipTop && dy <= clipBottom) {
          onePainter.paint(
            canvas,
            Offset(stripRight - 6.5 - onePainter.width, dy),
          );
        }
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
          colorScheme: colorScheme,
          textScale: textScale,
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
  bool shouldRepaint(covariant ChartGridPainter oldDelegate) {
    return oldDelegate.repository != repository ||
        oldDelegate.colorScheme != colorScheme ||
        oldDelegate.textScaler != textScaler;
  }
}
