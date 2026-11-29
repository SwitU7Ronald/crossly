import '../../../core/constants/app_constants.dart';

/// User-configurable options when exporting a chart file.
class ExportSettings {
  const ExportSettings({
    this.fileName = AppConstants.defaultChartFileName,
    this.includeDimensions = true,
    this.includeGridSettings = true,
    this.includeCustomPalette = true,
    this.prettyPrint = true,
  });

  final String fileName;
  final bool includeDimensions;
  final bool includeGridSettings;
  final bool includeCustomPalette;
  final bool prettyPrint;

  ExportSettings copyWith({
    String? fileName,
    bool? includeDimensions,
    bool? includeGridSettings,
    bool? includeCustomPalette,
    bool? prettyPrint,
  }) {
    return ExportSettings(
      fileName: fileName ?? this.fileName,
      includeDimensions: includeDimensions ?? this.includeDimensions,
      includeGridSettings: includeGridSettings ?? this.includeGridSettings,
      includeCustomPalette: includeCustomPalette ?? this.includeCustomPalette,
      prettyPrint: prettyPrint ?? this.prettyPrint,
    );
  }
}
