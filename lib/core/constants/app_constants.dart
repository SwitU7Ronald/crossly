/// Application-wide constants for Crossly.
abstract final class AppConstants {
  static const String appName = 'Crossly';
  static const String appVersion = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: 'v1.0.6',
  );
  static const String defaultChartFileName = 'stitch-weave-chart';

  static const String autosaveChartStorageKey = 'crossly_autosave_chart_v1';
  static const String themeModeStorageKey = 'crossly_theme_mode_v1';

  static const String chartFileFormatId = 'stitch_weave_studio';
  static const int chartFileFormatVersion = 1;
  static const String chartFileExtension = '.sws.json';
}
