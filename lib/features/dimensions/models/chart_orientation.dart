/// Orientation of the physical cross-stitch cloth or weaving frame.
enum ChartOrientation {
  portrait('Vertical (Portrait)', 'Portrait'),
  landscape('Horizontal (Landscape)', 'Landscape');

  const ChartOrientation(this.label, this.shortLabel);

  /// Full display label used in selectors.
  final String label;

  /// Compact badge label used in status bars.
  final String shortLabel;
}
