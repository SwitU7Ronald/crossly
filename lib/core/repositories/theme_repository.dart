import 'package:material_ui/material_ui.dart';

import '../constants/app_constants.dart';
import '../utils/web_storage_utils.dart';

/// Manages and persists the active [ThemeMode] across sessions.
class ThemeRepository extends ChangeNotifier {
  ThemeRepository({ThemeMode? initialThemeMode})
    : _themeMode = initialThemeMode ?? loadSavedThemeMode();

  ThemeMode _themeMode;

  /// Active theme mode (`light`, `dark`, or `system`).
  ThemeMode get themeMode => _themeMode;

  /// Whether dark mode is currently effective for [context].
  bool isDarkMode(BuildContext context) {
    return switch (_themeMode) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system =>
        MediaQuery.platformBrightnessOf(context) == Brightness.dark,
    };
  }

  /// Toggles between light and dark theme modes and persists the choice.
  void toggleTheme(BuildContext context) {
    final bool currentlyDark = isDarkMode(context);
    setThemeMode(currentlyDark ? ThemeMode.light : ThemeMode.dark);
  }

  /// Sets [mode] and persists it in browser storage.
  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) {
      return;
    }
    _themeMode = mode;
    saveThemeMode(mode);
    notifyListeners();
  }

  /// Loads the persisted [ThemeMode] from `localStorage`, defaulting to [ThemeMode.system].
  static ThemeMode loadSavedThemeMode() {
    return switch (WebStorageUtils.getItem(AppConstants.themeModeStorageKey)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  /// Persists [mode] in `localStorage`.
  static void saveThemeMode(ThemeMode mode) {
    final String value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    WebStorageUtils.setItem(AppConstants.themeModeStorageKey, value);
  }
}
