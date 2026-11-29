import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import '../controllers/chart_controller.dart';
import 'chart_file_service.dart';

/// Persists each user's chart and theme preference locally in browser
/// `localStorage` so accidental tab closes or refreshes do not lose work.
class ChartStorageService {
  ChartStorageService._();

  static const String _chartKey = 'crossly_autosave_chart_v1';
  static const String _themeKey = 'crossly_theme_mode_v1';

  /// Saves the current chart state as compact JSON in `localStorage`.
  static void saveChart(ChartController controller) {
    try {
      final String json = ChartFileService.serialize(
        controller,
        const ExportSettings(prettyPrint: false),
      );
      web.window.localStorage.setItem(_chartKey, json);
    } catch (_) {
      // Ignore storage quota or privacy-mode errors gracefully.
    }
  }

  /// Restores the last auto-saved chart into [controller] if present and valid.
  static bool loadChart(ChartController controller) {
    try {
      final String? raw = web.window.localStorage.getItem(_chartKey);
      if (raw == null || raw.isEmpty) return false;
      final ImportedChartData data = ChartFileService.parse(raw);
      controller.applyImportedChart(data, const ImportSettings());
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Saves the user's [ThemeMode] preference in `localStorage`.
  static void saveThemeMode(ThemeMode mode) {
    try {
      final String value = switch (mode) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      };
      web.window.localStorage.setItem(_themeKey, value);
    } catch (_) {
      // Ignore storage errors gracefully.
    }
  }

  /// Loads the saved [ThemeMode], defaulting to [ThemeMode.system].
  static ThemeMode loadThemeMode() {
    try {
      return switch (web.window.localStorage.getItem(_themeKey)) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
    } catch (_) {
      return ThemeMode.system;
    }
  }
}
