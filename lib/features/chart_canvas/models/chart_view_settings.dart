import 'cell_count_mode.dart';
import 'major_grid_interval.dart';

/// Immutable snapshot of all user-configurable canvas view options.
class ChartViewSettings {
  const ChartViewSettings({
    this.showMajorNumbers = true,
    this.showSingleNumbers = true,
    this.showGridBorders = true,
    this.majorGridInterval = MajorGridInterval.none,
    this.cellCountMode = CellCountMode.off,
  });

  final bool showMajorNumbers;
  final bool showSingleNumbers;
  final bool showGridBorders;
  final MajorGridInterval majorGridInterval;
  final CellCountMode cellCountMode;

  /// Whether any row/column coordinate numbers are visible on canvas rulers.
  bool get showLayoutNumbers => showMajorNumbers || showSingleNumbers;

  /// Human-readable label summarizing which ruler numbers are visible.
  String get rulerNumbersLabel => describeRulerNumbers(
    showMajorNumbers: showMajorNumbers,
    showSingleNumbers: showSingleNumbers,
  );

  /// Formats a concise label describing ruler number visibility flags.
  static String describeRulerNumbers({
    required bool showMajorNumbers,
    required bool showSingleNumbers,
  }) {
    if (showMajorNumbers && showSingleNumbers) {
      return 'Major & Box';
    }
    if (showMajorNumbers) {
      return 'Major only';
    }
    if (showSingleNumbers) {
      return 'Box only';
    }
    return 'Hidden';
  }

  ChartViewSettings copyWith({
    bool? showMajorNumbers,
    bool? showSingleNumbers,
    bool? showGridBorders,
    MajorGridInterval? majorGridInterval,
    CellCountMode? cellCountMode,
  }) {
    return ChartViewSettings(
      showMajorNumbers: showMajorNumbers ?? this.showMajorNumbers,
      showSingleNumbers: showSingleNumbers ?? this.showSingleNumbers,
      showGridBorders: showGridBorders ?? this.showGridBorders,
      majorGridInterval: majorGridInterval ?? this.majorGridInterval,
      cellCountMode: cellCountMode ?? this.cellCountMode,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ChartViewSettings &&
        other.showMajorNumbers == showMajorNumbers &&
        other.showSingleNumbers == showSingleNumbers &&
        other.showGridBorders == showGridBorders &&
        other.majorGridInterval == majorGridInterval &&
        other.cellCountMode == cellCountMode;
  }

  @override
  int get hashCode => Object.hash(
    showMajorNumbers,
    showSingleNumbers,
    showGridBorders,
    majorGridInterval,
    cellCountMode,
  );
}
