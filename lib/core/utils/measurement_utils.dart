import '../models/measurement_unit.dart';

/// Shared unit conversion, grid box calculation, and number formatting helpers.
abstract final class MeasurementUtils {
  /// Exact international inch-to-centimeter conversion factor.
  static const double cmPerInch = 2.54;

  /// Base logical pixels per physical inch at `100%` (`1.0x`) canvas zoom.
  static const double basePixelsPerInch = 80.0;

  /// Maximum allowed grid boxes along a single axis for browser memory safety.
  static const int defaultMaxAxis = 2000;

  /// Converts [value] accurately between [from] and [to] measurement units.
  static double convertLength(
    double value,
    MeasurementUnit from,
    MeasurementUnit to,
  ) {
    if (!value.isFinite || from == to) {
      return value;
    }
    if (from == MeasurementUnit.inches && to == MeasurementUnit.centimeters) {
      return value * cmPerInch;
    }
    return value / cmPerInch;
  }

  /// Safe upper sentinel returned when `length / boxSize` exceeds representable grid counts.
  static const int maxOverflowGridCount = 1000000000;

  /// Computes the raw integer grid count for [length] divided by [boxSize],
  /// accounting for IEEE-754 floating-point precision boundaries (e.g. 0.3 / 0.1)
  /// and guarding against double overflow.
  static int calculateRawGridCount(double length, double boxSize) {
    if (!length.isFinite || !boxSize.isFinite || length <= 0 || boxSize <= 0) {
      return 1;
    }
    final double ratio = length / boxSize + 1e-9;
    if (!ratio.isFinite || ratio >= maxOverflowGridCount) {
      return maxOverflowGridCount;
    }
    return ratio.floor();
  }

  /// Computes the integer grid box count clamped to `[1, maxAxis]`.
  static int calculateGridCount(
    double length,
    double boxSize, {
    int maxAxis = defaultMaxAxis,
  }) {
    return calculateRawGridCount(length, boxSize).clamp(1, maxAxis);
  }

  /// Parses a finite positive decimal string; returns `null` if invalid or `<= 0`.
  static double? parsePositiveNumber(String raw) {
    final String trimmed = raw.trim().replaceAll(',', '.');
    if (trimmed.isEmpty) {
      return null;
    }
    final double? parsed = double.tryParse(trimmed);
    if (parsed == null || !parsed.isFinite || parsed <= 0) {
      return null;
    }
    return parsed;
  }

  /// Validates a physical [width] or [height] against [boxSize] and [maxAxis].
  static String? validateLength(
    double? value, {
    required double boxSize,
    required MeasurementUnit unit,
    required String label,
    int maxAxis = defaultMaxAxis,
    bool isEmpty = false,
  }) {
    if (isEmpty) {
      return 'Enter $label (${unit.symbol})';
    }
    if (value == null || !value.isFinite || value <= 0) {
      return '$label must be > 0${unit.suffix}';
    }
    if (value + 1e-9 < boxSize) {
      return 'Min ${formatWithUnit(boxSize, unit)} (1 box)';
    }
    if (calculateRawGridCount(value, boxSize) > maxAxis) {
      final double maxLen = boxSize * maxAxis;
      return 'Max $maxAxis boxes (≤ ${formatWithUnit(maxLen, unit)})';
    }
    return null;
  }

  /// Validates [boxSize] against [width], [height], and [maxAxis].
  static String? validateBoxSize(
    double? value, {
    required double width,
    required double height,
    required MeasurementUnit unit,
    int maxAxis = defaultMaxAxis,
    bool isEmpty = false,
  }) {
    if (isEmpty) {
      return 'Enter box size (${unit.symbol})';
    }
    if (value == null || !value.isFinite || value <= 0) {
      return 'Box size must be > 0${unit.suffix}';
    }
    final double minSide = width < height ? width : height;
    if (value - 1e-9 > minSide) {
      return 'Max ${formatWithUnit(minSide, unit)}';
    }
    if (calculateRawGridCount(width, value) > maxAxis ||
        calculateRawGridCount(height, value) > maxAxis) {
      return 'Too small: max $maxAxis boxes/side';
    }
    return null;
  }

  /// Validates a chart export file base name across desktop and mobile web.
  static String? validateFileName(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'Enter a file name';
    }
    if (RegExp(r'[\\/:*?"<>|\x00-\x1F]').hasMatch(trimmed)) {
      return r'Avoid \ / : * ? " < > |';
    }
    if (RegExp(r'^\.+$').hasMatch(trimmed)) {
      return 'File name cannot be only dots';
    }
    if (trimmed.length > 100) {
      return 'Keep file name under 100 characters';
    }
    return null;
  }

  /// Formats a physical measurement in [unit], preserving up to [maxDecimals]
  /// significant decimal places (e.g. `0.508` cm) without trailing noise.
  static String formatLength(
    double value,
    MeasurementUnit unit, {
    int? minDecimals,
    int maxDecimals = 4,
  }) {
    if (!value.isFinite) {
      return '0';
    }
    final int minDec = minDecimals ?? 1;
    final String fixed = value.toStringAsFixed(maxDecimals);
    final int dotIndex = fixed.indexOf('.');
    if (dotIndex < 0) {
      return fixed;
    }
    int end = fixed.length;
    while (end > dotIndex + 1 + minDec && fixed[end - 1] == '0') {
      end--;
    }
    if (minDec == 0 && end == dotIndex + 1) {
      end = dotIndex;
    }
    return fixed.substring(0, end);
  }

  /// Formats [value] followed by its active unit suffix (`"` or ` cm`).
  static String formatWithUnit(
    double value,
    MeasurementUnit unit, {
    int? minDecimals,
    int maxDecimals = 4,
  }) {
    final String formatted = formatLength(
      value,
      unit,
      minDecimals: minDecimals,
      maxDecimals: maxDecimals,
    );
    return '$formatted${unit.suffix}';
  }

  /// Formats an integer stitch/box count with thousands separators (e.g. `1,200`).
  static String formatBoxCount(int count) {
    final String digits = count.toString();
    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }
}
