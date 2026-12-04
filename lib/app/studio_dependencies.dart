import '../core/repositories/theme_repository.dart';
import '../features/chart_canvas/repositories/chart_canvas_repository.dart';
import '../features/color_palette/repositories/color_palette_repository.dart';
import '../features/import_export/repositories/chart_export_repository.dart';
import '../features/import_export/repositories/chart_file_repository.dart';
import '../features/random_pattern/repositories/random_pattern_repository.dart';
import '../features/studio/repositories/studio_storage_repository.dart';

/// Composes and owns the lifecycle of all feature repositories for [CrosslyApp].
class StudioDependencies {
  StudioDependencies({
    ThemeRepository? themeRepository,
    ColorPaletteRepository? paletteRepository,
    ChartCanvasRepository? chartRepository,
    RandomPatternRepository? patternRepository,
    ChartFileRepository? fileRepository,
    ChartExportRepository? exportRepository,
    StudioStorageRepository? storageRepository,
  }) : themeRepository = themeRepository ?? ThemeRepository(),
       paletteRepository = paletteRepository ?? ColorPaletteRepository(),
       fileRepository = fileRepository ?? const ChartFileRepository(),
       patternRepository = patternRepository ?? RandomPatternRepository() {
    this.chartRepository =
        chartRepository ??
        ChartCanvasRepository(colorPalette: this.paletteRepository);
    this.exportRepository =
        exportRepository ??
        ChartExportRepository(fileRepository: this.fileRepository);
    this.storageRepository =
        storageRepository ??
        StudioStorageRepository(fileRepository: this.fileRepository);

    _lastRows = this.chartRepository.rows;
    _lastColumns = this.chartRepository.columns;
    this.chartRepository.addListener(_onChartChanged);
  }

  int _lastRows = 0;
  int _lastColumns = 0;

  void _onChartChanged() {
    final int nextRows = chartRepository.rows;
    final int nextCols = chartRepository.columns;
    if (nextRows == _lastRows && nextCols == _lastColumns) {
      return;
    }
    _lastRows = nextRows;
    _lastColumns = nextCols;
    if (patternRepository.hasGeneratedPattern &&
        chartRepository.paintedCount > 0) {
      patternRepository.generateForChart(chartRepository);
    }
  }

  final ThemeRepository themeRepository;
  final ColorPaletteRepository paletteRepository;
  late final ChartCanvasRepository chartRepository;
  final RandomPatternRepository patternRepository;
  final ChartFileRepository fileRepository;
  late final ChartExportRepository exportRepository;
  late final StudioStorageRepository storageRepository;

  void dispose() {
    chartRepository.removeListener(_onChartChanged);
    exportRepository.dispose();
    patternRepository.dispose();
    chartRepository.dispose();
    paletteRepository.dispose();
    themeRepository.dispose();
  }
}
