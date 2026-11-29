/// Counting interval for bold major grid lines across the chart.
enum MajorGridInterval {
  every5(5, 'Every 5'),
  every10(10, 'Every 10'),
  none(0, 'Off');

  const MajorGridInterval(this.interval, this.label);

  /// Number of grid boxes between major lines, or `0` when disabled.
  final int interval;

  /// UI display label.
  final String label;

  /// Alias for [interval].
  int get step => interval;

  /// Whether major counting lines are shown.
  bool get isEnabled => interval > 0;
}
