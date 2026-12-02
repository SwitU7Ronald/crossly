import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/utils/color_utils.dart';
import '../../../core/utils/measurement_utils.dart';
import '../../chart_canvas/models/cell_count_mode.dart';
import '../../chart_canvas/models/chart_view_settings.dart';
import '../../chart_canvas/models/major_grid_interval.dart';
import '../../chart_canvas/utils/grid_drawing_utils.dart';
import '../../dimensions/models/chart_dimensions.dart';
import '../../dimensions/models/chart_orientation.dart';

typedef _RulerLabel = ({int index, int number, bool isMajor});

/// Pure rendering builders for PDF, high-resolution PNG, and SVG chart exports.
abstract final class ChartRenderExporter {
  static const int _maxPngDimension = 4096;
  static const int _maxPngTotalPixels = 16777216;
  static const int _maxPngGridCells = 4194304;
  static const int _maxSvgCountCells = 250000;
  static const int _preferredCellPx = 64;

  static const Color _minorLineColor = Color(0xFFD0D5DD);
  static const Color _majorLineColor = Color(0xFF475467);
  static const Color _outerBorderColor = Color(0xFF232A35);
  static const Color _rulerMajorTextColor = Color(0xFF1F242D);
  static const Color _rulerMinorTextColor = Color(0xFF5A6270);
  static const Color _rulerTickMinorColor = Color(0xFFD8D0C2);
  static const Color _rulerTickMajorColor = Color(0xFF6B7280);

  /// Renders the chart to a high-resolution PNG honoring [viewSettings].
  static Future<Uint8List> buildHighResPng({
    required int rows,
    required int columns,
    required ChartViewSettings viewSettings,
    required Color? Function(int row, int col) cellAt,
  }) async {
    if (rows * columns > _maxPngGridCells) {
      throw StateError(
        'Grid is too large for PNG export ($columns x $rows). Use SVG or PDF instead.',
      );
    }

    final bool showRulers = viewSettings.showLayoutNumbers;
    final int maxGridDim = math.max(1, math.max(columns, rows));
    final int availablePx = _maxPngDimension - (showRulers ? 140 : 0);
    final int cellPx = (availablePx ~/ maxGridDim).clamp(1, _preferredCellPx);
    final double cellSize = cellPx.toDouble();

    final double gridW = (columns * cellPx).toDouble();
    final double gridH = (rows * cellPx).toDouble();

    final double rulerFontSize = (cellSize * 0.34).clamp(9.5, 16.0);
    final double tickLen = (cellSize * 0.14).clamp(4.0, 7.0);

    TextPainter makeRulerTp(
      String text, {
      required bool major,
      double? fontSize,
    }) {
      return TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: fontSize ?? rulerFontSize,
            fontWeight: major ? FontWeight.w700 : FontWeight.w500,
            color: major ? _rulerMajorTextColor : _rulerMinorTextColor,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    }

    double leftRulerW = 0.0;
    double topRulerH = 0.0;
    double rightPad = 0.0;
    double bottomPad = 0.0;
    TextPainter? maxColTp;
    TextPainter? maxRowTp;
    TextPainter? oneColTp;
    TextPainter? oneRowTp;

    if (showRulers) {
      maxColTp = makeRulerTp('$columns', major: true);
      maxRowTp = makeRulerTp('$rows', major: true);
      oneColTp = makeRulerTp('1', major: true);
      oneRowTp = makeRulerTp('1', major: true);

      leftRulerW = (maxRowTp.width + tickLen + 10.0).ceilToDouble();
      topRulerH = (maxColTp.height + tickLen + 8.0).ceilToDouble();
      rightPad = math.max(8.0, (maxColTp.width * 0.5 + 4.0).ceilToDouble());
      bottomPad = math.max(8.0, (maxRowTp.height * 0.5 + 4.0).ceilToDouble());
    }

    final int totalWidth = math.min(
      _maxPngDimension,
      (leftRulerW + gridW + rightPad).ceil(),
    );
    final int totalHeight = math.min(
      _maxPngDimension,
      (topRulerH + gridH + bottomPad).ceil(),
    );
    if (totalWidth * totalHeight > _maxPngTotalPixels) {
      throw StateError('Rendered PNG exceeds maximum pixel budget.');
    }
    final double gridLeft = leftRulerW;
    final double gridTop = topRulerH;
    final double gridRight = gridLeft + gridW;
    final double gridBottom = gridTop + gridH;

    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, totalWidth.toDouble(), totalHeight.toDouble()),
    );

    canvas.drawRect(
      Rect.fromLTWH(0, 0, totalWidth.toDouble(), totalHeight.toDouble()),
      Paint()..color = const Color(0xFFFFFFFF),
    );

    // Draw horizontal runs of solid painted cells.
    final Paint cellPaint = Paint()
      ..style = PaintingStyle.fill
      ..isAntiAlias = false;
    bool hasPaintedCells = false;
    for (int r = 0; r < rows; r++) {
      final double top = gridTop + r * cellSize;
      final double bottom = top + cellSize;
      int c = 0;
      while (c < columns) {
        final Color? color = cellAt(r, c);
        if (color == null) {
          c++;
          continue;
        }
        hasPaintedCells = true;
        final int argb = color.toARGB32();
        int runEnd = c + 1;
        while (runEnd < columns) {
          final Color? next = cellAt(r, runEnd);
          if (next == null || next.toARGB32() != argb) {
            break;
          }
          runEnd++;
        }
        cellPaint.color = color;
        canvas.drawRect(
          Rect.fromLTRB(
            gridLeft + c * cellSize,
            top,
            gridLeft + runEnd * cellSize,
            bottom,
          ),
          cellPaint,
        );
        c = runEnd;
      }
    }

    final int majorStep = viewSettings.majorGridInterval.step;

    // Draw interior box borders if enabled.
    if (viewSettings.showGridBorders && cellSize >= 2.0) {
      final double minorWidth = (cellSize * 0.04).clamp(0.75, 2.0);
      final Paint thinLine = Paint()
        ..color = _minorLineColor
        ..strokeWidth = minorWidth
        ..style = PaintingStyle.stroke
        ..isAntiAlias = false;

      final Path minorPath = Path();
      for (int c = 1; c < columns; c++) {
        if (majorStep > 0 && c % majorStep == 0) {
          continue;
        }
        final double x = gridLeft + c * cellSize;
        minorPath.moveTo(x, gridTop);
        minorPath.lineTo(x, gridBottom);
      }
      for (int r = 1; r < rows; r++) {
        if (majorStep > 0 && r % majorStep == 0) {
          continue;
        }
        final double y = gridTop + r * cellSize;
        minorPath.moveTo(gridLeft, y);
        minorPath.lineTo(gridRight, y);
      }
      canvas.drawPath(minorPath, thinLine);
    }

    // Draw interior major counting lines if enabled.
    if (majorStep > 0) {
      final double majorWidth = (cellSize * 0.08).clamp(1.75, 4.0);
      final Path majorPath = Path();
      for (int c = majorStep; c < columns; c += majorStep) {
        final double x = gridLeft + c * cellSize;
        majorPath.moveTo(x, gridTop);
        majorPath.lineTo(x, gridBottom);
      }
      for (int r = majorStep; r < rows; r += majorStep) {
        final double y = gridTop + r * cellSize;
        majorPath.moveTo(gridLeft, y);
        majorPath.lineTo(gridRight, y);
      }
      if (hasPaintedCells) {
        canvas.drawPath(
          majorPath,
          Paint()
            ..color = const Color(0x66FFFFFF)
            ..strokeWidth = majorWidth + 1.2
            ..style = PaintingStyle.stroke
            ..isAntiAlias = false,
        );
      }
      canvas.drawPath(
        majorPath,
        Paint()
          ..color = _majorLineColor
          ..strokeWidth = majorWidth
          ..style = PaintingStyle.stroke
          ..isAntiAlias = false,
      );
    }

    // Always draw crisp outer perimeter border.
    final double outerWidth = (cellSize * 0.08).clamp(1.5, 3.0);
    canvas.drawRect(
      Rect.fromLTWH(gridLeft, gridTop, gridW, gridH),
      Paint()
        ..color = _outerBorderColor
        ..strokeWidth = outerWidth
        ..style = PaintingStyle.stroke
        ..isAntiAlias = false,
    );

    // Draw inside-cell consecutive color run counts if enabled.
    if (viewSettings.cellCountMode != CellCountMode.off && cellSize >= 9.0) {
      final double countFontSize = (cellSize * 0.42).clamp(5.5, 22.0);
      final double maxLabelWidth = math.max(3.0, cellSize - 3.0);
      final Map<(int, int), TextPainter> countCache =
          <(int, int), TextPainter>{};

      GridDrawingUtils.visitCellRunCounts(
        rows: rows,
        columns: columns,
        mode: viewSettings.cellCountMode,
        cellAt: cellAt,
        onCell: (int r, int c, Color color, int count) {
          final Color textColor = _contrastTextColor(color);
          final (int, int) key = (count, textColor.toARGB32());
          final TextPainter tp = countCache.putIfAbsent(key, () {
            return TextPainter(
              text: TextSpan(
                text: '$count',
                style: TextStyle(
                  fontSize: countFontSize,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
              textDirection: TextDirection.ltr,
            )..layout();
          });

          final double cx = gridLeft + (c + 0.5) * cellSize;
          final double cy = gridTop + (r + 0.5) * cellSize;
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
        },
      );
    }

    // Draw top and left coordinate rulers if enabled.
    if (showRulers &&
        maxColTp != null &&
        maxRowTp != null &&
        oneColTp != null &&
        oneRowTp != null) {
      final int preferredStep =
          viewSettings.majorGridInterval == MajorGridInterval.every10 ? 10 : 5;
      final Paint minorTickPaint = Paint()
        ..color = _rulerTickMinorColor
        ..strokeWidth = 1.0
        ..isAntiAlias = false;
      final Paint majorTickPaint = Paint()
        ..color = _rulerTickMajorColor
        ..strokeWidth = 1.4
        ..isAntiAlias = false;

      final List<({int index, bool isMajor})> colTicks = _buildRulerTicks(
        count: columns,
        cellSize: cellSize,
        preferredStep: preferredStep,
      );
      for (final ({int index, bool isMajor}) tick in colTicks) {
        final double x = gridLeft + tick.index * cellSize;
        final double len = tick.isMajor ? tickLen : tickLen * 0.55;
        canvas.drawLine(
          Offset(x, gridTop - len),
          Offset(x, gridTop),
          tick.isMajor ? majorTickPaint : minorTickPaint,
        );
      }

      final List<({int index, bool isMajor})> rowTicks = _buildRulerTicks(
        count: rows,
        cellSize: cellSize,
        preferredStep: preferredStep,
      );
      for (final ({int index, bool isMajor}) tick in rowTicks) {
        final double y = gridTop + tick.index * cellSize;
        final double len = tick.isMajor ? tickLen : tickLen * 0.55;
        canvas.drawLine(
          Offset(gridLeft - len, y),
          Offset(gridLeft, y),
          tick.isMajor ? majorTickPaint : minorTickPaint,
        );
      }

      double colSingleFontSize = rulerFontSize;
      double colMinSingleCellSize = math.max(12.0, maxColTp.width + 4.0);
      if (viewSettings.showSingleNumbers &&
          cellSize >= 10.0 &&
          cellSize < colMinSingleCellSize) {
        final double candidateSize =
            (rulerFontSize * ((cellSize - 2.0) / math.max(1.0, maxColTp.width)))
                .clamp(6.0, rulerFontSize);
        final TextPainter testTp = makeRulerTp(
          '$columns',
          major: true,
          fontSize: candidateSize,
        );
        if (testTp.width + 2.0 <= cellSize) {
          colSingleFontSize = candidateSize;
          colMinSingleCellSize = cellSize;
        }
      }

      final List<_RulerLabel> colLabels = _buildRulerLabels(
        count: columns,
        cellSize: cellSize,
        showMajorNumbers: viewSettings.showMajorNumbers,
        showSingleNumbers: viewSettings.showSingleNumbers,
        preferredStep: preferredStep,
        minSingleCellSize: colMinSingleCellSize,
        minMajorSpacing: math.max(24.0, maxColTp.width + 8.0),
        oneClearance: oneColTp.width * 0.5 + maxColTp.width * 0.5 + 6.0,
      );
      final bool useSingleColFont =
          viewSettings.showSingleNumbers && cellSize >= colMinSingleCellSize;
      for (final _RulerLabel label in colLabels) {
        final TextPainter tp = makeRulerTp(
          '${label.number}',
          major: label.isMajor,
          fontSize: useSingleColFont ? colSingleFontSize : rulerFontSize,
        );
        final double cx = gridLeft + (label.index + 0.5) * cellSize;
        tp.paint(
          canvas,
          Offset(cx - tp.width * 0.5, gridTop - tickLen - 2.0 - tp.height),
        );
      }

      double rowSingleFontSize = rulerFontSize;
      double rowMinSingleCellSize = math.max(11.0, maxRowTp.height + 3.0);
      if (viewSettings.showSingleNumbers &&
          cellSize >= 9.0 &&
          cellSize < rowMinSingleCellSize) {
        rowSingleFontSize = (cellSize * 0.68).clamp(6.0, rulerFontSize);
        rowMinSingleCellSize = cellSize;
      }

      final List<_RulerLabel> rowLabels = _buildRulerLabels(
        count: rows,
        cellSize: cellSize,
        showMajorNumbers: viewSettings.showMajorNumbers,
        showSingleNumbers: viewSettings.showSingleNumbers,
        preferredStep: preferredStep,
        minSingleCellSize: rowMinSingleCellSize,
        minMajorSpacing: math.max(18.0, maxRowTp.height + 6.0),
        oneClearance: oneRowTp.height + 4.0,
      );
      final bool useSingleRowFont =
          viewSettings.showSingleNumbers && cellSize >= rowMinSingleCellSize;
      for (final _RulerLabel label in rowLabels) {
        final TextPainter tp = makeRulerTp(
          '${label.number}',
          major: label.isMajor,
          fontSize: useSingleRowFont ? rowSingleFontSize : rulerFontSize,
        );
        final double cy = gridTop + (label.index + 0.5) * cellSize;
        tp.paint(
          canvas,
          Offset(gridLeft - tickLen - 3.0 - tp.width, cy - tp.height * 0.5),
        );
      }
    }

    final ui.Picture picture = recorder.endRecording();
    final ui.Image image = await picture.toImage(totalWidth, totalHeight);
    picture.dispose();
    final ByteData? byteData = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();

    if (byteData == null) {
      throw StateError('Unable to encode PNG image bytes.');
    }
    return byteData.buffer.asUint8List();
  }

  /// Renders the chart to a scalable SVG string honoring [viewSettings].
  static String buildSvg({
    required int rows,
    required int columns,
    required ChartViewSettings viewSettings,
    required Color? Function(int row, int col) cellAt,
  }) {
    const int cellSize = 24;
    final bool showRulers = viewSettings.showLayoutNumbers;
    final int maxRowDigits = math.max(1, rows.toString().length);
    final int maxColDigits = math.max(1, columns.toString().length);

    final double rulerFontSize = maxColDigits >= 4
        ? 7.5
        : (maxColDigits == 3 ? 8.5 : 9.5);
    final double rowFontSize = maxRowDigits >= 4
        ? 7.5
        : (maxRowDigits == 3 ? 8.5 : 9.5);

    final int leftRulerW = showRulers
        ? math.max(24, (maxRowDigits * rowFontSize * 0.72 + 12).ceil())
        : 0;
    final int topRulerH = showRulers ? 22 : 0;
    final int rightPad = showRulers
        ? math.max(8, (maxColDigits * rulerFontSize * 0.4 + 4).ceil())
        : 0;
    final int bottomPad = showRulers ? 8 : 0;

    final int gridLeft = leftRulerW;
    final int gridTop = topRulerH;
    final int gridW = columns * cellSize;
    final int gridH = rows * cellSize;
    final int gridRight = gridLeft + gridW;
    final int gridBottom = gridTop + gridH;
    final int width = leftRulerW + gridW + rightPad;
    final int height = topRulerH + gridH + bottomPad;

    final StringBuffer sb = StringBuffer()
      ..writeln(
        '<svg xmlns="http://www.w3.org/2000/svg" '
        'viewBox="0 0 $width $height" width="$width" height="$height">',
      )
      ..writeln('  <rect width="100%" height="100%" fill="#FFFFFF"/>');

    // Merge consecutive horizontal painted cells of identical color.
    bool hasPaintedCells = false;
    for (int r = 0; r < rows; r++) {
      final int y = gridTop + r * cellSize;
      int c = 0;
      while (c < columns) {
        final Color? color = cellAt(r, c);
        if (color == null) {
          c++;
          continue;
        }
        hasPaintedCells = true;
        final int argb = color.toARGB32();
        int runEnd = c + 1;
        while (runEnd < columns) {
          final Color? next = cellAt(r, runEnd);
          if (next == null || next.toARGB32() != argb) {
            break;
          }
          runEnd++;
        }
        final String hex = ColorUtils.toHex(color);
        sb.writeln(
          '  <rect x="${gridLeft + c * cellSize}" y="$y" '
          'width="${(runEnd - c) * cellSize}" height="$cellSize" fill="$hex"/>',
        );
        c = runEnd;
      }
    }

    final int majorStep = viewSettings.majorGridInterval.step;

    // Interior minor box borders if enabled.
    if (viewSettings.showGridBorders) {
      sb.writeln('  <g stroke="#D0D5DD" stroke-width="0.75">');
      for (int c = 1; c < columns; c++) {
        if (majorStep > 0 && c % majorStep == 0) {
          continue;
        }
        final int x = gridLeft + c * cellSize;
        sb.writeln(
          '    <line x1="$x" y1="$gridTop" x2="$x" y2="$gridBottom"/>',
        );
      }
      for (int r = 1; r < rows; r++) {
        if (majorStep > 0 && r % majorStep == 0) {
          continue;
        }
        final int y = gridTop + r * cellSize;
        sb.writeln(
          '    <line x1="$gridLeft" y1="$y" x2="$gridRight" y2="$y"/>',
        );
      }
      sb.writeln('  </g>');
    }

    // Interior major counting lines if enabled.
    if (majorStep > 0) {
      if (hasPaintedCells) {
        sb.writeln(
          '  <g stroke="#FFFFFF" stroke-opacity="0.4" stroke-width="2.75">',
        );
        for (int c = majorStep; c < columns; c += majorStep) {
          final int x = gridLeft + c * cellSize;
          sb.writeln(
            '    <line x1="$x" y1="$gridTop" x2="$x" y2="$gridBottom"/>',
          );
        }
        for (int r = majorStep; r < rows; r += majorStep) {
          final int y = gridTop + r * cellSize;
          sb.writeln(
            '    <line x1="$gridLeft" y1="$y" x2="$gridRight" y2="$y"/>',
          );
        }
        sb.writeln('  </g>');
      }
      sb.writeln('  <g stroke="#475467" stroke-width="1.75">');
      for (int c = majorStep; c < columns; c += majorStep) {
        final int x = gridLeft + c * cellSize;
        sb.writeln(
          '    <line x1="$x" y1="$gridTop" x2="$x" y2="$gridBottom"/>',
        );
      }
      for (int r = majorStep; r < rows; r += majorStep) {
        final int y = gridTop + r * cellSize;
        sb.writeln(
          '    <line x1="$gridLeft" y1="$y" x2="$gridRight" y2="$y"/>',
        );
      }
      sb.writeln('  </g>');
    }

    // Outer perimeter border (always shown).
    sb.writeln(
      '  <rect x="$gridLeft" y="$gridTop" width="$gridW" height="$gridH" '
      'fill="none" stroke="#232A35" stroke-width="1.75"/>',
    );

    // Inside-cell consecutive color run counts if enabled (skip on massive
    // grids to avoid excessive DOM/text output).
    if (viewSettings.cellCountMode != CellCountMode.off &&
        rows * columns <= _maxSvgCountCells) {
      sb.writeln(
        '  <g font-family="system-ui, -apple-system, sans-serif" '
        'font-weight="700" text-anchor="middle" dominant-baseline="central">',
      );
      GridDrawingUtils.visitCellRunCounts(
        rows: rows,
        columns: columns,
        mode: viewSettings.cellCountMode,
        cellAt: cellAt,
        onCell: (int r, int c, Color color, int count) {
          final String textHex = ColorUtils.toHex(_contrastTextColor(color));
          final String fontSize = count >= 1000
              ? '7'
              : (count >= 100 ? '8.5' : '10.5');
          final double cx = gridLeft + (c + 0.5) * cellSize;
          final double cy = gridTop + (r + 0.5) * cellSize;
          sb.writeln(
            '    <text x="$cx" y="$cy" font-size="$fontSize" '
            'fill="$textHex">$count</text>',
          );
        },
      );
      sb.writeln('  </g>');
    }

    // Top and left coordinate rulers if enabled.
    if (showRulers) {
      final int preferredStep =
          viewSettings.majorGridInterval == MajorGridInterval.every10 ? 10 : 5;
      final List<({int index, bool isMajor})> colTicks = _buildRulerTicks(
        count: columns,
        cellSize: cellSize.toDouble(),
        preferredStep: preferredStep,
      );
      final List<({int index, bool isMajor})> rowTicks = _buildRulerTicks(
        count: rows,
        cellSize: cellSize.toDouble(),
        preferredStep: preferredStep,
      );

      sb.writeln('  <g stroke="#D8D0C2" stroke-width="1">');
      for (final ({int index, bool isMajor}) tick in colTicks) {
        if (tick.isMajor) continue;
        final int x = gridLeft + tick.index * cellSize;
        sb.writeln(
          '    <line x1="$x" y1="${gridTop - 3}" x2="$x" y2="$gridTop"/>',
        );
      }
      for (final ({int index, bool isMajor}) tick in rowTicks) {
        if (tick.isMajor) continue;
        final int y = gridTop + tick.index * cellSize;
        sb.writeln(
          '    <line x1="${gridLeft - 3}" y1="$y" x2="$gridLeft" y2="$y"/>',
        );
      }
      sb.writeln('  </g>');

      sb.writeln('  <g stroke="#6B7280" stroke-width="1.4">');
      for (final ({int index, bool isMajor}) tick in colTicks) {
        if (!tick.isMajor) continue;
        final int x = gridLeft + tick.index * cellSize;
        sb.writeln(
          '    <line x1="$x" y1="${gridTop - 5}" x2="$x" y2="$gridTop"/>',
        );
      }
      for (final ({int index, bool isMajor}) tick in rowTicks) {
        if (!tick.isMajor) continue;
        final int y = gridTop + tick.index * cellSize;
        sb.writeln(
          '    <line x1="${gridLeft - 5}" y1="$y" x2="$gridLeft" y2="$y"/>',
        );
      }
      sb.writeln('  </g>');

      final double approxMaxColW = maxColDigits * rulerFontSize * 0.62;
      final List<_RulerLabel> colLabels = _buildRulerLabels(
        count: columns,
        cellSize: cellSize.toDouble(),
        showMajorNumbers: viewSettings.showMajorNumbers,
        showSingleNumbers: viewSettings.showSingleNumbers,
        preferredStep: preferredStep,
        minSingleCellSize: math.max(14.0, approxMaxColW + 3.0),
        minMajorSpacing: math.max(24.0, approxMaxColW + 6.0),
        oneClearance: rulerFontSize * 0.62 * 0.5 + approxMaxColW * 0.5 + 5.0,
      );

      final double approxMaxRowH = rowFontSize * 1.15;
      final List<_RulerLabel> rowLabels = _buildRulerLabels(
        count: rows,
        cellSize: cellSize.toDouble(),
        showMajorNumbers: viewSettings.showMajorNumbers,
        showSingleNumbers: viewSettings.showSingleNumbers,
        preferredStep: preferredStep,
        minSingleCellSize: math.max(12.0, approxMaxRowH + 2.0),
        minMajorSpacing: math.max(18.0, approxMaxRowH + 5.0),
        oneClearance: approxMaxRowH + 4.0,
      );

      sb.writeln(
        '  <g font-family="system-ui, -apple-system, sans-serif" '
        'font-variant-numeric="tabular-nums">',
      );
      for (final _RulerLabel label in colLabels) {
        final double cx = gridLeft + (label.index + 0.5) * cellSize;
        final int y = gridTop - 7;
        final String weight = label.isMajor ? '700' : '500';
        final String fill = label.isMajor ? '#1F242D' : '#5A6270';
        sb.writeln(
          '    <text x="$cx" y="$y" font-size="$rulerFontSize" '
          'font-weight="$weight" fill="$fill" text-anchor="middle">'
          '${label.number}</text>',
        );
      }
      for (final _RulerLabel label in rowLabels) {
        final int x = gridLeft - 7;
        final double cy = gridTop + (label.index + 0.5) * cellSize;
        final String weight = label.isMajor ? '700' : '500';
        final String fill = label.isMajor ? '#1F242D' : '#5A6270';
        sb.writeln(
          '    <text x="$x" y="$cy" font-size="$rowFontSize" '
          'font-weight="$weight" fill="$fill" text-anchor="end" '
          'dominant-baseline="central">${label.number}</text>',
        );
      }
      sb.writeln('  </g>');
    }

    sb.writeln('</svg>');
    return sb.toString();
  }

  /// Renders the chart to a printable vector PDF honoring [viewSettings].
  static Future<Uint8List> buildPdf({
    required ChartDimensions dimensions,
    required ChartViewSettings viewSettings,
    required Color? Function(int row, int col) cellAt,
  }) async {
    final pw.Document doc = pw.Document(
      title: 'Crossly Chart',
      creator: 'Crossly — Cross-Stitch & Weaving Chart Designer',
    );

    final int cols = dimensions.columns;
    final int rows = dimensions.rows;
    final int majorStep = viewSettings.majorGridInterval.step;
    final bool showRulers = viewSettings.showLayoutNumbers;
    final Map<String, int> colorCounts = _collectColorCounts(
      rows: rows,
      columns: cols,
      cellAt: cellAt,
    );

    final PdfPageFormat pageFormat =
        dimensions.orientation == ChartOrientation.landscape
        ? PdfPageFormat.a4.landscape
        : PdfPageFormat.a4;

    doc.addPage(
      pw.MultiPage(
        pageFormat: pageFormat,
        margin: const pw.EdgeInsets.all(24),
        build: (pw.Context context) {
          final PdfFont regularFont = pw.Font.helvetica().getFont(context);
          final PdfFont boldFont = pw.Font.helveticaBold().getFont(context);
          const double rulerFontSize = 7.5;

          final double maxColW =
              boldFont.stringMetrics('$cols').advanceWidth * rulerFontSize;
          final double maxRowW =
              boldFont.stringMetrics('$rows').advanceWidth * rulerFontSize;
          final double oneColW =
              boldFont.stringMetrics('1').advanceWidth * rulerFontSize;

          final double leftRulerW = showRulers
              ? math.max(18.0, maxRowW + 9.0)
              : 0.0;
          final double topRulerH = showRulers ? 15.0 : 0.0;
          final double rightPad = showRulers
              ? math.max(6.0, maxColW * 0.5 + 2.0)
              : 0.0;
          final double bottomPad = showRulers ? 5.0 : 0.0;

          final double availW = math.max(
            40.0,
            pageFormat.availableWidth - 48 - leftRulerW - rightPad,
          );
          final int estimatedLegendRows = colorCounts.isEmpty
              ? 0
              : (colorCounts.length / 5).ceil();
          final double reservedLegendH = colorCounts.isEmpty
              ? 64.0
              : math.min(220.0, 80.0 + estimatedLegendRows * 14.0);
          final double availH = math.max(
            40.0,
            pageFormat.availableHeight -
                reservedLegendH -
                topRulerH -
                bottomPad,
          );

          final double cellPt = math.max(
            0.05,
            math.min(availW / cols, availH / rows),
          );
          final double gridW = cellPt * cols;
          final double gridH = cellPt * rows;
          final double paintW = leftRulerW + gridW + rightPad;
          final double paintH = bottomPad + gridH + topRulerH;

          return <pw.Widget>[
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: <pw.Widget>[
                  pw.Text(
                    'Crossly Chart ($cols x $rows)',
                    style: pw.TextStyle(
                      fontSize: 13,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    '${MeasurementUtils.formatWithUnit(dimensions.actualHeight, dimensions.unit)} H x '
                    '${MeasurementUtils.formatWithUnit(dimensions.actualWidth, dimensions.unit)} W '
                    '(${dimensions.orientation.shortLabel})',
                    style: const pw.TextStyle(
                      fontSize: 10,
                      color: PdfColors.grey700,
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 10),
              pw.Center(
                child: pw.CustomPaint(
                  size: PdfPoint(paintW, paintH),
                  painter: (PdfGraphics canvas, PdfPoint size) {
                    final double gridLeft = leftRulerW;
                    final double gridBottom = bottomPad;
                    final double gridRight = gridLeft + gridW;
                    final double gridTop = gridBottom + gridH;

                    // White grid background.
                    canvas
                      ..setFillColor(PdfColors.white)
                      ..drawRect(gridLeft, gridBottom, gridW, gridH)
                      ..fillPath();

                    // Merge consecutive horizontal painted cells of identical
                    // color (top-down row 0 at top of grid).
                    bool hasPaintedCells = false;
                    for (int r = 0; r < rows; r++) {
                      final double y = gridTop - (r + 1) * cellPt;
                      int c = 0;
                      while (c < cols) {
                        final Color? color = cellAt(r, c);
                        if (color == null) {
                          c++;
                          continue;
                        }
                        hasPaintedCells = true;
                        final int argb = color.toARGB32();
                        int runEnd = c + 1;
                        while (runEnd < cols) {
                          final Color? next = cellAt(r, runEnd);
                          if (next == null || next.toARGB32() != argb) {
                            break;
                          }
                          runEnd++;
                        }
                        canvas
                          ..setFillColor(PdfColor.fromInt(argb))
                          ..drawRect(
                            gridLeft + c * cellPt,
                            y,
                            (runEnd - c) * cellPt,
                            cellPt,
                          )
                          ..fillPath();
                        c = runEnd;
                      }
                    }

                    // Interior minor box borders if enabled.
                    if (viewSettings.showGridBorders && cellPt >= 0.8) {
                      canvas
                        ..setStrokeColor(PdfColor.fromHex('#D0D5DD'))
                        ..setLineWidth((cellPt * 0.08).clamp(0.15, 0.4));
                      for (int c = 1; c < cols; c++) {
                        if (majorStep > 0 && c % majorStep == 0) {
                          continue;
                        }
                        final double x = gridLeft + c * cellPt;
                        canvas
                          ..moveTo(x, gridBottom)
                          ..lineTo(x, gridTop);
                      }
                      for (int r = 1; r < rows; r++) {
                        if (majorStep > 0 && r % majorStep == 0) {
                          continue;
                        }
                        final double y = gridTop - r * cellPt;
                        canvas
                          ..moveTo(gridLeft, y)
                          ..lineTo(gridRight, y);
                      }
                      canvas.strokePath();
                    }

                    // Interior major counting lines if enabled.
                    if (majorStep > 0) {
                      void traceMajorLines() {
                        for (int c = majorStep; c < cols; c += majorStep) {
                          final double x = gridLeft + c * cellPt;
                          canvas
                            ..moveTo(x, gridBottom)
                            ..lineTo(x, gridTop);
                        }
                        for (int r = majorStep; r < rows; r += majorStep) {
                          final double y = gridTop - r * cellPt;
                          canvas
                            ..moveTo(gridLeft, y)
                            ..lineTo(gridRight, y);
                        }
                      }

                      final double majorWidth = (cellPt * 0.14).clamp(
                        0.45,
                        1.1,
                      );
                      if (hasPaintedCells) {
                        canvas
                          ..setStrokeColor(const PdfColor(1, 1, 1, 0.4))
                          ..setLineWidth(majorWidth + 0.65);
                        traceMajorLines();
                        canvas.strokePath();
                      }
                      canvas
                        ..setStrokeColor(PdfColor.fromHex('#475467'))
                        ..setLineWidth(majorWidth);
                      traceMajorLines();
                      canvas.strokePath();
                    }

                    // Outer perimeter border (always drawn).
                    canvas
                      ..setStrokeColor(PdfColor.fromHex('#232A35'))
                      ..setLineWidth(1.2)
                      ..drawRect(gridLeft, gridBottom, gridW, gridH)
                      ..strokePath();

                    // Inside-cell consecutive color run counts if enabled.
                    if (viewSettings.cellCountMode != CellCountMode.off &&
                        cellPt >= 2.0) {
                      final double baseCountSize = (cellPt * 0.44).clamp(
                        1.0,
                        11.0,
                      );
                      final double maxTextW = math.max(
                        cellPt * 0.55,
                        cellPt - 1.5,
                      );
                      GridDrawingUtils.visitCellRunCounts(
                        rows: rows,
                        columns: cols,
                        mode: viewSettings.cellCountMode,
                        cellAt: cellAt,
                        onCell: (int r, int c, Color color, int count) {
                          final String text = '$count';
                          final PdfFontMetrics metrics = boldFont.stringMetrics(
                            text,
                          );
                          double fontSize = baseCountSize;
                          final double rawW = metrics.advanceWidth * fontSize;
                          if (rawW > maxTextW && rawW > 0) {
                            fontSize = fontSize * (maxTextW / rawW);
                          }
                          final double cx = gridLeft + (c + 0.5) * cellPt;
                          final double cy = gridTop - (r + 0.5) * cellPt;
                          final double textW = metrics.advanceWidth * fontSize;
                          final double baselineOffset =
                              (metrics.bottom + metrics.top) * 0.5 * fontSize;
                          final Color textColor = _contrastTextColor(color);
                          canvas
                            ..setFillColor(
                              PdfColor.fromInt(textColor.toARGB32()),
                            )
                            ..drawString(
                              boldFont,
                              fontSize,
                              text,
                              cx - textW * 0.5,
                              cy - baselineOffset,
                            );
                        },
                      );
                    }

                    // Top and left coordinate rulers if enabled.
                    if (showRulers) {
                      final int preferredStep =
                          viewSettings.majorGridInterval ==
                              MajorGridInterval.every10
                          ? 10
                          : 5;

                      final List<({int index, bool isMajor})> colTicks =
                          _buildRulerTicks(
                            count: cols,
                            cellSize: cellPt,
                            preferredStep: preferredStep,
                          );
                      final List<({int index, bool isMajor})> rowTicks =
                          _buildRulerTicks(
                            count: rows,
                            cellSize: cellPt,
                            preferredStep: preferredStep,
                          );

                      canvas
                        ..setStrokeColor(PdfColor.fromHex('#D8D0C2'))
                        ..setLineWidth(0.5);
                      for (final ({int index, bool isMajor}) tick in colTicks) {
                        if (tick.isMajor) continue;
                        final double x = gridLeft + tick.index * cellPt;
                        canvas
                          ..moveTo(x, gridTop)
                          ..lineTo(x, gridTop + 2.2);
                      }
                      for (final ({int index, bool isMajor}) tick in rowTicks) {
                        if (tick.isMajor) continue;
                        final double y = gridTop - tick.index * cellPt;
                        canvas
                          ..moveTo(gridLeft - 2.2, y)
                          ..lineTo(gridLeft, y);
                      }
                      canvas.strokePath();

                      canvas
                        ..setStrokeColor(PdfColor.fromHex('#6B7280'))
                        ..setLineWidth(0.8);
                      for (final ({int index, bool isMajor}) tick in colTicks) {
                        if (!tick.isMajor) continue;
                        final double x = gridLeft + tick.index * cellPt;
                        canvas
                          ..moveTo(x, gridTop)
                          ..lineTo(x, gridTop + 3.8);
                      }
                      for (final ({int index, bool isMajor}) tick in rowTicks) {
                        if (!tick.isMajor) continue;
                        final double y = gridTop - tick.index * cellPt;
                        canvas
                          ..moveTo(gridLeft - 3.8, y)
                          ..lineTo(gridLeft, y);
                      }
                      canvas.strokePath();

                      final double maxColAdvance = boldFont
                          .stringMetrics('$cols')
                          .advanceWidth;
                      final double singleColFontSize = maxColAdvance > 0
                          ? ((cellPt - 0.8) / maxColAdvance).clamp(
                              1.4,
                              rulerFontSize,
                            )
                          : rulerFontSize;
                      final double colMinSingleCellSize =
                          viewSettings.showSingleNumbers &&
                              cellPt >= 2.8 &&
                              singleColFontSize >= 2.0
                          ? cellPt
                          : math.max(9.0, maxColW + 2.5);
                      final bool drawSingleCols =
                          viewSettings.showSingleNumbers &&
                          cellPt >= colMinSingleCellSize;
                      final double activeColFontSize = drawSingleCols
                          ? singleColFontSize
                          : rulerFontSize;

                      final List<_RulerLabel> colLabels = _buildRulerLabels(
                        count: cols,
                        cellSize: cellPt,
                        showMajorNumbers: viewSettings.showMajorNumbers,
                        showSingleNumbers: viewSettings.showSingleNumbers,
                        preferredStep: preferredStep,
                        minSingleCellSize: colMinSingleCellSize,
                        minMajorSpacing: math.max(16.0, maxColW + 4.5),
                        oneClearance: oneColW * 0.5 + maxColW * 0.5 + 3.5,
                      );
                      for (final _RulerLabel label in colLabels) {
                        final String text = '${label.number}';
                        final PdfFont font = label.isMajor
                            ? boldFont
                            : regularFont;
                        final PdfFontMetrics metrics = font.stringMetrics(text);
                        final double textW =
                            metrics.advanceWidth * activeColFontSize;
                        final double cx =
                            gridLeft + (label.index + 0.5) * cellPt;
                        canvas
                          ..setFillColor(
                            PdfColor.fromHex(
                              label.isMajor ? '#1F242D' : '#5A6270',
                            ),
                          )
                          ..drawString(
                            font,
                            activeColFontSize,
                            text,
                            cx - textW * 0.5,
                            gridTop + 5.5,
                          );
                      }

                      final double singleRowFontSize = (cellPt * 0.72).clamp(
                        1.4,
                        rulerFontSize,
                      );
                      final double rowMinSingleCellSize =
                          viewSettings.showSingleNumbers &&
                              cellPt >= 2.8 &&
                              singleRowFontSize >= 2.0
                          ? cellPt
                          : math.max(8.5, rulerFontSize + 2.0);
                      final bool drawSingleRows =
                          viewSettings.showSingleNumbers &&
                          cellPt >= rowMinSingleCellSize;
                      final double activeRowFontSize = drawSingleRows
                          ? singleRowFontSize
                          : rulerFontSize;

                      final List<_RulerLabel> rowLabels = _buildRulerLabels(
                        count: rows,
                        cellSize: cellPt,
                        showMajorNumbers: viewSettings.showMajorNumbers,
                        showSingleNumbers: viewSettings.showSingleNumbers,
                        preferredStep: preferredStep,
                        minSingleCellSize: rowMinSingleCellSize,
                        minMajorSpacing: math.max(13.0, rulerFontSize + 4.0),
                        oneClearance: rulerFontSize + 3.0,
                      );
                      for (final _RulerLabel label in rowLabels) {
                        final String text = '${label.number}';
                        final PdfFont font = label.isMajor
                            ? boldFont
                            : regularFont;
                        final PdfFontMetrics metrics = font.stringMetrics(text);
                        final double textW =
                            metrics.advanceWidth * activeRowFontSize;
                        final double cy =
                            gridTop - (label.index + 0.5) * cellPt;
                        final double baselineOffset =
                            (metrics.bottom + metrics.top) *
                            0.5 *
                            activeRowFontSize;
                        canvas
                          ..setFillColor(
                            PdfColor.fromHex(
                              label.isMajor ? '#1F242D' : '#5A6270',
                            ),
                          )
                          ..drawString(
                            font,
                            activeRowFontSize,
                            text,
                            gridLeft - 5.5 - textW,
                            cy - baselineOffset,
                          );
                      }
                    }
                  },
                ),
              ),
              if (colorCounts.isNotEmpty) ...<pw.Widget>[
                pw.SizedBox(height: 12),
                pw.Text(
                  'Color Legend (${colorCounts.length} colors)',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 6),
                pw.Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  children: colorCounts.entries.map((
                    MapEntry<String, int> entry,
                  ) {
                    return pw.Row(
                      mainAxisSize: pw.MainAxisSize.min,
                      children: <pw.Widget>[
                        pw.Container(
                          width: 10,
                          height: 10,
                          decoration: pw.BoxDecoration(
                            color: PdfColor.fromHex(entry.key),
                            border: pw.Border.all(
                              color: PdfColors.grey600,
                              width: 0.5,
                            ),
                          ),
                        ),
                        pw.SizedBox(width: 4),
                        pw.Text(
                          '${entry.key} (${entry.value})',
                          style: const pw.TextStyle(fontSize: 8),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ],
          ];
        },
      ),
    );

    return doc.save();
  }

  static Color _contrastTextColor(Color cellColor) {
    return ColorUtils.relativeLuminance(cellColor) > 0.36
        ? const Color(0xFF111418)
        : const Color(0xFFFDFDFD);
  }

  static List<({int index, bool isMajor})> _buildRulerTicks({
    required int count,
    required double cellSize,
    required int preferredStep,
  }) {
    if (count <= 0) {
      return const <({int index, bool isMajor})>[];
    }
    if (cellSize >= 5.5) {
      return List<({int index, bool isMajor})>.generate(count + 1, (int i) {
        final bool isMajor = i == 0 || i == count || i % preferredStep == 0;
        return (index: i, isMajor: isMajor);
      }, growable: false);
    }

    final int labelStep = GridDrawingUtils.computeRulerLabelStep(
      preferredStep: preferredStep,
      cellSize: cellSize,
      minSpacing: 20.0,
    );
    final int tickStep = preferredStep * cellSize >= 4.0
        ? preferredStep
        : labelStep;
    final List<({int index, bool isMajor})> ticks =
        <({int index, bool isMajor})>[(index: 0, isMajor: true)];
    for (int i = tickStep; i < count; i += tickStep) {
      ticks.add((index: i, isMajor: true));
    }
    ticks.add((index: count, isMajor: true));
    return ticks;
  }

  static List<_RulerLabel> _buildRulerLabels({
    required int count,
    required double cellSize,
    required bool showMajorNumbers,
    required bool showSingleNumbers,
    required int preferredStep,
    required double minSingleCellSize,
    required double minMajorSpacing,
    required double oneClearance,
  }) {
    if (count <= 0 || (!showMajorNumbers && !showSingleNumbers)) {
      return const <_RulerLabel>[];
    }
    final bool drawSingle = showSingleNumbers && cellSize >= minSingleCellSize;
    if (drawSingle) {
      return List<_RulerLabel>.generate(count, (int idx) {
        final int num = idx + 1;
        final bool isMajor =
            showMajorNumbers && (num == 1 || num % preferredStep == 0);
        return (index: idx, number: num, isMajor: isMajor);
      }, growable: false);
    }
    if (!showMajorNumbers) {
      return const <_RulerLabel>[];
    }

    final int labelStep = GridDrawingUtils.computeRulerLabelStep(
      preferredStep: preferredStep,
      cellSize: cellSize,
      minSpacing: minMajorSpacing,
    );
    final List<_RulerLabel> labels = <_RulerLabel>[];
    if ((labelStep - 1) * cellSize >= oneClearance) {
      labels.add((index: 0, number: 1, isMajor: true));
    }
    for (int num = labelStep; num <= count; num += labelStep) {
      labels.add((index: num - 1, number: num, isMajor: true));
    }
    return labels;
  }

  static Map<String, int> _collectColorCounts({
    required int rows,
    required int columns,
    required Color? Function(int row, int col) cellAt,
  }) {
    final Map<String, int> counts = <String, int>{};
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < columns; c++) {
        final Color? color = cellAt(r, c);
        if (color != null) {
          final String hex = ColorUtils.toHex(color);
          counts[hex] = (counts[hex] ?? 0) + 1;
        }
      }
    }
    return counts;
  }
}
