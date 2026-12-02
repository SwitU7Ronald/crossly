import 'package:material_ui/material_ui.dart';

import '../../chart_canvas/models/cell_count_mode.dart';
import '../../chart_canvas/models/major_grid_interval.dart';
import '../../dimensions/models/chart_dimensions.dart';

/// A single painted cell coordinate and color parsed from a chart file.
typedef ImportedCell = ({int row, int col, Color color});

/// Parsed and validated representation of an exported Crossly chart file.
class ImportedChartData {
  const ImportedChartData({
    required this.version,
    this.exportedAt,
    this.dimensions,
    this.majorGridInterval,
    this.showMajorNumbers,
    this.showSingleNumbers,
    this.showGridBorders,
    this.cellCountMode,
    this.customColors = const <Color>[],
    this.cells = const <ImportedCell>[],
  });

  final int version;
  final String? exportedAt;
  final ChartDimensions? dimensions;
  final MajorGridInterval? majorGridInterval;
  final bool? showMajorNumbers;
  final bool? showSingleNumbers;
  final bool? showGridBorders;
  final CellCountMode? cellCountMode;
  final List<Color> customColors;
  final List<ImportedCell> cells;

  /// Whether the file contained any grid or view option settings.
  bool get hasGridSettings =>
      majorGridInterval != null ||
      showMajorNumbers != null ||
      showSingleNumbers != null ||
      showGridBorders != null ||
      cellCountMode != null;
}
