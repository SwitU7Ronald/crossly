/// Measurement units supported for physical chart dimensions and box sizing.
enum MeasurementUnit {
  inches('in', 'Inches (in)', '"'),
  centimeters('cm', 'Centimeters (cm)', ' cm');

  const MeasurementUnit(this.symbol, this.label, this.suffix);

  /// Short unit code (`in` or `cm`).
  final String symbol;

  /// Full selector label (`Inches (in)` or `Centimeters (cm)`).
  final String label;

  /// Compact suffix appended directly to formatted values (`"` or ` cm`).
  final String suffix;
}
