import 'package:flutter/gestures.dart';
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
    final int boxMinDec = (unit == MeasurementUnit.inches || dims.boxSize < 1.0)
        ? 2
        : 1;

    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final CrosslyThemeExtension tokens = AppTheme.tokensOf(context);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final StudioBreakpoint bp = ResponsiveLayout.classifyWidth(constraints);
        final bool isShortLandscape = ResponsiveLayout.isShortLandscape(
          context,
          constraints: constraints,
        );
        final bool isCompactHeight = ResponsiveLayout.isCompactHeight(
          context,
          constraints: constraints,
        );
        final bool isCompact = bp.isMobile || isShortLandscape;
        final bool useScrollableStrip =
            isCompact || constraints.maxWidth < 960.0 || isCompactHeight;
        final double textScale = MediaQuery.textScalerOf(context)
            .scale(1.0)
            .clamp(1.0, 1.5);

        final List<Widget> summaryItems = <Widget>[
          _StatChip(
            chipKey: const Key('stats_grid_dimensions'),
            icon: Icons.grid_on_rounded,
            label: bp.isCompactMobile
                ? '${dims.rows}×${dims.columns} (${MeasurementUtils.formatBoxCount(dims.totalBoxes)})'
                : '${dims.rows} × ${dims.columns} (${MeasurementUtils.formatBoxCount(dims.totalBoxes)} boxes)',
            tooltip: 'Grid dimensions (rows × columns) and total boxes',
          ),
          _PaintedCountChip(
            chartRepository: chartRepository,
            concise: bp.isCompactMobile,
          ),
          _StatChip(
            chipKey: const Key('stats_physical_dimensions'),
            icon: Icons.straighten_rounded,
            label: bp.isCompactMobile
                ? '${MeasurementUtils.formatWithUnit(dims.actualHeight, unit)}×${MeasurementUtils.formatWithUnit(dims.actualWidth, unit)} • ${MeasurementUtils.formatWithUnit(dims.boxSize, unit, minDecimals: boxMinDec)}'
                : '${MeasurementUtils.formatWithUnit(dims.actualHeight, unit)} H × ${MeasurementUtils.formatWithUnit(dims.actualWidth, unit)} W • Box ${MeasurementUtils.formatWithUnit(dims.boxSize, unit, minDecimals: boxMinDec)}',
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
                color:
                    (isPortrait ? colorScheme.primary : colorScheme.secondary)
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
                  color: isPortrait
                      ? colorScheme.onPrimaryContainer
                      : colorScheme.onSecondaryContainer,
                ),
                const SizedBox(width: 4),
                Text(
                  dims.orientation.shortLabel,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: isPortrait
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.onSecondaryContainer,
                  ),
                ),
              ],
            ),
          ),
          if (dims.wasClamped)
            Container(
              key: const Key('stats_clamped_badge'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: tokens.warningContainer,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: tokens.warningBorder.withValues(alpha: 0.55),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 13,
                    color: tokens.onWarningContainer,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    dims.wasClampedHigh
                        ? 'Clamped ≤${ChartDimensions.maxAxis}'
                        : 'Clamped ≥1',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: tokens.onWarningContainer,
                    ),
                  ),
                ],
              ),
            ),
        ];

        final Widget hoveredChip = _HoveredCellChip(
          chartRepository: chartRepository,
          dims: dims,
          boxMinDec: boxMinDec,
          minPinnedWidth: useScrollableStrip
              ? null
              : (bp.isTablet ? 240.0 : 276.0) * textScale,
          maxPinnedWidth: useScrollableStrip
              ? null
              : (bp.isTablet ? 300.0 : 350.0) * textScale,
        );

        final Widget barBody;
        if (useScrollableStrip) {
          barBody = _ScrollableStatsStrip(
            children: <Widget>[
              ...summaryItems,
              if (bp.isTablet && !isCompact)
                _LiveScaleReadout(chartRepository: chartRepository),
              hoveredChip,
            ],
          );
        } else {
          final bool showRightScale = bp.isWide;
          barBody = Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: summaryItems,
                ),
              ),
              const SizedBox(width: 12),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (showRightScale) ...<Widget>[
                    _LiveScaleReadout(chartRepository: chartRepository),
                    const SizedBox(width: 8),
                  ],
                  hoveredChip,
                ],
              ),
            ],
          );
        }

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
          child: barBody,
        );
      },
    );
  }
}

class _ScrollableStatsStrip extends StatefulWidget {
  const _ScrollableStatsStrip({required this.children});

  final List<Widget> children;

  @override
  State<_ScrollableStatsStrip> createState() => _ScrollableStatsStripState();
}

class _ScrollableStatsStripState extends State<_ScrollableStatsStrip> {
  final ScrollController _controller = ScrollController();
  bool _canScrollLeft = false;
  bool _canScrollRight = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_updateScrollIndicators);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _updateScrollIndicators();
      }
    });
  }

  @override
  void didUpdateWidget(covariant _ScrollableStatsStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _updateScrollIndicators();
      }
    });
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_updateScrollIndicators)
      ..dispose();
    super.dispose();
  }

  void _updateScrollIndicators() {
    if (!_controller.hasClients) {
      return;
    }
    final ScrollPosition pos = _controller.position;
    final bool left = pos.pixels > 2.0;
    final bool right = pos.maxScrollExtent - pos.pixels > 2.0;
    if (left != _canScrollLeft || right != _canScrollRight) {
      setState(() {
        _canScrollLeft = left;
        _canScrollRight = right;
      });
    }
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is PointerScrollEvent && _controller.hasClients) {
      final double delta = event.scrollDelta.dx.abs() >= event.scrollDelta.dy.abs()
          ? event.scrollDelta.dx
          : event.scrollDelta.dy;
      if (delta == 0) {
        return;
      }
      final ScrollPosition pos = _controller.position;
      final double nextOffset = (pos.pixels + delta).clamp(
        pos.minScrollExtent,
        pos.maxScrollExtent,
      );
      if ((nextOffset - pos.pixels).abs() > 0.5) {
        _controller.jumpTo(nextOffset);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color surfaceColor = colorScheme.surface;

    return Stack(
      alignment: Alignment.center,
      children: <Widget>[
        Listener(
          onPointerSignal: _handlePointerSignal,
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: (_) {
              _updateScrollIndicators();
              return false;
            },
            child: ScrollConfiguration(
              behavior: const HorizontalStripScrollBehavior(),
              child: SingleChildScrollView(
                controller: _controller,
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.only(right: _canScrollRight ? 18 : 0),
                child: Row(
                  children: <Widget>[
                    for (int i = 0; i < widget.children.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(width: 12),
                      widget.children[i],
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        if (_canScrollLeft)
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: IgnorePointer(
              child: Container(
                width: 18,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: <Color>[
                      surfaceColor,
                      surfaceColor.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (_canScrollRight)
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            child: IgnorePointer(
              child: Container(
                width: 26,
                alignment: Alignment.centerRight,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: <Color>[
                      surfaceColor.withValues(alpha: 0.0),
                      surfaceColor.withValues(alpha: 0.92),
                      surfaceColor,
                    ],
                  ),
                ),
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _HoveredCellChip extends StatelessWidget {
  const _HoveredCellChip({
    required this.chartRepository,
    required this.dims,
    required this.boxMinDec,
    this.minPinnedWidth,
    this.maxPinnedWidth,
  });

  final ChartCanvasRepository chartRepository;
  final ChartDimensions dims;
  final int boxMinDec;
  final double? minPinnedWidth;
  final double? maxPinnedWidth;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final MeasurementUnit unit = dims.unit;

    return ValueListenableBuilder<GridCoord?>(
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

        final Widget chip = MergeSemantics(
          child: Container(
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
          ),
        );

        if (minPinnedWidth == null || maxPinnedWidth == null) {
          return chip;
        }
        return ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: minPinnedWidth!,
            maxWidth: maxPinnedWidth!,
          ),
          child: Align(alignment: Alignment.centerRight, child: chip),
        );
      },
    );
  }
}

class _LiveScaleReadout extends StatelessWidget {
  const _LiveScaleReadout({required this.chartRepository});

  final ChartCanvasRepository chartRepository;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: chartRepository.viewportNotifier,
      builder: (BuildContext context, _) {
        final int zoomPercent = (chartRepository.zoom * 100).round();
        return Tooltip(
          message: 'Active canvas zoom scale',
          child: Container(
            key: const Key('stats_zoom_scale'),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.zoom_in_rounded,
                  size: 13,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  '$zoomPercent%',
                  style: AppTheme.tabularStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PaintedCountChip extends StatefulWidget {
  const _PaintedCountChip({
    required this.chartRepository,
    this.concise = false,
  });

  final ChartCanvasRepository chartRepository;
  final bool concise;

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
    final String countStr = MeasurementUtils.formatBoxCount(
      chartRepository.paintedCount,
    );
    final String pctStr = chartRepository.paintedPercentage.toStringAsFixed(1);
    return _StatChip(
      chipKey: const Key('stats_painted_count'),
      icon: Icons.brush_outlined,
      label: widget.concise
          ? '$countStr painted ($pctStr%)'
          : 'Painted: $countStr ($pctStr%)',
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
    return Semantics(
      container: true,
      label: '$tooltip: $label',
      child: Tooltip(
        message: tooltip,
        excludeFromSemantics: true,
        child: Row(
          key: chipKey,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 15, color: colorScheme.primary),
            const SizedBox(width: 5),
            Flexible(
              child: ExcludeSemantics(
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
            ),
          ],
        ),
      ),
    );
  }
}
