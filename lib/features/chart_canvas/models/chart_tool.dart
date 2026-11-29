/// Interactive canvas tools in Crossly.
enum ChartTool {
  paint('Paint', 'B'),
  erase('Eraser', 'E'),
  fill('Fill', 'G'),
  pan('Pan', 'H');

  const ChartTool(this.label, this.shortcut);

  /// Tool name shown in tooltips and buttons.
  final String label;

  /// Single-letter keyboard shortcut hint.
  final String shortcut;
}
