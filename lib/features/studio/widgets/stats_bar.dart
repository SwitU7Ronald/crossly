import 'package:material_ui/material_ui.dart';

import '../../../core/models/measurement_unit.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/color_utils.dart';
import '../../../core/utils/measurement_utils.dart';
import '../../../core/utils/responsive_layout.dart';
import '../../chart_canvas/models/grid_coord.dart';
import '../../chart_canvas/repositories/chart_canvas_repository.dart';
import '../../dimensions/models/chart_dimensions.dart';
import '../../dimensions/models/chart_orientation.dart';

/// Compact studio status strip displaying computed grid stitch/box counts,
/// painted progress, actual physical dimensions in the active unit (`in` / `cm`),
/// orientation badge, and live hovered cell coordinates & physical offsets.
class StatsBar extends StatefulWidget {
  const StatsBar({super.key, required this.chartRepository});

  final ChartCanvasRepository chartRepository;

  @override
  State<StatsBar> createState() => _StatsBarState();
}

class _StatsBarState extends State<StatsBar> {
  late ChartDimensions _lastDimensions;

  @override
  void initState() {
    super.initState();
    _lastDimensions = widget.chartRepository.dimensions;
    widget.chartRepository.addListener(_handleChartChanged);
  }

  @override
  void didUpdateWidget(covariant StatsBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.chartRepository != oldWidget.chartRepository) {
      oldWidget.chartRepository.removeListener(_handleChartChanged);
      widget.chartRepository.addListener(_handleChartChanged);
      _lastDimensions = widget.chartRepository.dimensions;
    }
  }

  @override
  void dispose() {
    widget.chartRepository.removeListener(_handleChartChanged);
    super.dispose();
  }

  void _handleChartChanged() {
    final ChartDimensions next = widget.chartRepository.dimensions;
    if (next == _lastDimensions) {
      return;
    }
    _lastDimensions = next;
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final ChartCanvasRepository chartRepository = widget.chartRepository;
    final ChartDimensions dims = chartRepository.dimensions;
    final MeasurementUnit unit = dims.unit;

    final bool isPortrait = dims.orientation == ChartOrientation.portrait;
    final int boxMinDec =
        (unit == MeasurementUnit.inches || dims.boxSize < 1.0) ? 2 : 1;

    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final List<Widget> items = <Widget>[
      _StatChip(
        chipKey: const Key('stats_grid_dimensions'),
        icon: Icons.grid_on_rounded,
        label:
            '${dims.rows} × ${dims.columns} (${MeasurementUtils.formatBoxCount(dims.totalBoxes)} boxes)',
        tooltip: 'Grid dimensions (rows × columns) and total boxes',
      ),
      _PaintedCountChip(chartRepository: chartRepository),
      _StatChip(
        chipKey: const Key('stats_physical_dimensions'),
        icon: Icons.straighten_rounded,
        label:
            '${MeasurementUtils.formatWithUnit(dims.actualHeight, unit)} H × ${MeasurementUtils.formatWithUnit(dims.actualWidth, unit)} W • Box ${MeasurementUtils.formatWithUnit(dims.boxSize, unit, minDecimals: boxMinDec)}',
        tooltip:
            'Actual physical height × width and single grid box size (${unit.label})',
      ),
      Container(
        key: const Key('stats_orientation_badge'),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: isPortrait
              ? colorScheme.primaryContainer
              : colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: (isPortrait ? colorScheme.primary : colorScheme.secondary)
                .withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              isPortrait
                  ? Icons.crop_portrait_rounded
                  : Icons.crop_landscape_rounded,
              size: 13,
              color: isPortrait ? colorScheme.primary : colorScheme.secondary,
            ),
            const SizedBox(width: 4),
            Text(
              dims.orientation.shortLabel,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: isPortrait ? colorScheme.primary : colorScheme.secondary,
              ),
            ),
          ],
        ),
      ),
      if (dims.wasClamped)
        Builder(
          builder: (BuildContext context) {
            final bool isDark = Theme.of(context).brightness == Brightness.dark;
            final Color warnBg = isDark
                ? const Color(0xFF3A2C16)
                : AppTheme.warningAmberLight;
            final Color warnBorder = isDark
                ? const Color(0xFFE09F4D)
                : AppTheme.warningAmber;
            final Color warnFg = isDark
                ? const Color(0xFFF6D59B)
                : AppTheme.warningAmber;
            return Container(
              key: const Key('stats_clamped_badge'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: warnBg,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: warnBorder.withValues(alpha: 0.45)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.warning_amber_rounded, size: 13, color: warnFg),
                  const SizedBox(width: 4),
                  Text(
                    dims.wasClampedHigh
                        ? 'Clamped ≤${ChartDimensions.maxAxis}'
                        : 'Clamped ≥1',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: warnFg,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ValueListenableBuilder<GridCoord?>(
        valueListenable: chartRepository.hoveredCellNotifier,
        builder: (BuildContext context, GridCoord? hovered, _) {
          final Color? hoveredColor = hovered == null
              ? null
              : chartRepository.cellAt(hovered.row, hovered.col);
          final String coordText;
          if (hovered != null) {
            final double xOffset = hovered.col * dims.boxSize;
            final double yOffset = hovered.row * dims.boxSize;
            coordText =
                'Col ${hovered.col + 1}, Row ${hovered.row + 1} • ${MeasurementUtils.formatWithUnit(xOffset, unit, minDecimals: boxMinDec)} X, ${MeasurementUtils.formatWithUnit(yOffset, unit, minDecimals: boxMinDec)} Y';
          } else {
            coordText = 'Col —, Row — • —${unit.suffix} X, —${unit.suffix} Y';
          }
          return Container(
            key: const Key('stats_hovered_cell'),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: colorScheme.outline),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.my_location_rounded,
                  size: 13,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    coordText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.tabularStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: hovered != null
                          ? colorScheme.onSurface
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                if (hoveredColor != null) ...<Widget>[
                  const SizedBox(width: 6),
                  Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      color: hoveredColor,
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(
                        color: colorScheme.onSurface.withValues(alpha: 0.35),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    ColorUtils.toHex(hoveredColor),
                    style: AppTheme.tabularStyle(
                      fontSize: 11,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    ];

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool isCompact =
            constraints.maxWidth < ResponsiveLayout.compactMaxWidth ||
            MediaQuery.sizeOf(context).height <
                ResponsiveLayout.shortViewportMaxHeight;
        return Container(
          key: const Key('stats_bar'),
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 10 : 14,
            vertical: isCompact ? 5 : 7,
          ),
          decoration: BoxDecoration(
            color: colorScheme.surface,
            border: Border(top: BorderSide(color: colorScheme.outline)),
          ),
          child: isCompact
              ? ScrollConfiguration(
                  behavior: const HorizontalStripScrollBehavior(),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        for (int i = 0; i < items.length; i++) ...<Widget>[
                          if (i > 0) const SizedBox(width: 12),
                          items[i],
                        ],
                      ],
                    ),
                  ),
                )
              : Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: items,
                ),
        );
      },
    );
  }
}

class _PaintedCountChip extends StatefulWidget {
  const _PaintedCountChip({required this.chartRepository});

  final ChartCanvasRepository chartRepository;

  @override
  State<_PaintedCountChip> createState() => _PaintedCountChipState();
}

class _PaintedCountChipState extends State<_PaintedCountChip> {
  late int _lastPaintedCount;
  late int _lastTotalBoxes;

  @override
  void initState() {
    super.initState();
    _lastPaintedCount = widget.chartRepository.paintedCount;
    _lastTotalBoxes = widget.chartRepository.totalBoxes;
    widget.chartRepository.addListener(_handleChartChanged);
  }

  @override
  void didUpdateWidget(covariant _PaintedCountChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.chartRepository != oldWidget.chartRepository) {
      oldWidget.chartRepository.removeListener(_handleChartChanged);
      widget.chartRepository.addListener(_handleChartChanged);
      _lastPaintedCount = widget.chartRepository.paintedCount;
      _lastTotalBoxes = widget.chartRepository.totalBoxes;
    }
  }

  @override
  void dispose() {
    widget.chartRepository.removeListener(_handleChartChanged);
    super.dispose();
  }

  void _handleChartChanged() {
    final int nextPainted = widget.chartRepository.paintedCount;
    final int nextTotal = widget.chartRepository.totalBoxes;
    if (nextPainted == _lastPaintedCount && nextTotal == _lastTotalBoxes) {
      return;
    }
    _lastPaintedCount = nextPainted;
    _lastTotalBoxes = nextTotal;
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final ChartCanvasRepository chartRepository = widget.chartRepository;
    return _StatChip(
      chipKey: const Key('stats_painted_count'),
      icon: Icons.brush_outlined,
      label:
          'Painted: ${MeasurementUtils.formatBoxCount(chartRepository.paintedCount)} (${chartRepository.paintedPercentage.toStringAsFixed(1)}%)',
      tooltip: 'Painted boxes and coverage percentage',
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.chipKey,
    required this.icon,
    required this.label,
    required this.tooltip,
  });

  final Key chipKey;
  final IconData icon;
  final String label;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Row(
        key: chipKey,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 15, color: colorScheme.primary),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.tabularStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
