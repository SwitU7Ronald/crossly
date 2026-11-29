import 'package:flutter/foundation.dart';

import '../../../core/models/measurement_unit.dart';
import '../models/chart_dimensions.dart';
import '../models/chart_orientation.dart';

/// Reactive contract for reading and mutating chart physical dimensions,
/// measurement units, and orientation.
abstract interface class DimensionsRepository implements Listenable {
  ChartDimensions get dimensions;

  MeasurementUnit get unit;

  void setMeasurementUnit(MeasurementUnit unit);

  void updateDimensions({double? width, double? height, double? boxSize});

  void setOrientation(ChartOrientation orientation);
}
