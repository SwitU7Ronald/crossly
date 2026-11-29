/// Measurement units supported for physical chart dimensions and box sizing.
enum MeasurementUnit {
  inches('in', 'Inches (in)', '"'),
  centimeters('cm', 'Centimeters (cm)', ' cm');

  const MeasurementUnit(this.symbol, this.label, this.suffix);

  /// Short unit code (`in` or `cm`).
  final String symbol;

  /// Full selector label (`Inches (in)` or `Centimeters (cm)`).
  final String label;

  /// Compact suffix appended directly to formatted values (`"` or ` cm`).
  final String suffix;
}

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

  /// Computes the raw integer grid count for [length] divided by [boxSize],
  /// accounting for IEEE-754 floating-point precision boundaries (e.g. 0.3 / 0.1).
  static int calculateRawGridCount(double length, double boxSize) {
    if (!length.isFinite || !boxSize.isFinite || length <= 0 || boxSize <= 0) {
      return 1;
    }
    return (length / boxSize + 1e-9).floor();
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
    final String trimmed = raw.trim();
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
  }) {
    if (value == null || !value.isFinite || value <= 0) {
      return '$label must be > 0${unit.suffix}';
    }
    if (value + 1e-9 < boxSize) {
      return 'Must be ≥ box size (${formatWithUnit(boxSize, unit)})';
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
  }) {
    if (value == null || !value.isFinite || value <= 0) {
      return 'Box size must be > 0${unit.suffix}';
    }
    final double minSide = width < height ? width : height;
    if (value - 1e-9 > minSide) {
      return 'Must be ≤ ${formatWithUnit(minSide, unit)}';
    }
    if (calculateRawGridCount(width, value) > maxAxis ||
        calculateRawGridCount(height, value) > maxAxis) {
      return 'Too small: exceeds $maxAxis boxes/side';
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
