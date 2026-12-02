import 'dart:js_interop';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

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

  /// Synchronizes browser `<meta name="theme-color">` and root document colors
  /// with the effective [isDark] brightness.
  static void syncBrowserTheme({required bool isDark}) {
    if (!kIsWeb) {
      return;
    }
    try {
      final String themeColor = isDark ? '#15181E' : '#F6F2EA';
      final String themeAttr = isDark ? 'dark' : 'light';
      final web.Element? root = web.document.documentElement;
      root?.setAttribute('data-theme', themeAttr);
      if (root != null && root.isA<web.HTMLElement>()) {
        (root as web.HTMLElement).style
          ..backgroundColor = themeColor
          ..colorScheme = themeAttr;
      }
      final web.HTMLElement? body = web.document.body;
      if (body != null) {
        body.style.backgroundColor = themeColor;
      }
      final web.Element? meta =
          web.document.getElementById('crossly-theme-color') ??
          web.document.querySelector('meta[name="theme-color"]');
      if (meta != null) {
        meta.setAttribute('content', themeColor);
      } else if (web.document.head != null) {
        final web.HTMLMetaElement created =
            (web.document.createElement('meta') as web.HTMLMetaElement)
              ..id = 'crossly-theme-color'
              ..name = 'theme-color'
              ..content = themeColor;
        web.document.head!.appendChild(created);
      }
    } catch (_) {
      // Ignore DOM sync failures in non-browser or restricted environments.
    }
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
