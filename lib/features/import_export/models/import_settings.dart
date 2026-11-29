/// User-configurable options when importing a chart file.
class ImportSettings {
  const ImportSettings({
    this.applyDimensions = true,
    this.applyGridSettings = true,
    this.importCustomPalette = true,
    this.replaceExistingCells = true,
  });

  final bool applyDimensions;
  final bool applyGridSettings;
  final bool importCustomPalette;
  final bool replaceExistingCells;

  ImportSettings copyWith({
    bool? applyDimensions,
    bool? applyGridSettings,
    bool? importCustomPalette,
    bool? replaceExistingCells,
  }) {
    return ImportSettings(
      applyDimensions: applyDimensions ?? this.applyDimensions,
      applyGridSettings: applyGridSettings ?? this.applyGridSettings,
      importCustomPalette: importCustomPalette ?? this.importCustomPalette,
      replaceExistingCells: replaceExistingCells ?? this.replaceExistingCells,
    );
  }
}
