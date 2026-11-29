import 'package:material_ui/material_ui.dart';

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
    this.customColors = const <Color>[],
    this.cells = const <ImportedCell>[],
  });

  final int version;
  final String? exportedAt;
  final ChartDimensions? dimensions;
  final MajorGridInterval? majorGridInterval;
  final List<Color> customColors;
  final List<ImportedCell> cells;
}
