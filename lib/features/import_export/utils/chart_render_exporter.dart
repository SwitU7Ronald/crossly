import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/utils/color_utils.dart';
import '../../../core/utils/measurement_utils.dart';
import '../../chart_canvas/models/major_grid_interval.dart';
import '../../dimensions/models/chart_dimensions.dart';
import '../../dimensions/models/chart_orientation.dart';

/// Pure rendering builders for PDF, high-resolution PNG, and SVG chart exports.
abstract final class ChartRenderExporter {
  static const int _maxPngDimension = 8192;
  static const int _preferredCellPx = 64;

  static Future<Uint8List> buildHighResPng({
    required int rows,
    required int columns,
    required MajorGridInterval majorGridInterval,
    required Color? Function(int row, int col) cellAt,
  }) async {
    final int maxGridDim = columns > rows ? columns : rows;
    final int cellPx = (_maxPngDimension ~/ maxGridDim).clamp(
      4,
      _preferredCellPx,
    );

    final int width = columns * cellPx;
    final int height = rows * cellPx;

    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    );

    canvas.drawRect(
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint()..color = const Color(0xFFFFFFFF),
    );

    final Paint cellPaint = Paint()
      ..style = PaintingStyle.fill
      ..isAntiAlias = false;
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < columns; c++) {
        final Color? color = cellAt(r, c);
        if (color != null) {
          cellPaint.color = color;
          canvas.drawRect(
            Rect.fromLTWH(
              (c * cellPx).toDouble(),
              (r * cellPx).toDouble(),
              cellPx.toDouble(),
              cellPx.toDouble(),
            ),
            cellPaint,
          );
        }
      }
    }

    final Paint thinLine = Paint()
      ..color = const Color(0xFFD0D5DD)
      ..strokeWidth = (cellPx * 0.04).clamp(1.0, 2.0);

    for (int c = 0; c <= columns; c++) {
      final double x = (c * cellPx).toDouble();
      canvas.drawLine(Offset(x, 0), Offset(x, height.toDouble()), thinLine);
    }
    for (int r = 0; r <= rows; r++) {
      final double y = (r * cellPx).toDouble();
      canvas.drawLine(Offset(0, y), Offset(width.toDouble(), y), thinLine);
    }

    final int majorStep = majorGridInterval.step;
    if (majorStep > 0) {
      final Paint majorLine = Paint()
        ..color = const Color(0xFF475467)
        ..strokeWidth = (cellPx * 0.08).clamp(2.0, 4.0);

      for (int c = 0; c <= columns; c += majorStep) {
        final double x = (c * cellPx).toDouble();
        canvas.drawLine(Offset(x, 0), Offset(x, height.toDouble()), majorLine);
      }
      for (int r = 0; r <= rows; r += majorStep) {
        final double y = (r * cellPx).toDouble();
        canvas.drawLine(Offset(0, y), Offset(width.toDouble(), y), majorLine);
      }
    }

    final ui.Picture picture = recorder.endRecording();
    final ui.Image image = await picture.toImage(width, height);
    picture.dispose();
    final ByteData? byteData = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();

    return byteData!.buffer.asUint8List();
  }

  static String buildSvg({
    required int rows,
    required int columns,
    required MajorGridInterval majorGridInterval,
    required Color? Function(int row, int col) cellAt,
  }) {
    const int cellSize = 20;
    final int width = columns * cellSize;
    final int height = rows * cellSize;

    final StringBuffer sb = StringBuffer()
      ..writeln(
        '<svg xmlns="http://www.w3.org/2000/svg" '
        'viewBox="0 0 $width $height" width="$width" height="$height">',
      )
      ..writeln('  <rect width="100%" height="100%" fill="#FFFFFF"/>');

    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < columns; c++) {
        final Color? color = cellAt(r, c);
        if (color != null) {
          final String hex = ColorUtils.toHex(color);
          sb.writeln(
            '  <rect x="${c * cellSize}" y="${r * cellSize}" '
            'width="$cellSize" height="$cellSize" fill="$hex"/>',
          );
        }
      }
    }

    sb.writeln('  <g stroke="#D0D5DD" stroke-width="0.75">');
    for (int c = 0; c <= columns; c++) {
      final int x = c * cellSize;
      sb.writeln('    <line x1="$x" y1="0" x2="$x" y2="$height"/>');
    }
    for (int r = 0; r <= rows; r++) {
      final int y = r * cellSize;
      sb.writeln('    <line x1="0" y1="$y" x2="$width" y2="$y"/>');
    }
    sb.writeln('  </g>');

    final int majorStep = majorGridInterval.step;
    if (majorStep > 0) {
      sb.writeln('  <g stroke="#475467" stroke-width="1.75">');
      for (int c = 0; c <= columns; c += majorStep) {
        final int x = c * cellSize;
        sb.writeln('    <line x1="$x" y1="0" x2="$x" y2="$height"/>');
      }
      for (int r = 0; r <= rows; r += majorStep) {
        final int y = r * cellSize;
        sb.writeln('    <line x1="0" y1="$y" x2="$width" y2="$y"/>');
      }
      sb.writeln('  </g>');
    }

    sb.writeln('</svg>');
    return sb.toString();
  }

  static Future<Uint8List> buildPdf({
    required ChartDimensions dimensions,
    required MajorGridInterval majorGridInterval,
    required Color? Function(int row, int col) cellAt,
  }) async {
    final pw.Document doc = pw.Document(
      title: 'Crossly Chart',
      creator: 'Crossly — Cross-Stitch & Weaving Chart Designer',
    );

    final int cols = dimensions.columns;
    final int rows = dimensions.rows;
    final int majorStep = majorGridInterval.step;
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
      pw.Page(
        pageFormat: pageFormat,
        margin: const pw.EdgeInsets.all(24),
        build: (pw.Context context) {
          final double availW = pageFormat.availableWidth - 48;
          final double availH =
              pageFormat.availableHeight - (colorCounts.isEmpty ? 60 : 140);

          final double cellPt = (availW / cols) < (availH / rows)
              ? (availW / cols)
              : (availH / rows);
          final double gridW = cellPt * cols;
          final double gridH = cellPt * rows;

          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: <pw.Widget>[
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
                  size: PdfPoint(gridW, gridH),
                  painter: (PdfGraphics canvas, PdfPoint size) {
                    canvas
                      ..setFillColor(PdfColors.white)
                      ..drawRect(0, 0, size.x, size.y)
                      ..fillPath();

                    for (int r = 0; r < rows; r++) {
                      for (int c = 0; c < cols; c++) {
                        final Color? color = cellAt(r, c);
                        if (color != null) {
                          final double x = c * cellPt;
                          final double y = size.y - (r + 1) * cellPt;
                          canvas
                            ..setFillColor(PdfColor.fromInt(color.toARGB32()))
                            ..drawRect(x, y, cellPt, cellPt)
                            ..fillPath();
                        }
                      }
                    }

                    canvas
                      ..setStrokeColor(PdfColor.fromHex('#D0D5DD'))
                      ..setLineWidth(0.4);
                    for (int c = 0; c <= cols; c++) {
                      final double x = c * cellPt;
                      canvas
                        ..moveTo(x, 0)
                        ..lineTo(x, size.y);
                    }
                    for (int r = 0; r <= rows; r++) {
                      final double y = r * cellPt;
                      canvas
                        ..moveTo(0, y)
                        ..lineTo(size.x, y);
                    }
                    canvas.strokePath();

                    if (majorStep > 0) {
                      canvas
                        ..setStrokeColor(PdfColor.fromHex('#475467'))
                        ..setLineWidth(1.1);
                      for (int c = 0; c <= cols; c += majorStep) {
                        final double x = c * cellPt;
                        canvas
                          ..moveTo(x, 0)
                          ..lineTo(x, size.y);
                      }
                      for (int r = 0; r <= rows; r += majorStep) {
                        final double y = size.y - r * cellPt;
                        canvas
                          ..moveTo(0, y)
                          ..lineTo(size.x, y);
                      }
                      canvas.strokePath();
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
            ],
          );
        },
      ),
    );

    return doc.save();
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
