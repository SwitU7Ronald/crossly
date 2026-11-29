import 'package:web/web.dart' as web;

/// Safe wrapper over browser `localStorage` that degrades gracefully under
/// storage quota or privacy-mode restrictions.
abstract final class WebStorageUtils {
  static String? getItem(String key) {
    try {
      return web.window.localStorage.getItem(key);
    } catch (_) {
      return null;
    }
  }

  static void setItem(String key, String value) {
    try {
      web.window.localStorage.setItem(key, value);
    } catch (_) {
      // Ignore storage quota or privacy-mode errors gracefully.
    }
  }
}
