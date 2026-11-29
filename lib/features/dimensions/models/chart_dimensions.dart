import 'package:material_ui/material_ui.dart';

import '../../../core/models/measurement_unit.dart';
import '../../../core/utils/measurement_utils.dart';
import 'chart_orientation.dart';

/// Physical chart dimensions in the selected [MeasurementUnit] and derived integer box counts.
@immutable
class ChartDimensions {
  const ChartDimensions({
    this.width = defaultWidth,
    this.height = defaultHeight,
    this.boxSize = defaultBoxSize,
    this.unit = MeasurementUnit.inches,
    this.orientation = ChartOrientation.portrait,
  });

  /// Maximum allowed boxes along a single grid axis to keep Web painting responsive.
  static const int maxAxis = MeasurementUtils.defaultMaxAxis;

  static const double defaultWidth = 60.0;
  static const double defaultHeight = 60.0;
  static const double defaultBoxSize = 1.0;

  /// Requested physical width in [unit].
  final double width;

  /// Requested physical height in [unit].
  final double height;

  /// Physical width/height of a single square stitch/weaving box in [unit].
  final double boxSize;

  /// Active measurement unit (`in` or `cm`).
  final MeasurementUnit unit;

  /// Current chart orientation.
  final ChartOrientation orientation;

  /// Unclamped column count computed from `width / boxSize`.
  int get rawColumns => MeasurementUtils.calculateRawGridCount(width, boxSize);

  /// Unclamped row count computed from `height / boxSize`.
  int get rawRows => MeasurementUtils.calculateRawGridCount(height, boxSize);

  /// Active integer column count clamped to `[1, maxAxis]`.
  int get columns => rawColumns.clamp(1, maxAxis);

  /// Active integer row count clamped to `[1, maxAxis]`.
  int get rows => rawRows.clamp(1, maxAxis);

  /// Total number of boxes (`columns * rows`).
  int get totalBoxes => columns * rows;

  /// Actual grid width in [unit] (`columns * boxSize`).
  double get actualWidth => columns * boxSize;

  /// Actual grid height in [unit] (`rows * boxSize`).
  double get actualHeight => rows * boxSize;

  /// Actual grid width converted to inches (`actualWidth` in `in`).
  double get actualWidthInches =>
      MeasurementUtils.convertLength(actualWidth, unit, MeasurementUnit.inches);

  /// Actual grid height converted to inches (`actualHeight` in `in`).
  double get actualHeightInches => MeasurementUtils.convertLength(
    actualHeight,
    unit,
    MeasurementUnit.inches,
  );

  /// Single grid box side converted to inches.
  double get boxSizeInches =>
      MeasurementUtils.convertLength(boxSize, unit, MeasurementUnit.inches);

  /// Whether the requested column count fell outside `[1, maxAxis]`.
  bool get columnsClamped => rawColumns < 1 || rawColumns > maxAxis;

  /// Whether the requested row count fell outside `[1, maxAxis]`.
  bool get rowsClamped => rawRows < 1 || rawRows > maxAxis;

  /// Whether either axis was clamped to `[1, maxAxis]`.
  bool get wasClamped => columnsClamped || rowsClamped;

  /// Whether either axis exceeded [maxAxis].
  bool get wasClampedHigh => rawColumns > maxAxis || rawRows > maxAxis;

  /// Whether either axis was smaller than 1 full box and clamped up to 1.
  bool get wasClampedLow => rawColumns < 1 || rawRows < 1;

  /// Aspect ratio of the actual charted area (`width / height`).
  double get aspectRatio => actualHeight > 0 ? actualWidth / actualHeight : 1.0;

  /// Converts physical lengths and box size accurately into [target] unit.
  ChartDimensions convertedTo(MeasurementUnit target) {
    if (target == unit) {
      return this;
    }
    return ChartDimensions(
      width: MeasurementUtils.convertLength(width, unit, target),
      height: MeasurementUtils.convertLength(height, unit, target),
      boxSize: MeasurementUtils.convertLength(boxSize, unit, target),
      unit: target,
      orientation: orientation,
    );
  }

  ChartDimensions copyWith({
    double? width,
    double? height,
    double? boxSize,
    MeasurementUnit? unit,
    ChartOrientation? orientation,
  }) {
    return ChartDimensions(
      width: width ?? this.width,
      height: height ?? this.height,
      boxSize: boxSize ?? this.boxSize,
      unit: unit ?? this.unit,
      orientation: orientation ?? this.orientation,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ChartDimensions &&
            other.width == width &&
            other.height == height &&
            other.boxSize == boxSize &&
            other.unit == unit &&
            other.orientation == orientation);
  }

  @override
  int get hashCode => Object.hash(width, height, boxSize, unit, orientation);

  @override
  String toString() =>
      'ChartDimensions(${columns}x$rows, W=$width ${unit.symbol}, H=$height ${unit.symbol}, box=$boxSize ${unit.symbol}, $orientation)';
}
