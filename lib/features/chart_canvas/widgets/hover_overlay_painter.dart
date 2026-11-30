import 'package:material_ui/material_ui.dart';

import '../../../core/utils/color_utils.dart';
import '../models/chart_tool.dart';
import '../models/grid_coord.dart';
import '../repositories/chart_canvas_repository.dart';

/// Lightweight overlay painter for the hovered cell outline so pointer
/// movement never repaints the full chart grid or rulers.
class HoverOverlayPainter extends CustomPainter {
  HoverOverlayPainter({required this.repository, required this.colorScheme})
    : super(
        repaint: Listenable.merge(<Listenable>[
          repository.hoveredCellNotifier,
          repository.viewportNotifier,
          repository,
        ]),
      );

  final ChartCanvasRepository repository;
  final ColorScheme colorScheme;

  final Paint _haloPaint = Paint()
    ..style = PaintingStyle.stroke
    ..isAntiAlias = false;
  final Paint _accentPaint = Paint()
    ..style = PaintingStyle.stroke
    ..isAntiAlias = false;

  static const Color _darkRing = Color(0xFF0E1117);
  static const Color _lightRing = Color(0xFFFDFBF6);

  @override
  void paint(Canvas canvas, Size size) {
    final GridCoord? hovered = repository.hoveredCell;
    if (hovered == null) {
      return;
    }
    final double cellSize = repository.cellPixelSize;
    if (cellSize <= 0) {
      return;
    }
    final Offset panOffset = repository.panOffset;
    final Rect cellRect = Rect.fromLTWH(
      panOffset.dx + hovered.col * cellSize,
      panOffset.dy + hovered.row * cellSize,
      cellSize,
      cellSize,
    );
    if (!cellRect.overlaps(Offset.zero & size)) {
      return;
    }

    final double inset = cellSize >= 10.0 ? 1.0 : 0.0;
    final Rect outlineRect = inset > 0 ? cellRect.deflate(inset) : cellRect;

    final Color? paintedColor = repository.cellAt(hovered.row, hovered.col);
    final Color cellFill = paintedColor ?? colorScheme.surfaceContainerLowest;
    final Color toolAccent = repository.activeTool == ChartTool.erase
        ? colorScheme.secondary
        : colorScheme.primary;

    final Color opposingAnchor =
        ColorUtils.contrastRatio(_darkRing, cellFill) >=
            ColorUtils.contrastRatio(_lightRing, cellFill)
        ? _darkRing
        : _lightRing;

    final Color haloColor;
    final Color innerColor;
    if (paintedColor == null) {
      final bool isDark = colorScheme.brightness == Brightness.dark;
      haloColor =
          (isDark ? colorScheme.surfaceContainerHighest : colorScheme.surface)
              .withValues(alpha: 0.92);
      innerColor = toolAccent;
    } else {
      haloColor = opposingAnchor;
      if (ColorUtils.contrastRatio(toolAccent, paintedColor) >= 3.0 &&
          ColorUtils.contrastRatio(toolAccent, opposingAnchor) >= 2.0) {
        innerColor = toolAccent;
      } else {
        innerColor = opposingAnchor == _darkRing ? _lightRing : _darkRing;
      }
    }

    _haloPaint
      ..strokeWidth = cellSize >= 10.0 ? 3.2 : 2.2
      ..color = haloColor;
    _accentPaint
      ..strokeWidth = cellSize >= 10.0 ? 1.6 : 1.2
      ..color = innerColor;

    canvas.drawRect(outlineRect, _haloPaint);
    canvas.drawRect(outlineRect, _accentPaint);
  }

  @override
  bool shouldRepaint(covariant HoverOverlayPainter oldDelegate) {
    return oldDelegate.repository != repository ||
        oldDelegate.colorScheme != colorScheme;
  }
}
