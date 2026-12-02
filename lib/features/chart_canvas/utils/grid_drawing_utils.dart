import 'dart:collection';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/cell_count_mode.dart';

/// Pure grid traversal, run-counting, and cell-comparison helpers for chart operations.
abstract final class GridDrawingUtils {
  /// Walks a canonical Bresenham line between `(r0, c0)` and `(r1, c1)`,
  /// invoking [visitCell] on each visited coordinate.
  ///
  /// Canonicalizes endpoint order so A->B and B->A visit identical grid boxes on
  /// midpoint ties.
  static bool applyBresenhamLine({
    required int r0,
    required int c0,
    required int r1,
    required int c1,
    required int rows,
    required int columns,
    required bool Function(int row, int col) visitCell,
  }) {
    if ((r0 < 0 && r1 < 0) ||
        (r0 >= rows && r1 >= rows) ||
        (c0 < 0 && c1 < 0) ||
        (c0 >= columns && c1 >= columns)) {
      return false;
    }

    int x0 = c0;
    int y0 = r0;
    int x1 = c1;
    int y1 = r1;
    if (y0 > y1 || (y0 == y1 && x0 > x1)) {
      x0 = c1;
      y0 = r1;
      x1 = c0;
      y1 = r0;
    }

    final int dx = (x1 - x0).abs();
    final int sx = x0 < x1 ? 1 : -1;
    final int dy = -(y1 - y0).abs();
    final int sy = y0 < y1 ? 1 : -1;
    int err = dx + dy;

    bool changed = false;
    int steps = 0;
    final int maxSteps = math.max(4096, dx + (-dy) + 2);

    while (steps++ < maxSteps) {
      if (visitCell(y0, x0)) {
        changed = true;
      }
      if (x0 == x1 && y0 == y1) {
        break;
      }
      final int e2 = 2 * err;
      if (e2 >= dy) {
        if (x0 == x1) {
          break;
        }
        err += dy;
        x0 += sx;
      }
      if (e2 <= dx) {
        if (y0 == y1) {
          break;
        }
        err += dx;
        y0 += sy;
      }
    }

    return changed;
  }

  /// Iterative 4-connected BFS flood fill starting at `(startRow, startCol)`.
  /// Invokes [setCell] whenever a matching cell is replaced.
  static void floodFill({
    required int startRow,
    required int startCol,
    required int rows,
    required int columns,
    required List<Color?> cells,
    required Color replacement,
    required bool Function(int row, int col, Color color) setCell,
  }) {
    final Color? target = cells[startRow * columns + startCol];
    if (target == replacement) {
      return;
    }

    final ListQueue<int> queue = ListQueue<int>();
    final int startIndex = startRow * columns + startCol;
    setCell(startRow, startCol, replacement);
    queue.addLast(startIndex);

    while (queue.isNotEmpty) {
      final int idx = queue.removeFirst();
      final int r = idx ~/ columns;
      final int c = idx % columns;

      if (r > 0) {
        final int up = idx - columns;
        if (cells[up] == target) {
          setCell(r - 1, c, replacement);
          queue.addLast(up);
        }
      }
      if (r + 1 < rows) {
        final int down = idx + columns;
        if (cells[down] == target) {
          setCell(r + 1, c, replacement);
          queue.addLast(down);
        }
      }
      if (c > 0) {
        final int left = idx - 1;
        if (cells[left] == target) {
          setCell(r, c - 1, replacement);
          queue.addLast(left);
        }
      }
      if (c + 1 < columns) {
        final int right = idx + 1;
        if (cells[right] == target) {
          setCell(r, c + 1, replacement);
          queue.addLast(right);
        }
      }
    }
  }

  /// Compares two cell grids by exact opaque ARGB color equality.
  static bool cellsEqual(List<Color?> a, List<Color?> b) {
    if (identical(a, b)) {
      return true;
    }
    if (a.length != b.length) {
      return false;
    }
    for (int i = 0; i < a.length; i++) {
      if (a[i]?.toARGB32() != b[i]?.toARGB32()) {
        return false;
      }
    }
    return true;
  }

  /// Picks the smallest craft-friendly ruler interval (`>= preferredStep`)
  /// whose pixel/point distance meets [minSpacing].
  static int computeRulerLabelStep({
    required int preferredStep,
    required double cellSize,
    required double minSpacing,
  }) {
    const List<int> craftSteps = <int>[
      5,
      10,
      20,
      25,
      50,
      100,
      200,
      250,
      500,
      1000,
      2000,
    ];
    for (final int candidate in craftSteps) {
      if (candidate < preferredStep) {
        continue;
      }
      if (candidate * cellSize >= minSpacing) {
        return candidate;
      }
    }
    int step = math.max(preferredStep, 2000);
    while (step * cellSize < minSpacing && step < 10000) {
      step *= 2;
    }
    return step;
  }

  /// Visits every painted cell in row-major or column-major order according to
  /// [mode] and invokes [onCell] with its consecutive same-color run count.
  static void visitCellRunCounts({
    required int rows,
    required int columns,
    required CellCountMode mode,
    required Color? Function(int row, int col) cellAt,
    required void Function(int row, int col, Color color, int count) onCell,
  }) {
    if (mode == CellCountMode.off || rows <= 0 || columns <= 0) {
      return;
    }

    if (mode == CellCountMode.horizontal) {
      for (int r = 0; r < rows; r++) {
        int? prevArgb;
        int runCount = 0;
        for (int c = 0; c < columns; c++) {
          final Color? color = cellAt(r, c);
          if (color == null) {
            prevArgb = null;
            runCount = 0;
            continue;
          }
          final int argb = color.toARGB32();
          if (argb == prevArgb) {
            runCount++;
          } else {
            prevArgb = argb;
            runCount = 1;
          }
          onCell(r, c, color, runCount);
        }
      }
      return;
    }

    for (int c = 0; c < columns; c++) {
      int? prevArgb;
      int runCount = 0;
      for (int r = 0; r < rows; r++) {
        final Color? color = cellAt(r, c);
        if (color == null) {
          prevArgb = null;
          runCount = 0;
          continue;
        }
        final int argb = color.toARGB32();
        if (argb == prevArgb) {
          runCount++;
        } else {
          prevArgb = argb;
          runCount = 1;
        }
        onCell(r, c, color, runCount);
      }
    }
  }
}
