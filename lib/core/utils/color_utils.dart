import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Shared solid-color, hex formatting/parsing, and contrast helpers.
abstract final class ColorUtils {
  /// Forces [color] into a canonical sRGB opaque color with `alpha == 0xFF`.
  static Color forceOpaque(Color color) {
    return Color(color.toARGB32() | 0xFF000000);
  }

  /// Formats [color] as a strict 6-digit uppercase `#RRGGBB` hex string.
  static String toHex(Color color) {
    final int rgb = color.toARGB32() & 0x00FFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  /// Formats [color] as an 8-digit uppercase `#AARRGGBB` hex string.
  static String toArgbHex(Color color) {
    final int argb = color.toARGB32();
    return '#${argb.toRadixString(16).padLeft(8, '0').toUpperCase()}';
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

  /// Parses either a 6-digit `#RRGGBB` or 8-digit `#AARRGGBB` hex string into
  /// a solid opaque [Color], or returns `null` if invalid.
  static Color? tryParseFlexibleHex(String hex) {
    final String cleaned = hex.trim().replaceFirst('#', '');
    if (cleaned.length == 6 && RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(cleaned)) {
      final int? rgb = int.tryParse(cleaned, radix: 16);
      if (rgb == null) {
        return null;
      }
      return Color(0xFF000000 | rgb);
    }
    if (cleaned.length == 8 && RegExp(r'^[0-9a-fA-F]{8}$').hasMatch(cleaned)) {
      final int? argb = int.tryParse(cleaned, radix: 16);
      if (argb == null) {
        return null;
      }
      return forceOpaque(Color(argb));
    }
    return null;
  }

  /// Returns an unmodifiable list of unique opaque [Color] values preserving
  /// first-seen order.
  static List<Color> deduplicateOpaque(Iterable<Color> colors) {
    final Set<int> seen = <int>{};
    final List<Color> result = <Color>[];
    for (final Color color in colors) {
      final Color opaque = forceOpaque(color);
      if (seen.add(opaque.toARGB32())) {
        result.add(opaque);
      }
    }
    if (result.isEmpty) {
      return const <Color>[];
    }
    return List<Color>.unmodifiable(result);
  }

  /// Computes WCAG relative luminance for [color].
  static double relativeLuminance(Color color) {
    final int argb = color.toARGB32();
    final double r = _linearizeChannel(((argb >> 16) & 0xFF) / 255.0);
    final double g = _linearizeChannel(((argb >> 8) & 0xFF) / 255.0);
    final double b = _linearizeChannel((argb & 0xFF) / 255.0);
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
  }

  /// Computes WCAG contrast ratio between [a] and [b].
  static double contrastRatio(Color a, Color b) {
    final double la = relativeLuminance(a);
    final double lb = relativeLuminance(b);
    final double hi = math.max(la, lb);
    final double lo = math.min(la, lb);
    return (hi + 0.05) / (lo + 0.05);
  }

  static double _linearizeChannel(double v) {
    return v <= 0.03928
        ? v / 12.92
        : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  }
}
