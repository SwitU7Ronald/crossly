/// Direction for displaying consecutive same-color run counts inside painted cells.
enum CellCountMode {
  off('Off', 'Hides consecutive color counts inside cells'),
  vertical(
    'Vertical',
    'Counts consecutive same-color cells down each column',
  ),
  horizontal(
    'Horizontal',
    'Counts consecutive same-color cells across each row',
  );

  const CellCountMode(this.label, this.description);

  /// User-facing segmented option label.
  final String label;

  /// Concise description shown in View Options.
  final String description;
}
