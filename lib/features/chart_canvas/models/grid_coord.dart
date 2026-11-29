import 'package:material_ui/material_ui.dart';

/// Zero-based row and column coordinate inside the chart grid.
@immutable
class GridCoord {
  const GridCoord(this.row, this.col);

  final int row;
  final int col;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is GridCoord && other.row == row && other.col == col);
  }

  @override
  int get hashCode => Object.hash(row, col);

  @override
  String toString() => 'GridCoord(row: $row, col: $col)';
}
