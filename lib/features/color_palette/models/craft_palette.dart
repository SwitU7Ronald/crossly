import 'package:material_ui/material_ui.dart';

import '../../../core/utils/color_utils.dart';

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
  static Color forceOpaque(Color color) => ColorUtils.forceOpaque(color);

  /// Formats [color] as a strict 6-digit uppercase `#RRGGBB` hex string.
  static String toHex(Color color) => ColorUtils.toHex(color);

  /// Parses a strict 6-digit `#RRGGBB` or `RRGGBB` string into a solid opaque [Color].
  /// Returns `null` if the string is not an exact 6-digit hexadecimal RGB value.
  static Color? tryParseHex(String input) => ColorUtils.tryParseHex(input);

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
