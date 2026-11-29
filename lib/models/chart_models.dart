import 'package:material_ui/material_ui.dart';

import '../utils/measurement_utils.dart';

export '../utils/measurement_utils.dart'
    show MeasurementUnit, MeasurementUtils;

/// Orientation of the physical cross-stitch cloth or weaving frame.
enum ChartOrientation {
  portrait('Vertical (Portrait)', 'Portrait'),
  landscape('Horizontal (Landscape)', 'Landscape');

  const ChartOrientation(this.label, this.shortLabel);

  /// Full display label used in selectors.
  final String label;

  /// Compact badge label used in status bars.
  final String shortLabel;
}

/// Counting interval for bold major grid lines across the chart.
enum MajorGridInterval {
  every5(5, 'Every 5'),
  every10(10, 'Every 10'),
  none(0, 'Off');

  const MajorGridInterval(this.interval, this.label);

  /// Number of grid boxes between major lines, or `0` when disabled.
  final int interval;

  /// UI display label.
  final String label;

  /// Alias for [interval].
  int get step => interval;

  /// Whether major counting lines are shown.
  bool get isEnabled => interval > 0;
}

/// Interactive canvas tools in Crossly.
enum ChartTool {
  paint('Paint', 'B'),
  erase('Eraser', 'E'),
  fill('Fill', 'G'),
  pan('Pan', 'H');

  const ChartTool(this.label, this.shortcut);

  /// Tool name shown in tooltips and buttons.
  final String label;

  /// Single-letter keyboard shortcut hint.
  final String shortcut;
}

/// Zero-based row and column coordinate inside the chart grid.
@immutable
class GridCoord {
  const GridCoord(this.row, this.col);

  final int row;
  final int col;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is GridCoord && other.row == row && other.col == col);
  }

  @override
  int get hashCode => Object.hash(row, col);

  @override
  String toString() => 'GridCoord(row: $row, col: $col)';
}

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
  int get rawColumns =>
      MeasurementUtils.calculateRawGridCount(width, boxSize);

  /// Unclamped row count computed from `height / boxSize`.
  int get rawRows =>
      MeasurementUtils.calculateRawGridCount(height, boxSize);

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
  double get actualWidthInches => MeasurementUtils.convertLength(
    actualWidth,
    unit,
    MeasurementUnit.inches,
  );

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
      width: MeasurementUtils.convertLength(
        width,
        unit,
        target,
      ),
      height: MeasurementUtils.convertLength(
        height,
        unit,
        target,
      ),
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
  int get hashCode => Object.hash(
    width,
    height,
    boxSize,
    unit,
    orientation,
  );

  @override
  String toString() =>
      'ChartDimensions(${columns}x$rows, W=$width ${unit.symbol}, H=$height ${unit.symbol}, box=$boxSize ${unit.symbol}, $orientation)';
}

/// Named craft floss / yarn solid color swatch.
@immutable
class NamedCraftColor {
  const NamedCraftColor({required this.name, required this.color});

  final String name;
  final Color color;
}

/// Curated solid opaque craft floss & weaving yarn palette plus hex utilities.
abstract final class ChartPalette {
  /// Standard 28-color palette of solid opaque (`0xFF......`) common colors.
  static const List<NamedCraftColor> colors = <NamedCraftColor>[
    // Neutrals
    NamedCraftColor(name: 'White', color: Color(0xFFFFFFFF)),
    NamedCraftColor(name: 'Light Gray', color: Color(0xFFD3D3D3)),
    NamedCraftColor(name: 'Gray', color: Color(0xFF808080)),
    NamedCraftColor(name: 'Dark Gray', color: Color(0xFF404040)),
    NamedCraftColor(name: 'Black', color: Color(0xFF000000)),
    // Reds & Pinks
    NamedCraftColor(name: 'Red', color: Color(0xFFFF0000)),
    NamedCraftColor(name: 'Dark Red', color: Color(0xFF8B0000)),
    NamedCraftColor(name: 'Pink', color: Color(0xFFFFC0CB)),
    NamedCraftColor(name: 'Hot Pink', color: Color(0xFFFF69B4)),
    NamedCraftColor(name: 'Coral', color: Color(0xFFFF7F50)),
    // Oranges & Yellows
    NamedCraftColor(name: 'Orange', color: Color(0xFFFFA500)),
    NamedCraftColor(name: 'Dark Orange', color: Color(0xFFFF8C00)),
    NamedCraftColor(name: 'Gold', color: Color(0xFFFFD700)),
    NamedCraftColor(name: 'Yellow', color: Color(0xFFFFFF00)),
    NamedCraftColor(name: 'Light Yellow', color: Color(0xFFFFFFE0)),
    // Greens
    NamedCraftColor(name: 'Lime', color: Color(0xFF00FF00)),
    NamedCraftColor(name: 'Green', color: Color(0xFF008000)),
    NamedCraftColor(name: 'Dark Green', color: Color(0xFF006400)),
    NamedCraftColor(name: 'Teal', color: Color(0xFF008080)),
    NamedCraftColor(name: 'Cyan', color: Color(0xFF00FFFF)),
    // Blues & Purples
    NamedCraftColor(name: 'Sky Blue', color: Color(0xFF87CEEB)),
    NamedCraftColor(name: 'Blue', color: Color(0xFF0000FF)),
    NamedCraftColor(name: 'Navy', color: Color(0xFF000080)),
    NamedCraftColor(name: 'Indigo', color: Color(0xFF4B0082)),
    NamedCraftColor(name: 'Purple', color: Color(0xFF800080)),
    NamedCraftColor(name: 'Magenta', color: Color(0xFFFF00FF)),
    // Browns
    NamedCraftColor(name: 'Brown', color: Color(0xFFA52A2A)),
    NamedCraftColor(name: 'Dark Brown', color: Color(0xFF5C4033)),
  ];

  /// Forces [color] into a canonical sRGB opaque color with `alpha == 0xFF`.
  static Color forceOpaque(Color color) {
    return Color(color.toARGB32() | 0xFF000000);
  }

  /// Formats [color] as a strict 6-digit uppercase `#RRGGBB` hex string.
  static String toHex(Color color) {
    final int rgb = color.toARGB32() & 0x00FFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  /// Parses a strict 6-digit `#RRGGBB` or `RRGGBB` string into a solid opaque [Color].
  /// Returns `null` if the string is not an exact 6-digit hexadecimal RGB value.
  static Color? tryParseHex(String input) {
    String cleaned = input.trim();
    if (cleaned.startsWith('#')) {
      cleaned = cleaned.substring(1);
    }
    if (cleaned.length != 6) {
      return null;
    }
    final int? rgb = int.tryParse(cleaned, radix: 16);
    if (rgb == null || !RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(cleaned)) {
      return null;
    }
    return Color(0xFF000000 | rgb);
  }

  /// Returns the palette color name for [color] if it matches one of [colors].
  static String? nameFor(Color color) {
    final int argb = forceOpaque(color).toARGB32();
    for (final NamedCraftColor item in colors) {
      if (item.color.toARGB32() == argb) {
        return item.name;
      }
    }
    return null;
  }

  /// Returns whether [color] is in the curated [colors] list.
  static bool containsColor(Color color) => nameFor(color) != null;
}
