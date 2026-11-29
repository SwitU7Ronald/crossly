import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/web_file_utils.dart';
import '../../chart_canvas/repositories/chart_canvas_repository.dart';
import '../../color_palette/repositories/color_palette_repository.dart';
import '../models/export_format.dart';
import '../models/export_settings.dart';
import '../utils/chart_render_exporter.dart';
import 'chart_file_repository.dart';

/// Manages persistent export preferences and executes PDF, PNG, SVG, and JSON exports.
class ChartExportRepository extends ChangeNotifier {
  ChartExportRepository({this._fileRepository = const ChartFileRepository()});

  final ChartFileRepository _fileRepository;

  ExportFormat _exportFormat = ExportFormat.pdf;
  String _exportFileName = const ExportSettings().fileName;

  ExportFormat get exportFormat => _exportFormat;

  String get exportFileName => _exportFileName;

  void setExportFormat(ExportFormat format) {
    if (_exportFormat == format) {
      return;
    }
    _exportFormat = format;
    notifyListeners();
  }

  void setExportFileName(String fileName) {
    if (_exportFileName == fileName) {
      return;
    }
    _exportFileName = fileName;
    notifyListeners();
  }

  void resetExportOptions() {
    _exportFormat = ExportFormat.pdf;
    _exportFileName = const ExportSettings().fileName;
    notifyListeners();
  }

  /// Exports the chart in the chosen [format] and triggers browser download.
  Future<void> exportChart({
    required ChartCanvasRepository chart,
    required ColorPaletteRepository palette,
    required ExportFormat format,
    required ExportSettings settings,
  }) async {
    final String baseName = _sanitizeBaseName(settings.fileName);

    switch (format) {
      case ExportFormat.pdf:
        final Uint8List bytes = await ChartRenderExporter.buildPdf(
          dimensions: chart.dimensions,
          majorGridInterval: chart.majorGridInterval,
          cellAt: chart.cellAt,
        );
        WebFileUtils.downloadBytes(
          bytes,
          '$baseName${format.extension}',
          format.mimeType,
        );
      case ExportFormat.png:
        final Uint8List bytes = await ChartRenderExporter.buildHighResPng(
          rows: chart.rows,
          columns: chart.columns,
          majorGridInterval: chart.majorGridInterval,
          cellAt: chart.cellAt,
        );
        WebFileUtils.downloadBytes(
          bytes,
          '$baseName${format.extension}',
          format.mimeType,
        );
      case ExportFormat.svg:
        final String svg = ChartRenderExporter.buildSvg(
          rows: chart.rows,
          columns: chart.columns,
          majorGridInterval: chart.majorGridInterval,
          cellAt: chart.cellAt,
        );
        final Uint8List bytes = Uint8List.fromList(utf8.encode(svg));
        WebFileUtils.downloadBytes(
          bytes,
          '$baseName${format.extension}',
          format.mimeType,
        );
      case ExportFormat.json:
        final String jsonContent = _fileRepository.serialize(
          chart: chart,
          palette: palette,
          settings: settings,
        );
        _fileRepository.downloadProjectFile(jsonContent, baseName);
    }
  }

  static String _sanitizeBaseName(String raw) {
    String trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return AppConstants.defaultChartFileName;
    }
    for (final ExportFormat fmt in ExportFormat.values) {
      if (trimmed.toLowerCase().endsWith(fmt.extension)) {
        trimmed = trimmed.substring(0, trimmed.length - fmt.extension.length);
      }
    }
    return trimmed.isEmpty ? AppConstants.defaultChartFileName : trimmed;
  }
}
