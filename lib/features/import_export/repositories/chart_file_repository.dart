import '../../../core/constants/app_constants.dart';
import '../../../core/utils/web_file_utils.dart';
import '../../chart_canvas/repositories/chart_canvas_repository.dart';
import '../../color_palette/repositories/color_palette_repository.dart';
import '../models/export_format.dart';
import '../models/export_settings.dart';
import '../models/import_settings.dart';
import '../models/imported_chart_data.dart';
import '../utils/chart_json_codec.dart';

/// Handles serialization, parsing, browser file I/O, and importing for Crossly project files.
class ChartFileRepository {
  const ChartFileRepository();

  String serialize({
    required ChartCanvasRepository chart,
    required ColorPaletteRepository palette,
    required ExportSettings settings,
  }) {
    return ChartJsonCodec.serialize(
      dimensions: chart.dimensions,
      viewSettings: chart.viewSettings,
      customColors: palette.customColors,
      rows: chart.rows,
      columns: chart.columns,
      cellAt: chart.cellAt,
      settings: settings,
    );
  }

  ImportedChartData parse(String rawJson, {String? fileName}) {
    if (fileName != null &&
        !fileName.trim().toLowerCase().endsWith(
          AppConstants.chartFileExtension,
        )) {
      throw const FormatException(
        'Unsupported file format. Expected a Crossly (${AppConstants.chartFileExtension}) file.',
      );
    }
    return ChartJsonCodec.parse(rawJson);
  }

  void downloadProjectFile(String content, String rawFileName) {
    final String trimmed = rawFileName.trim().isEmpty
        ? AppConstants.defaultChartFileName
        : rawFileName.trim();
    final bool hasExtension = trimmed.toLowerCase().endsWith(
      AppConstants.chartFileExtension,
    );
    final String fileName = hasExtension
        ? trimmed
        : '$trimmed${AppConstants.chartFileExtension}';
    WebFileUtils.downloadTextFile(
      content,
      fileName,
      mimeType: ExportFormat.crossly.mimeType,
    );
  }

  Future<({String name, String content})?> pickProjectFile() {
    return WebFileUtils.pickTextFile(accept: AppConstants.chartFileExtension);
  }

  void applyImport({
    required ChartCanvasRepository chart,
    required ImportedChartData data,
    required ImportSettings settings,
    bool recordUndo = true,
  }) {
    chart.applyImportedSnapshot(
      dimensions: data.dimensions,
      majorGridInterval: data.majorGridInterval,
      showMajorNumbers: data.showMajorNumbers,
      showSingleNumbers: data.showSingleNumbers,
      showGridBorders: data.showGridBorders,
      cellCountMode: data.cellCountMode,
      cells: data.cells,
      customColors: data.customColors,
      applyDimensions: settings.applyDimensions,
      applyGridSettings: settings.applyGridSettings,
      importCustomPalette: settings.importCustomPalette,
      replaceExistingCells: settings.replaceExistingCells,
      recordUndo: recordUndo,
    );
  }
}
