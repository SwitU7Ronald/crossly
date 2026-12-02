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
    this.onToggleLockSeed,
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
  final VoidCallback? onToggleLockSeed;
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

        final Widget previewCanvas = _AnimatedPatternPreview(
          rows: previewRows,
          columns: previewColumns,
          cells: previewCells,
          majorInterval: majorInterval,
          showGridBorders: showGridBorders,
          deskColor: colorScheme.surfaceContainerHighest,
          unpaintedColor: colorScheme.surfaceContainerLowest,
          minorLineColor: colorScheme.outline.withValues(alpha: 0.75),
          majorLineColor: colorScheme.onSurface.withValues(alpha: 0.4),
          borderColor: colorScheme.onSurface.withValues(alpha: 0.72),
        );

        final Widget previewSurface = onTapPreview != null
            ? Semantics(
                button: true,
                label:
                    'Live pattern preview, $chartRows by $chartColumns boxes, ${config.algorithm.label}',
                child: Tooltip(
                  message: 'Click preview to generate a new pattern',
                  child: InkWell(
                    key: const Key('random_pattern_preview'),
                    onTap: onTapPreview,
                    borderRadius: BorderRadius.circular(8),
                    mouseCursor: SystemMouseCursors.click,
                    child: previewCanvas,
                  ),
                ),
              )
            : Semantics(
                key: const Key('random_pattern_preview'),
                image: true,
                label:
                    'Live pattern preview, $chartRows by $chartColumns boxes, ${config.algorithm.label}',
                child: previewCanvas,
              );

        final Widget interactivePreview = ClipRRect(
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
                previewSurface,
                if (onToggleLockSeed != null || config.lockSeed)
                  Positioned(
                    right: 6,
                    bottom: 6,
                    child: Tooltip(
                      message: config.lockSeed
                          ? 'Unlock pattern seed'
                          : 'Lock pattern seed to keep this variation',
                      child: Material(
                        color: config.lockSeed
                            ? colorScheme.primaryContainer.withValues(
                                alpha: 0.94,
                              )
                            : colorScheme.surface.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(6),
                        child: InkWell(
                          key: const Key('random_pattern_lock_seed_button'),
                          onTap: onToggleLockSeed,
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: config.lockSeed
                                    ? colorScheme.primary
                                    : colorScheme.outline,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  config.lockSeed
                                      ? Icons.lock_rounded
                                      : Icons.lock_open_rounded,
                                  size: 12,
                                  color: config.lockSeed
                                      ? colorScheme.onPrimaryContainer
                                      : colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  config.lockSeed ? 'Locked' : 'Lock Seed',
                                  style: AppTheme.tabularStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: config.lockSeed
                                        ? colorScheme.onPrimaryContainer
                                        : colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );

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
                    label: switch (config.symmetry) {
                      PatternSymmetry.none => 'No Symmetry',
                      PatternSymmetry.auto =>
                        config.algorithm == RandomPatternAlgorithm.autoMix
                            ? 'Auto Symmetry'
                            : 'Auto (${config.symmetry.resolveEffective(config.algorithm, halfDropOffset: config.halfDropOffset).label})',
                      _ => config.symmetry.label,
                    },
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

class _AnimatedPatternPreview extends StatefulWidget {
  const _AnimatedPatternPreview({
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
  State<_AnimatedPatternPreview> createState() =>
      _AnimatedPatternPreviewState();
}

class _AnimatedPatternPreviewState extends State<_AnimatedPatternPreview>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curve;
  List<Color?>? _previousCells;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 75),
      value: 1.0,
    );
    _curve = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
  }

  @override
  void didUpdateWidget(covariant _AnimatedPatternPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.cells, widget.cells) ||
        oldWidget.rows != widget.rows ||
        oldWidget.columns != widget.columns) {
      final bool skipAnimation =
          MediaQuery.disableAnimationsOf(context) ||
          widget.cells.length > 14400;
      if (!skipAnimation &&
          oldWidget.rows == widget.rows &&
          oldWidget.columns == widget.columns &&
          oldWidget.cells.length == widget.cells.length) {
        final double t = _curve.value;
        if (_controller.isAnimating &&
            _previousCells != null &&
            _previousCells!.length == oldWidget.cells.length &&
            t < 1.0) {
          // Snapshot the currently displayed interpolated frame so rapid
          // slider drags never jump back to an older frame.
          _previousCells = List<Color?>.generate(oldWidget.cells.length, (
            int i,
          ) {
            final Color? prev = _previousCells![i];
            final Color? next = oldWidget.cells[i];
            if (prev?.toARGB32() == next?.toARGB32()) {
              return next;
            }
            return Color.lerp(
              prev ?? widget.unpaintedColor,
              next ?? widget.unpaintedColor,
              t,
            );
          }, growable: false);
        } else {
          _previousCells = oldWidget.cells;
        }
      } else {
        _previousCells = null;
      }
      if (skipAnimation) {
        _controller.value = 1.0;
      } else {
        _controller.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _PatternPreviewPainter(
        rows: widget.rows,
        columns: widget.columns,
        cells: widget.cells,
        previousCells: _previousCells,
        progress: _curve,
        majorInterval: widget.majorInterval,
        showGridBorders: widget.showGridBorders,
        deskColor: widget.deskColor,
        unpaintedColor: widget.unpaintedColor,
        minorLineColor: widget.minorLineColor,
        majorLineColor: widget.majorLineColor,
        borderColor: widget.borderColor,
      ),
    );
  }
}

class _PatternPreviewPainter extends CustomPainter {
  const _PatternPreviewPainter({
    required this.rows,
    required this.columns,
    required this.cells,
    required this.previousCells,
    required this.progress,
    required this.majorInterval,
    required this.showGridBorders,
    required this.deskColor,
    required this.unpaintedColor,
    required this.minorLineColor,
    required this.majorLineColor,
    required this.borderColor,
  }) : super(repaint: progress);

  final int rows;
  final int columns;
  final List<Color?> cells;
  final List<Color?>? previousCells;
  final Animation<double> progress;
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
    final double t = progress.value;
    final List<Color?>? prev =
        t < 1.0 && previousCells != null && previousCells!.length >= count
        ? previousCells
        : null;
    if (prev == null) {
      for (int r = 0; r < rows; r++) {
        final int rowOffset = r * columns;
        if (rowOffset >= count) {
          break;
        }
        final int maxCols = math.min(columns, count - rowOffset);
        final double rowTop = top + r * cellSize;
        final double rowBottom = top + (r + 1) * cellSize;
        int c = 0;
        while (c < maxCols) {
          final Color? color = cells[rowOffset + c];
          if (color == null) {
            c++;
            continue;
          }
          final int argb = color.toARGB32();
          int runEnd = c + 1;
          while (runEnd < maxCols) {
            final Color? next = cells[rowOffset + runEnd];
            if (next == null || next.toARGB32() != argb) {
              break;
            }
            runEnd++;
          }
          cellPaint.color = color;
          canvas.drawRect(
            Rect.fromLTRB(
              left + c * cellSize,
              rowTop,
              left + runEnd * cellSize,
              rowBottom,
            ),
            cellPaint,
          );
          c = runEnd;
        }
      }
    } else {
      for (int i = 0; i < count; i++) {
        final Color? nextColor = cells[i];
        final Color? prevColor = prev[i];
        final Color? color;
        if (prevColor?.toARGB32() == nextColor?.toARGB32()) {
          color = nextColor;
        } else {
          color = Color.lerp(
            prevColor ?? unpaintedColor,
            nextColor ?? unpaintedColor,
            t,
          );
        }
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
