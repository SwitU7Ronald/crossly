import '../../../core/constants/app_constants.dart';
import '../../../core/utils/web_storage_utils.dart';
import '../../chart_canvas/repositories/chart_canvas_repository.dart';
import '../../color_palette/repositories/color_palette_repository.dart';
import '../../import_export/models/export_settings.dart';
import '../../import_export/models/import_settings.dart';
import '../../import_export/models/imported_chart_data.dart';
import '../../import_export/repositories/chart_file_repository.dart';

/// Persists the active chart locally in browser `localStorage` so accidental
/// tab closes or refreshes do not lose work.
class StudioStorageRepository {
  const StudioStorageRepository({
    this._fileRepository = const ChartFileRepository(),
  });

  final ChartFileRepository _fileRepository;

  /// Maximum painted cells automatically persisted to `localStorage` so
  /// massive charts never freeze the UI thread or exceed browser quota.
  static const int maxAutoSavePaintedCells = 120000;

  /// Saves the current chart state as compact JSON in `localStorage`.
  void saveChart({
    required ChartCanvasRepository chart,
    required ColorPaletteRepository palette,
  }) {
    if (chart.paintedCount > maxAutoSavePaintedCells) {
      return;
    }
    try {
      final String json = _fileRepository.serialize(
        chart: chart,
        palette: palette,
        settings: const ExportSettings(prettyPrint: false),
      );
      WebStorageUtils.setItem(AppConstants.autosaveChartStorageKey, json);
    } catch (_) {
      // Ignore storage quota or serialization errors gracefully.
    }
  }

  /// Restores the last auto-saved chart into [chart] and [palette] if present and valid.
  bool loadChart({required ChartCanvasRepository chart}) {
    try {
      final String? raw = WebStorageUtils.getItem(
        AppConstants.autosaveChartStorageKey,
      );
      if (raw == null || raw.isEmpty) {
        return false;
      }
      final ImportedChartData data = _fileRepository.parse(raw);
      _fileRepository.applyImport(
        chart: chart,
        data: data,
        settings: const ImportSettings(),
        recordUndo: false,
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}
