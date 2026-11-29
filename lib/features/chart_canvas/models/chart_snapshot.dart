import 'package:material_ui/material_ui.dart';

import '../../../core/models/measurement_unit.dart';
import '../../dimensions/models/chart_dimensions.dart';

/// Immutable undo/redo snapshot of chart dimensions and grid cells.
@immutable
class ChartSnapshot {
  const ChartSnapshot({required this.dimensions, required this.cells});

  final ChartDimensions dimensions;
  final List<Color?> cells;

  ChartSnapshot withUnit(MeasurementUnit target) {
    if (dimensions.unit == target) {
      return this;
    }
    return ChartSnapshot(
      dimensions: dimensions.convertedTo(target),
      cells: cells,
    );
  }
}
