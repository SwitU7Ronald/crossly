import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:web/web.dart' as web;

import '../controllers/chart_controller.dart';
import '../models/chart_models.dart';
import 'chart_file_service.dart';

/// Supported export file formats.
enum ExportFormat {
  pdf(
    extension: '.pdf',
    label: 'PDF (.pdf)',
    description: 'Best for printing & crafting — vector grid with color legend',
    mimeType: 'application/pdf',
  ),
  png(
    extension: '.png',
    label: 'PNG (.png)',
    description: 'Highest-quality lossless image for sharing & viewing',
    mimeType: 'image/png',
  ),
  svg(
    extension: '.svg',
    label: 'SVG (.svg)',
    description: 'Infinite-resolution vector graphics for design tools',
    mimeType: 'image/svg+xml',
  ),
  json(
    extension: '.sws.json',
    label: 'Project (.sws.json)',
    description: 'Save full project state to re-open and edit later',
    mimeType: 'application/json',
  );

  const ExportFormat({
    required this.extension,
    required this.label,
    required this.description,
    required this.mimeType,
  });

  final String extension;
  final String label;
  final String description;
  final String mimeType;
}

/// Exports charts in PDF, ultra-high-res PNG, SVG, and JSON formats.
class ChartExportService {
  ChartExportService._();

  static const int _maxPngDimension = 8192;
  static const int _preferredCellPx = 64;

  /// Exports the chart in the chosen [format] and triggers browser download.
  static Future<void> exportChart({
    required ChartController controller,
    required ExportFormat format,
    required ExportSettings settings,
  }) async {
    final String baseName = _sanitizeBaseName(settings.fileName);

    switch (format) {
      case ExportFormat.pdf:
        final Uint8List bytes = await _buildPdf(controller);
        _downloadBytes(bytes, '$baseName${format.extension}', format.mimeType);
      case ExportFormat.png:
        final Uint8List bytes = await _buildHighResPng(controller);
        _downloadBytes(bytes, '$baseName${format.extension}', format.mimeType);
      case ExportFormat.svg:
        final String svg = _buildSvg(controller);
        final Uint8List bytes = Uint8List.fromList(utf8.encode(svg));
        _downloadBytes(bytes, '$baseName${format.extension}', format.mimeType);
      case ExportFormat.json:
        final String jsonContent = ChartFileService.serialize(
          controller,
          settings,
        );
        ChartFileService.downloadTextFile(jsonContent, baseName);
    }
  }

  static Future<Uint8List> _buildHighResPng(ChartController controller) async {
    final int cols = controller.columns;
    final int rows = controller.rows;
    final int maxGridDim = cols > rows ? cols : rows;
    final int cellPx = (_maxPngDimension ~/ maxGridDim).clamp(
      4,
      _preferredCellPx,
    );

    final int width = cols * cellPx;
    final int height = rows * cellPx;

    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    );

    // White background
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint()..color = const Color(0xFFFFFFFF),
    );

    // Painted cells
    final Paint cellPaint = Paint()
      ..style = PaintingStyle.fill
      ..isAntiAlias = false;
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final Color? color = controller.cellAt(r, c);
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

    // Thin grid lines
    final Paint thinLine = Paint()
      ..color = const Color(0xFFD0D5DD)
      ..strokeWidth = (cellPx * 0.04).clamp(1.0, 2.0);

    for (int c = 0; c <= cols; c++) {
      final double x = (c * cellPx).toDouble();
      canvas.drawLine(Offset(x, 0), Offset(x, height.toDouble()), thinLine);
    }
    for (int r = 0; r <= rows; r++) {
      final double y = (r * cellPx).toDouble();
      canvas.drawLine(Offset(0, y), Offset(width.toDouble(), y), thinLine);
    }

    // Major counting lines
    final int majorStep = controller.majorGridInterval.step;
    if (majorStep > 0) {
      final Paint majorLine = Paint()
        ..color = const Color(0xFF475467)
        ..strokeWidth = (cellPx * 0.08).clamp(2.0, 4.0);

      for (int c = 0; c <= cols; c += majorStep) {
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

  static String _buildSvg(ChartController controller) {
    final int cols = controller.columns;
    final int rows = controller.rows;
    const int cellSize = 20;
    final int width = cols * cellSize;
    final int height = rows * cellSize;

    final StringBuffer sb = StringBuffer()
      ..writeln(
        '<svg xmlns="http://www.w3.org/2000/svg" '
        'viewBox="0 0 $width $height" width="$width" height="$height">',
      )
      ..writeln('  <rect width="100%" height="100%" fill="#FFFFFF"/>');

    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final Color? color = controller.cellAt(r, c);
        if (color != null) {
          final String hex = _toHexRgb(color);
          sb.writeln(
            '  <rect x="${c * cellSize}" y="${r * cellSize}" '
            'width="$cellSize" height="$cellSize" fill="$hex"/>',
          );
        }
      }
    }

    // Thin grid lines
    sb.writeln('  <g stroke="#D0D5DD" stroke-width="0.75">');
    for (int c = 0; c <= cols; c++) {
      final int x = c * cellSize;
      sb.writeln('    <line x1="$x" y1="0" x2="$x" y2="$height"/>');
    }
    for (int r = 0; r <= rows; r++) {
      final int y = r * cellSize;
      sb.writeln('    <line x1="0" y1="$y" x2="$width" y2="$y"/>');
    }
    sb.writeln('  </g>');

    // Major counting lines
    final int majorStep = controller.majorGridInterval.step;
    if (majorStep > 0) {
      sb.writeln('  <g stroke="#475467" stroke-width="1.75">');
      for (int c = 0; c <= cols; c += majorStep) {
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

  static Future<Uint8List> _buildPdf(ChartController controller) async {
    final pw.Document doc = pw.Document(
      title: 'Crossly Chart',
      creator: 'Crossly — Cross-Stitch & Weaving Chart Designer',
    );

    final ChartDimensions dims = controller.dimensions;
    final int cols = controller.columns;
    final int rows = controller.rows;
    final int majorStep = controller.majorGridInterval.step;
    final Map<String, int> colorCounts = _collectColorCounts(controller);

    final PdfPageFormat pageFormat =
        dims.orientation == ChartOrientation.landscape
        ? PdfPageFormat.a4.landscape
        : PdfPageFormat.a4;

    doc.addPage(
      pw.Page(
        pageFormat: pageFormat,
        margin: const pw.EdgeInsets.all(24),
        build: (pw.Context context) {
          final double availW =
              pageFormat.availableWidth - 48; // extra safety margin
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
                    '${dims.width.toStringAsFixed(2)} x '
                    '${dims.height.toStringAsFixed(2)} ${dims.unit.symbol} '
                    '(${dims.orientation.shortLabel})',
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
                    // White background
                    canvas
                      ..setFillColor(PdfColors.white)
                      ..drawRect(0, 0, size.x, size.y)
                      ..fillPath();

                    // Cells (PDF origin is bottom-left)
                    for (int r = 0; r < rows; r++) {
                      for (int c = 0; c < cols; c++) {
                        final Color? color = controller.cellAt(r, c);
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

                    // Thin grid lines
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

                    // Major counting lines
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

  static Map<String, int> _collectColorCounts(ChartController controller) {
    final Map<String, int> counts = <String, int>{};
    for (int r = 0; r < controller.rows; r++) {
      for (int c = 0; c < controller.columns; c++) {
        final Color? color = controller.cellAt(r, c);
        if (color != null) {
          final String hex = _toHexRgb(color);
          counts[hex] = (counts[hex] ?? 0) + 1;
        }
      }
    }
    return counts;
  }

  static String _toHexRgb(Color color) {
    final int argb = color.toARGB32();
    final String rgb = (argb & 0x00FFFFFF)
        .toRadixString(16)
        .padLeft(6, '0')
        .toUpperCase();
    return '#$rgb';
  }

  static String _sanitizeBaseName(String raw) {
    String trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'stitch-weave-chart';
    }
    for (final ExportFormat fmt in ExportFormat.values) {
      if (trimmed.toLowerCase().endsWith(fmt.extension)) {
        trimmed = trimmed.substring(0, trimmed.length - fmt.extension.length);
      }
    }
    return trimmed.isEmpty ? 'stitch-weave-chart' : trimmed;
  }

  static void _downloadBytes(
    Uint8List bytes,
    String fileName,
    String mimeType,
  ) {
    final web.Blob blob = web.Blob(
      <JSUint8Array>[bytes.toJS].toJS,
      web.BlobPropertyBag(type: mimeType),
    );
    final String url = web.URL.createObjectURL(blob);
    final web.HTMLAnchorElement anchor =
        (web.document.createElement('a') as web.HTMLAnchorElement)
          ..href = url
          ..setAttribute('download', fileName)
          ..style.display = 'none';
    web.document.body?.appendChild(anchor);
    anchor.click();
    anchor.remove();
    web.URL.revokeObjectURL(url);
  }
}
