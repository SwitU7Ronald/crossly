/// Supported chart export file formats.
enum ExportFormat {
  pdf(
    extension: '.pdf',
    label: 'PDF (.pdf)',
    description: 'Best for printing & crafting — vector grid with color legend',
    mimeType: 'application/pdf',
  ),
  png(
    extension: '.png',
    label: 'PNG (.png)',
    description: 'Highest-quality lossless image for sharing & viewing',
    mimeType: 'image/png',
  ),
  svg(
    extension: '.svg',
    label: 'SVG (.svg)',
    description: 'Infinite-resolution vector graphics for design tools',
    mimeType: 'image/svg+xml',
  ),
  json(
    extension: '.sws.json',
    label: 'Project (.sws.json)',
    description: 'Save full project state to re-open and edit later',
    mimeType: 'application/json',
  );

  const ExportFormat({
    required this.extension,
    required this.label,
    required this.description,
    required this.mimeType,
  });

  final String extension;
  final String label;
  final String description;
  final String mimeType;
}
