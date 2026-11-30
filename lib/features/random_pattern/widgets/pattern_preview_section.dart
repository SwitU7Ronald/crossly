import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../chart_canvas/models/major_grid_interval.dart';
import '../../color_palette/models/craft_palette.dart';
import '../models/random_pattern_config.dart';

/// Live theme-aware pattern preview card with active palette swatches and metadata badges.
class PatternPreviewSection extends StatelessWidget {
  const PatternPreviewSection({
    super.key,
    required this.chartRows,
    required this.chartColumns,
    required this.previewRows,
    required this.previewColumns,
    required this.previewCells,
    required this.config,
    required this.palette,
    required this.majorInterval,
    required this.showGridBorders,
    required this.onTapPreview,
    this.previewHeight,
  });

  final int chartRows;
  final int chartColumns;
  final int previewRows;
  final int previewColumns;
  final List<Color?> previewCells;
  final RandomPatternConfig config;
  final List<Color> palette;
  final MajorGridInterval majorInterval;
  final bool showGridBorders;
  final VoidCallback? onTapPreview;
  final double? previewHeight;

  double _resolvePreviewHeight(BoxConstraints constraints) {
    if (previewHeight != null) {
      return previewHeight!;
    }
    if (constraints.hasBoundedHeight) {
      return (constraints.maxHeight * 0.45).clamp(96.0, 164.0);
    }
    if (constraints.maxWidth >= 520.0) {
      return 124.0;
    }
    if (constraints.maxWidth < 320.0) {
      return 136.0;
    }
    return 152.0;
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final CrosslyThemeExtension tokens = AppTheme.tokensOf(context);
    final int densityPct = (config.density * 100).round();

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double resolvedPreviewHeight = _resolvePreviewHeight(constraints);

        final Widget previewBox = Semantics(
          button: onTapPreview != null,
          label:
              'Live pattern preview, $chartRows by $chartColumns boxes, ${config.algorithm.label}',
          child: InkWell(
            key: const Key('random_pattern_preview'),
            onTap: onTapPreview,
            borderRadius: BorderRadius.circular(8),
            mouseCursor: onTapPreview != null
                ? SystemMouseCursors.click
                : SystemMouseCursors.basic,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Container(
                height: resolvedPreviewHeight,
                decoration: BoxDecoration(
                  border: Border.all(color: colorScheme.outline),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    CustomPaint(
                      painter: _PatternPreviewPainter(
                        rows: previewRows,
                        columns: previewColumns,
                        cells: previewCells,
                        majorInterval: majorInterval,
                        showGridBorders: showGridBorders,
                        deskColor: colorScheme.surfaceContainerHighest,
                        unpaintedColor: colorScheme.surfaceContainerLowest,
                        minorLineColor: colorScheme.outline.withValues(
                          alpha: 0.75,
                        ),
                        majorLineColor: colorScheme.onSurface.withValues(
                          alpha: 0.4,
                        ),
                        borderColor: colorScheme.onSurface.withValues(
                          alpha: 0.72,
                        ),
                      ),
                    ),
                    if (config.lockSeed || onTapPreview != null)
                      Positioned(
                        right: 6,
                        bottom: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.surface.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: colorScheme.outline),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                config.lockSeed
                                    ? Icons.lock_outline_rounded
                                    : Icons.casino_outlined,
                                size: 12,
                                color: colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                config.lockSeed ? 'Locked' : 'Tap to shuffle',
                                style: AppTheme.tabularStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );

        final Widget interactivePreview = onTapPreview != null
            ? Tooltip(
                message: 'Click preview to roll a new seed',
                child: previewBox,
              )
            : previewBox;

        return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: tokens.panelCardFill,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: tokens.panelCardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              interactivePreview,
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  _StatsBadge(
                    label: '$chartRows×$chartColumns',
                    tooltip: 'Target chart dimensions (rows × columns)',
                  ),
                  _StatsBadge(
                    label: config.algorithm.label,
                    tooltip: 'Pattern structure',
                  ),
                  _StatsBadge(
                    label: config.symmetry == PatternSymmetry.none
                        ? 'No Symmetry'
                        : config.symmetry.label,
                    tooltip: 'Motif symmetry',
                  ),
                  _StatsBadge(
                    label: config.borderStyle == PatternBorderStyle.none
                        ? 'No Border'
                        : '${config.borderStyle.label} (${config.borderThickness})',
                    tooltip: config.borderStyle == PatternBorderStyle.none
                        ? 'Border frame: None'
                        : 'Border frame: ${config.borderStyle.label}, ${config.borderThickness} ${config.borderThickness == 1 ? 'box' : 'boxes'} wide',
                  ),
                  _StatsBadge(
                    label: config.groundMode.label,
                    tooltip: 'Cloth background treatment',
                  ),
                  _StatsBadge(label: '$densityPct%', tooltip: 'Stitch density'),
                  _StatsBadge(
                    label: '#${config.seed}',
                    tooltip: 'Deterministic pattern seed',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Text(
                      'Active Palette:',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: palette
                          .map((Color color) {
                            final String hex = ChartPalette.toHex(color);
                            final String? name = ChartPalette.nameFor(color);
                            return Tooltip(
                              message: name != null ? '$name ($hex)' : hex,
                              child: Container(
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  color: color,
                                  borderRadius: BorderRadius.circular(3),
                                  border: Border.all(
                                    color: colorScheme.onSurface.withValues(
                                      alpha: 0.32,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          })
                          .toList(growable: false),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StatsBadge extends StatelessWidget {
  const _StatsBadge({required this.label, this.tooltip});

  final String label;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Widget badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Text(
        label,
        style: AppTheme.tabularStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurface,
        ),
      ),
    );
    if (tooltip == null) {
      return badge;
    }
    return Tooltip(message: tooltip!, child: badge);
  }
}

class _PatternPreviewPainter extends CustomPainter {
  const _PatternPreviewPainter({
    required this.rows,
    required this.columns,
    required this.cells,
    required this.majorInterval,
    required this.showGridBorders,
    required this.deskColor,
    required this.unpaintedColor,
    required this.minorLineColor,
    required this.majorLineColor,
    required this.borderColor,
  });

  final int rows;
  final int columns;
  final List<Color?> cells;
  final MajorGridInterval majorInterval;
  final bool showGridBorders;
  final Color deskColor;
  final Color unpaintedColor;
  final Color minorLineColor;
  final Color majorLineColor;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint deskPaint = Paint()..color = deskColor;
    canvas.drawRect(Offset.zero & size, deskPaint);

    if (rows <= 0 || columns <= 0 || size.isEmpty) {
      return;
    }

    const double padding = 8.0;
    final double availW = math.max(1.0, size.width - padding * 2);
    final double availH = math.max(1.0, size.height - padding * 2);
    final double cellSize = math.min(availW / columns, availH / rows);
    final double gridW = cellSize * columns;
    final double gridH = cellSize * rows;
    final double left = (size.width - gridW) / 2.0;
    final double top = (size.height - gridH) / 2.0;
    final Rect gridRect = Rect.fromLTWH(left, top, gridW, gridH);

    canvas.drawRect(
      gridRect.shift(const Offset(1.5, 2.0)),
      Paint()..color = const Color(0x18000000),
    );

    canvas.drawRect(gridRect, Paint()..color = unpaintedColor);

    final Paint cellPaint = Paint()
      ..style = PaintingStyle.fill
      ..isAntiAlias = false;
    final int expectedLen = rows * columns;
    final int count = math.min(cells.length, expectedLen);
    for (int i = 0; i < count; i++) {
      final Color? color = cells[i];
      if (color == null) {
        continue;
      }
      final int r = i ~/ columns;
      final int c = i % columns;
      cellPaint.color = color;
      canvas.drawRect(
        Rect.fromLTRB(
          left + c * cellSize,
          top + r * cellSize,
          left + (c + 1) * cellSize,
          top + (r + 1) * cellSize,
        ),
        cellPaint,
      );
    }

    final int majorStep = majorInterval.step;

    if (showGridBorders && cellSize >= 3.2) {
      final Paint minorPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = cellSize < 6.0 ? 0.5 : 0.75
        ..isAntiAlias = false
        ..color = minorLineColor;
      final Path minorPath = Path();

      for (int c = 1; c < columns; c++) {
        if (majorStep > 0 && c % majorStep == 0) {
          continue;
        }
        final double x = left + c * cellSize;
        minorPath.moveTo(x, top);
        minorPath.lineTo(x, top + gridH);
      }
      for (int r = 1; r < rows; r++) {
        if (majorStep > 0 && r % majorStep == 0) {
          continue;
        }
        final double y = top + r * cellSize;
        minorPath.moveTo(left, y);
        minorPath.lineTo(left + gridW, y);
      }
      canvas.drawPath(minorPath, minorPaint);
    }

    if (majorStep > 0 && cellSize >= 2.5) {
      final Paint majorPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = cellSize < 6.0 ? 1.0 : 1.35
        ..isAntiAlias = false
        ..color = majorLineColor;
      final Path majorPath = Path();

      for (int c = majorStep; c < columns; c += majorStep) {
        final double x = left + c * cellSize;
        majorPath.moveTo(x, top);
        majorPath.lineTo(x, top + gridH);
      }
      for (int r = majorStep; r < rows; r += majorStep) {
        final double y = top + r * cellSize;
        majorPath.moveTo(left, y);
        majorPath.lineTo(left + gridW, y);
      }
      canvas.drawPath(majorPath, majorPaint);
    }

    canvas.drawRect(
      gridRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..isAntiAlias = false
        ..color = borderColor,
    );
  }

  @override
  bool shouldRepaint(covariant _PatternPreviewPainter oldDelegate) {
    if (oldDelegate.rows != rows ||
        oldDelegate.columns != columns ||
        oldDelegate.majorInterval != majorInterval ||
        oldDelegate.showGridBorders != showGridBorders ||
        oldDelegate.deskColor != deskColor ||
        oldDelegate.unpaintedColor != unpaintedColor ||
        oldDelegate.minorLineColor != minorLineColor ||
        oldDelegate.majorLineColor != majorLineColor ||
        oldDelegate.borderColor != borderColor) {
      return true;
    }
    if (identical(oldDelegate.cells, cells)) {
      return false;
    }
    if (oldDelegate.cells.length != cells.length) {
      return true;
    }
    for (int i = 0; i < cells.length; i++) {
      if (oldDelegate.cells[i]?.toARGB32() != cells[i]?.toARGB32()) {
        return true;
      }
    }
    return false;
  }
}
