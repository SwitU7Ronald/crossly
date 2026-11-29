import 'dart:collection';

import 'package:material_ui/material_ui.dart';

import '../models/craft_palette.dart';

/// Read-only source of stitch color usage statistics for the active chart.
abstract interface class ColorUsageProvider implements Listenable {
  int get paintedCount;

  Map<Color, int> get colorCounts;
}

/// Manages active stitch color selection and custom/recent solid swatches.
class ColorPaletteRepository extends ChangeNotifier {
  ColorPaletteRepository({Color? initialColor})
    : _activeColor = ChartPalette.forceOpaque(
        initialColor ?? const Color(0xFF334E68),
      );

  /// Maximum number of recent/custom solid swatches kept.
  static const int maxCustomColors = 16;

  Color _activeColor;
  final List<Color> _customColors = <Color>[];

  /// Currently selected solid opaque color (`alpha == 0xFF`).
  Color get activeColor => _activeColor;

  /// Recent/custom solid opaque swatches selected outside or added by the user.
  List<Color> get customColors => UnmodifiableListView<Color>(_customColors);

  /// Sets the active solid color, strictly forcing full opacity (`alpha == 0xFF`).
  /// When [saveToCustom] is true and the color is not already in [ChartPalette.colors],
  /// it is also recorded at the front of [customColors].
  void setActiveColor(Color color, {bool saveToCustom = false}) {
    final Color opaque = ChartPalette.forceOpaque(color);
    bool changed = _activeColor != opaque;
    _activeColor = opaque;
    if (saveToCustom && !ChartPalette.containsColor(opaque)) {
      if (_recordCustomColor(opaque)) {
        changed = true;
      }
    }
    if (changed) {
      notifyListeners();
    }
  }

  /// Whether [color] (forced opaque) is currently saved in [customColors].
  bool containsCustomColor(Color color) {
    return _customColors.contains(ChartPalette.forceOpaque(color));
  }

  /// Adds a solid opaque color to [customColors] without duplicates.
  void addCustomColor(Color color) {
    final Color opaque = ChartPalette.forceOpaque(color);
    if (_recordCustomColor(opaque)) {
      notifyListeners();
    }
  }

  /// Removes a solid opaque color from [customColors] if present.
  void removeCustomColor(Color color) {
    final Color opaque = ChartPalette.forceOpaque(color);
    if (_customColors.remove(opaque)) {
      notifyListeners();
    }
  }

  /// Removes all saved custom colors.
  void clearCustomColors() {
    if (_customColors.isEmpty) {
      return;
    }
    _customColors.clear();
    notifyListeners();
  }

  /// Appends imported custom colors while preserving [maxCustomColors] capacity.
  void importCustomColors(Iterable<Color> colors) {
    bool changed = false;
    for (final Color color in colors) {
      final Color opaque = ChartPalette.forceOpaque(color);
      if (!_customColors.contains(opaque)) {
        _customColors.add(opaque);
        if (_customColors.length > maxCustomColors) {
          _customColors.removeAt(0);
        }
        changed = true;
      }
    }
    if (changed) {
      notifyListeners();
    }
  }

  bool _recordCustomColor(Color opaque) {
    if (_customColors.isNotEmpty && _customColors.first == opaque) {
      return false;
    }
    _customColors.remove(opaque);
    _customColors.insert(0, opaque);
    if (_customColors.length > maxCustomColors) {
      _customColors.removeLast();
    }
    return true;
  }
}
