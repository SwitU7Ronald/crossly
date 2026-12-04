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
    final double bottomStripHeight = topStripHeight;
    final double leftStripWidth = ChartRulerMetrics.leftStripWidthForRows(
      rows,
      textScale: textScale,
    );
    final double rightStripWidth = leftStripWidth;
    final double gridRight = gridLeft + gridWidth;
    final double gridBottom = gridTop + gridHeight;

    final ({
      bool showHorizontal,
      bool showVertical,
      double bottomReserve,
      double rightReserve,
    })
    sb = ChartCanvasRepository.scrollbarVisibility(
      repository: repository,
      viewportSize: size,
    );
    final double rightEdge = math.max(0.0, size.width - sb.rightReserve);
    final double bottomEdge = math.max(0.0, size.height - sb.bottomReserve);

    final bool showTop =
        gridRight > 0 &&
        gridLeft < size.width &&
        gridBottom > topStripHeight &&
        gridTop <= size.height;
    final bool showBottom =
        gridRight > 0 &&
        gridLeft < size.width &&
        gridBottom >= 0 &&
        gridTop < bottomEdge - bottomStripHeight;
    final bool showLeft =
        gridBottom > 0 &&
        gridTop < size.height &&
        gridRight > leftStripWidth &&
        gridLeft <= size.width;
    final bool showRight =
        gridBottom > 0 &&
        gridTop < size.height &&
        gridRight >= 0 &&
        gridLeft < rightEdge - rightStripWidth;

    final bool topClamped = showTop && gridTop < topStripHeight;
    final bool bottomClamped =
        showBottom && gridBottom > bottomEdge - bottomStripHeight;
    final bool leftClamped = showLeft && gridLeft < leftStripWidth;
    final bool rightClamped =
        showRight && gridRight > rightEdge - rightStripWidth;

    if (showTop) {
      _paintHorizontalRulerStrip(
        canvas: canvas,
        size: size,
        columns: columns,
        cellSize: cellSize,
        gridLeft: gridLeft,
        gridEdgeY: gridTop,
        gridRight: gridRight,
        stripHeight: topStripHeight,
        clamped: topClamped,
        isTop: true,
        clampedEdgeCoord: topStripHeight,
        minClipX: (topClamped && leftClamped) ? leftStripWidth : 0.0,
        maxClipX: (topClamped && rightClamped)
            ? (rightEdge - rightStripWidth)
            : rightEdge,
        drawOuterDivider: false,
        textScale: textScale,
      );
    }

    if (showBottom) {
      _paintHorizontalRulerStrip(
        canvas: canvas,
        size: size,
        columns: columns,
        cellSize: cellSize,
        gridLeft: gridLeft,
        gridEdgeY: gridBottom,
        gridRight: gridRight,
        stripHeight: bottomStripHeight,
        clamped: bottomClamped,
        isTop: false,
        clampedEdgeCoord: bottomEdge - bottomStripHeight,
        minClipX: (bottomClamped && leftClamped) ? leftStripWidth : 0.0,
        maxClipX: (bottomClamped && rightClamped)
            ? (rightEdge - rightStripWidth)
            : rightEdge,
        drawOuterDivider: sb.bottomReserve > 0,
        textScale: textScale,
      );
    }

    if (showLeft) {
      _paintVerticalRulerStrip(
        canvas: canvas,
        size: size,
        rows: rows,
        cellSize: cellSize,
        gridEdgeX: gridLeft,
        gridTop: gridTop,
        gridBottom: gridBottom,
        stripWidth: leftStripWidth,
        clamped: leftClamped,
        isLeft: true,
        clampedEdgeCoord: leftStripWidth,
        minClipY: (leftClamped && topClamped) ? topStripHeight : 0.0,
        maxClipY: (leftClamped && bottomClamped)
            ? (bottomEdge - bottomStripHeight)
            : bottomEdge,
        drawOuterDivider: false,
        textScale: textScale,
      );
    }

    if (showRight) {
      _paintVerticalRulerStrip(
        canvas: canvas,
        size: size,
        rows: rows,
        cellSize: cellSize,
        gridEdgeX: gridRight,
        gridTop: gridTop,
        gridBottom: gridBottom,
        stripWidth: rightStripWidth,
        clamped: rightClamped,
        isLeft: false,
        clampedEdgeCoord: rightEdge - rightStripWidth,
        minClipY: (rightClamped && topClamped) ? topStripHeight : 0.0,
        maxClipY: (rightClamped && bottomClamped)
            ? (bottomEdge - bottomStripHeight)
            : bottomEdge,
        drawOuterDivider: sb.rightReserve > 0,
        textScale: textScale,
      );
    }

    if (topClamped && leftClamped) {
      _paintClampedCornerCap(
        canvas: canvas,
        rect: Rect.fromLTWH(0, 0, leftStripWidth, topStripHeight),
        isTop: true,
        isLeft: true,
      );
    }
    if (topClamped && rightClamped) {
      _paintClampedCornerCap(
        canvas: canvas,
        rect: Rect.fromLTWH(
          rightEdge - rightStripWidth,
          0,
          rightStripWidth,
          topStripHeight,
        ),
        isTop: true,
        isLeft: false,
      );
    }
    if (bottomClamped && leftClamped) {
      _paintClampedCornerCap(
        canvas: canvas,
        rect: Rect.fromLTWH(
          0,
          bottomEdge - bottomStripHeight,
          leftStripWidth,
          bottomStripHeight,
        ),
        isTop: false,
        isLeft: true,
      );
    }
    if (bottomClamped && rightClamped) {
      _paintClampedCornerCap(
        canvas: canvas,
        rect: Rect.fromLTWH(
          rightEdge - rightStripWidth,
          bottomEdge - bottomStripHeight,
          rightStripWidth,
          bottomStripHeight,
        ),
        isTop: false,
        isLeft: false,
      );
    }
  }

  void _paintClampedCornerCap({
    required Canvas canvas,
    required Rect rect,
    required bool isTop,
    required bool isLeft,
  }) {
    final Paint cornerBg = Paint()
      ..style = PaintingStyle.fill
      ..color = colorScheme.surfaceContainerHigh.withValues(alpha: 0.96);
    canvas.drawRect(rect, cornerBg);

    final Paint borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..isAntiAlias = false
      ..color = colorScheme.outline;
    final double vx = isLeft ? rect.right - 0.5 : rect.left + 0.5;
    final double hy = isTop ? rect.bottom - 0.5 : rect.top + 0.5;
    canvas.drawLine(Offset(vx, rect.top), Offset(vx, rect.bottom), borderPaint);
    canvas.drawLine(Offset(rect.left, hy), Offset(rect.right, hy), borderPaint);
  }

  void _paintHorizontalRulerStrip({
    required Canvas canvas,
    required Size size,
    required int columns,
    required double cellSize,
    required double gridLeft,
    required double gridEdgeY,
    required double gridRight,
    required double stripHeight,
    required bool clamped,
    required bool isTop,
    required double clampedEdgeCoord,
    required double minClipX,
    required double maxClipX,
    required bool drawOuterDivider,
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

    final double stripTop = isTop
        ? ((clamped ? clampedEdgeCoord : gridEdgeY) - stripHeight)
        : (clamped ? clampedEdgeCoord : gridEdgeY);
    final double stripBottom = stripTop + stripHeight;
    final double tickAnchorY = isTop ? stripBottom : stripTop;
    final double tickDir = isTop ? -1.0 : 1.0;

    final double clipLeft = math.max(minClipX, gridLeft - edgeSlack);
    final double clipRight = math.min(maxClipX, gridRight + edgeSlack);
    if (clipRight <= clipLeft) {
      return;
    }

    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(
        clipLeft,
        isTop
            ? (clamped ? 0.0 : math.max(0.0, stripTop - 4.0))
            : stripTop,
        clipRight,
        isTop
            ? stripBottom
            : (clamped
                  ? stripBottom
                  : math.min(size.height, stripBottom + 4.0)),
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
          math.min(maxClipX, gridRight),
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
          Rect.fromLTRB(
            colLeft,
            isTop ? stripTop + 1.0 : stripTop,
            colRight,
            isTop ? stripBottom : stripBottom - 1.0,
          ),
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
            Offset(x, tickAnchorY + tickDir * 4.5),
            Offset(x, tickAnchorY),
            majorTickPaint,
          );
        } else {
          canvas.drawLine(
            Offset(x, tickAnchorY + tickDir * 2.5),
            Offset(x, tickAnchorY),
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
          Offset(gridLeft, tickAnchorY + tickDir * 4.5),
          Offset(gridLeft, tickAnchorY),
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
          Offset(x, tickAnchorY + tickDir * 4.5),
          Offset(x, tickAnchorY),
          majorTickPaint,
        );
      }
      if (endColTick == columns) {
        final double x = gridLeft + columns * cellSize;
        canvas.drawLine(
          Offset(x, tickAnchorY + tickDir * 4.5),
          Offset(x, tickAnchorY),
          majorTickPaint,
        );
      }
    }

    double labelTop(TextPainter tp) =>
        isTop ? (stripBottom - 5.5 - tp.height) : (stripTop + 5.5);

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
        tp.paint(canvas, Offset(dx, labelTop(tp)));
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
          onePainter.paint(canvas, Offset(dx, labelTop(onePainter)));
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
        tp.paint(canvas, Offset(dx, labelTop(tp)));
      }
    }

    if (clamped) {
      final Paint borderPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..isAntiAlias = false
        ..color = colorScheme.outline;
      final double innerBorderY =
          isTop ? (stripBottom - 0.5) : (stripTop + 0.5);
      final double spanLeft = math.max(minClipX, gridLeft);
      final double spanRight = math.min(maxClipX, gridRight);
      canvas.drawLine(
        Offset(spanLeft, innerBorderY),
        Offset(spanRight, innerBorderY),
        borderPaint,
      );
      if (drawOuterDivider) {
        final double outerBorderY =
            isTop ? (stripTop + 0.5) : (stripBottom - 0.5);
        canvas.drawLine(
          Offset(spanLeft, outerBorderY),
          Offset(spanRight, outerBorderY),
          borderPaint,
        );
      }
    }

    canvas.restore();
  }

  void _paintVerticalRulerStrip({
    required Canvas canvas,
    required Size size,
    required int rows,
    required double cellSize,
    required double gridEdgeX,
    required double gridTop,
    required double gridBottom,
    required double stripWidth,
    required bool clamped,
    required bool isLeft,
    required double clampedEdgeCoord,
    required double minClipY,
    required double maxClipY,
    required bool drawOuterDivider,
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

    final double stripLeft = isLeft
        ? ((clamped ? clampedEdgeCoord : gridEdgeX) - stripWidth)
        : (clamped ? clampedEdgeCoord : gridEdgeX);
    final double stripRight = stripLeft + stripWidth;
    final double tickAnchorX = isLeft ? stripRight : stripLeft;
    final double tickDir = isLeft ? -1.0 : 1.0;

    final double clipTop = math.max(minClipY, gridTop - edgeSlack);
    final double clipBottom = math.min(maxClipY, gridBottom + edgeSlack);
    if (clipBottom <= clipTop) {
      return;
    }

    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(
        isLeft
            ? (clamped ? 0.0 : math.max(0.0, stripLeft - 4.0))
            : stripLeft,
        clipTop,
        isLeft
            ? stripRight
            : (clamped
                  ? stripRight
                  : math.min(size.width, stripRight + 4.0)),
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
          math.min(maxClipY, gridBottom),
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
          Rect.fromLTRB(
            isLeft ? stripLeft + 1.0 : stripLeft,
            rowTop,
            isLeft ? stripRight : stripRight - 1.0,
            rowBottom,
          ),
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
            Offset(tickAnchorX + tickDir * 4.5, y),
            Offset(tickAnchorX, y),
            majorTickPaint,
          );
        } else {
          canvas.drawLine(
            Offset(tickAnchorX + tickDir * 2.5, y),
            Offset(tickAnchorX, y),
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
          Offset(tickAnchorX + tickDir * 4.5, gridTop),
          Offset(tickAnchorX, gridTop),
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
          Offset(tickAnchorX + tickDir * 4.5, y),
          Offset(tickAnchorX, y),
          majorTickPaint,
        );
      }
      if (endRowTick == rows) {
        final double y = gridTop + rows * cellSize;
        canvas.drawLine(
          Offset(tickAnchorX + tickDir * 4.5, y),
          Offset(tickAnchorX, y),
          majorTickPaint,
        );
      }
    }

    double labelLeft(TextPainter tp) =>
        isLeft ? (stripRight - 6.5 - tp.width) : (stripLeft + 6.5);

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
        tp.paint(canvas, Offset(labelLeft(tp), dy));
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
          onePainter.paint(canvas, Offset(labelLeft(onePainter), dy));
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
        tp.paint(canvas, Offset(labelLeft(tp), dy));
      }
    }

    if (clamped) {
      final Paint borderPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..isAntiAlias = false
        ..color = colorScheme.outline;
      final double innerBorderX =
          isLeft ? (stripRight - 0.5) : (stripLeft + 0.5);
      final double spanTop = math.max(minClipY, gridTop);
      final double spanBottom = math.min(maxClipY, gridBottom);
      canvas.drawLine(
        Offset(innerBorderX, spanTop),
        Offset(innerBorderX, spanBottom),
        borderPaint,
      );
      if (drawOuterDivider) {
        final double outerBorderX =
            isLeft ? (stripLeft + 0.5) : (stripRight - 0.5);
        canvas.drawLine(
          Offset(outerBorderX, spanTop),
          Offset(outerBorderX, spanBottom),
          borderPaint,
        );
      }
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
