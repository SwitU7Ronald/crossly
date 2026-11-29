import 'package:material_ui/material_ui.dart';

import '../controllers/chart_controller.dart';
import '../models/chart_models.dart';
import '../theme/app_theme.dart';

/// Compact studio status strip displaying computed grid stitch/box counts,
/// painted progress, actual physical dimensions in the active unit (`in` / `cm`),
/// orientation badge, and live hovered cell coordinates & physical offsets.
class StatsBar extends StatelessWidget {
  const StatsBar({super.key, required this.controller});

  static const String appVersion = 'v1.0.0+2';

  final ChartController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? child) {
        final ChartDimensions dims = controller.dimensions;
        final MeasurementUnit unit = dims.unit;

        final bool isPortrait = dims.orientation == ChartOrientation.portrait;
        final int boxMinDec =
            (unit == MeasurementUnit.inches || dims.boxSize < 1.0) ? 2 : 1;

        final ColorScheme colorScheme = Theme.of(context).colorScheme;
        return Container(
          key: const Key('stats_bar'),
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: colorScheme.surface,
            border: Border(
              top: BorderSide(color: colorScheme.outline),
              bottom: BorderSide(color: colorScheme.outline),
            ),
          ),
          child: Wrap(
            spacing: 14,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              // Stitch / Box Count
              _StatChip(
                chipKey: const Key('stats_grid_dimensions'),
                icon: Icons.grid_on_rounded,
                label:
                    '${dims.rows} × ${dims.columns} (${MeasurementUtils.formatBoxCount(dims.totalBoxes)} boxes)',
                tooltip: 'Grid dimensions (rows × columns) and total boxes',
              ),
              // Painted count & percentage
              _StatChip(
                chipKey: const Key('stats_painted_count'),
                icon: Icons.brush_outlined,
                label:
                    'Painted: ${MeasurementUtils.formatBoxCount(controller.paintedCount)} (${controller.paintedPercentage.toStringAsFixed(1)}%)',
                tooltip: 'Painted boxes and coverage percentage',
              ),
              // Physical Dimensions & Box Size in active unit
              _StatChip(
                chipKey: const Key('stats_physical_dimensions'),
                icon: Icons.straighten_rounded,
                label:
                    '${MeasurementUtils.formatWithUnit(dims.actualHeight, unit)} H × ${MeasurementUtils.formatWithUnit(dims.actualWidth, unit)} W • Box ${MeasurementUtils.formatWithUnit(dims.boxSize, unit, minDecimals: boxMinDec)}',
                tooltip:
                    'Actual physical height × width and single grid box size (${unit.label})',
              ),
              // Orientation Badge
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
                        (isPortrait
                                ? colorScheme.primary
                                : colorScheme.secondary)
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
                          ? colorScheme.primary
                          : colorScheme.secondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      dims.orientation.shortLabel,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: isPortrait
                            ? colorScheme.primary
                            : colorScheme.secondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (dims.wasClamped)
                Builder(
                  builder: (BuildContext context) {
                    final bool isDark =
                        Theme.of(context).brightness == Brightness.dark;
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: warnBg,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: warnBorder.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.warning_amber_rounded,
                            size: 13,
                            color: warnFg,
                          ),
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
              // Live Hovered Coordinate & Physical Offset
              ValueListenableBuilder<GridCoord?>(
                valueListenable: controller.hoveredCellNotifier,
                builder: (BuildContext context, GridCoord? hovered, _) {
                  final Color? hoveredColor = hovered == null
                      ? null
                      : controller.cellAt(hovered.row, hovered.col);
                  final String coordText;
                  if (hovered != null) {
                    final double xOffset = hovered.col * dims.boxSize;
                    final double yOffset = hovered.row * dims.boxSize;
                    coordText =
                        'Col ${hovered.col + 1}, Row ${hovered.row + 1} • ${MeasurementUtils.formatWithUnit(xOffset, unit, minDecimals: boxMinDec)} X, ${MeasurementUtils.formatWithUnit(yOffset, unit, minDecimals: boxMinDec)} Y';
                  } else {
                    coordText =
                        'Col —, Row — • —${unit.suffix} X, —${unit.suffix} Y';
                  }
                  return Container(
                    key: const Key('stats_hovered_cell'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHigh.withValues(
                        alpha: 0.8,
                      ),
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
                        Text(
                          coordText,
                          style: AppTheme.tabularStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: hovered != null
                                ? colorScheme.onSurface
                                : colorScheme.onSurfaceVariant,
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
                                color: colorScheme.onSurface.withValues(
                                  alpha: 0.35,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            ChartPalette.toHex(hoveredColor),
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
              Tooltip(
                message: 'Crossly $appVersion',
                child: Text(
                  appVersion,
                  key: const Key('stats_app_version'),
                  style: AppTheme.tabularStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        );
      },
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
          Text(
            label,
            style: AppTheme.tabularStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
