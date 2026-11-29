import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive_layout.dart';
import '../../color_palette/models/craft_palette.dart';
import '../models/random_pattern_config.dart';

class PatternStructureSection extends StatelessWidget {
  const PatternStructureSection({
    super.key,
    required this.algorithm,
    required this.onChanged,
  });

  final RandomPatternAlgorithm algorithm;
  final ValueChanged<RandomPatternAlgorithm> onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const PatternSectionTitle(label: 'Pattern Structure'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: RandomPatternAlgorithm.values
              .map((RandomPatternAlgorithm algo) {
                return PatternStyledChoiceChip(
                  label: algo.label,
                  selected: algo == algorithm,
                  onSelected: () => onChanged(algo),
                );
              })
              .toList(growable: false),
        ),
        const SizedBox(height: 6),
        Text(
          algorithm.description,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class PatternBorderSection extends StatelessWidget {
  const PatternBorderSection({
    super.key,
    required this.borderStyle,
    required this.borderThickness,
    required this.onStyleChanged,
    required this.onThicknessChanged,
  });

  final PatternBorderStyle borderStyle;
  final int borderThickness;
  final ValueChanged<PatternBorderStyle> onStyleChanged;
  final ValueChanged<int> onThicknessChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool hasBorder = borderStyle != PatternBorderStyle.none;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PatternSectionTitle(
          label: 'Border Frame',
          trailingText: hasBorder
              ? '$borderThickness ${borderThickness == 1 ? 'box' : 'boxes'}'
              : 'Off',
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: PatternBorderStyle.values
              .map((PatternBorderStyle style) {
                return PatternStyledChoiceChip(
                  label: style.label,
                  selected: style == borderStyle,
                  onSelected: () => onStyleChanged(style),
                );
              })
              .toList(growable: false),
        ),
        const SizedBox(height: 6),
        Text(
          borderStyle.description,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        if (hasBorder) ...<Widget>[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: colorScheme.outline),
            ),
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  Text(
                    'Border Width',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Wrap(
                    key: const Key('random_pattern_border_width_selector'),
                    spacing: 6,
                    runSpacing: 6,
                    children: List<Widget>.generate(
                      RandomPatternConfig.maxBorderWidth -
                          RandomPatternConfig.minBorderWidth +
                          1,
                      (int index) {
                        final int width =
                            RandomPatternConfig.minBorderWidth + index;
                        return Tooltip(
                          message:
                              '$width ${width == 1 ? 'box' : 'boxes'} wide',
                          child: PatternStyledChoiceChip(
                            label: '$width',
                            selected: borderThickness == width,
                            useTabular: true,
                            onSelected: () => onThicknessChanged(width),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class CraftSegmentedSection<T> extends StatelessWidget {
  const CraftSegmentedSection({
    super.key,
    required this.title,
    this.segmentedKey,
    required this.value,
    required this.values,
    required this.labelOf,
    required this.description,
    required this.onChanged,
  });

  final String title;
  final Key? segmentedKey;
  final T value;
  final List<T> values;
  final String Function(T item) labelOf;
  final String description;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PatternSectionTitle(label: title),
        const SizedBox(height: 6),
        SegmentedButton<T>(
          key: segmentedKey,
          showSelectedIcon: false,
          style: const ButtonStyle(
            padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
              EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            ),
            visualDensity: VisualDensity.compact,
          ),
          segments: values
              .map((T item) {
                return ButtonSegment<T>(
                  value: item,
                  label: Text(
                    labelOf(item),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.15,
                    ),
                  ),
                );
              })
              .toList(growable: false),
          selected: <T>{value},
          onSelectionChanged: (Set<T> selection) {
            if (selection.isNotEmpty) {
              onChanged(selection.first);
            }
          },
        ),
        const SizedBox(height: 6),
        Text(
          description,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class PatternSymmetrySection extends StatelessWidget {
  const PatternSymmetrySection({
    super.key,
    required this.symmetry,
    required this.onChanged,
  });

  final PatternSymmetry symmetry;
  final ValueChanged<PatternSymmetry> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const PatternSectionTitle(label: 'Symmetry'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: PatternSymmetry.values
              .map((PatternSymmetry sym) {
                return PatternStyledChoiceChip(
                  label: sym.label,
                  selected: sym == symmetry,
                  onSelected: () => onChanged(sym),
                );
              })
              .toList(growable: false),
        ),
      ],
    );
  }
}

class PatternScaleSection extends StatelessWidget {
  const PatternScaleSection({
    super.key,
    required this.config,
    required this.onToggleLink,
    required this.onWidthChanged,
    required this.onHeightChanged,
    required this.onHalfDropChanged,
  });

  final RandomPatternConfig config;
  final ValueChanged<bool> onToggleLink;
  final ValueChanged<int> onWidthChanged;
  final ValueChanged<int> onHeightChanged;
  final ValueChanged<bool> onHalfDropChanged;

  String get _sectionTitle {
    return switch (config.algorithm) {
      RandomPatternAlgorithm.autoMix => 'Motif Scale',
      RandomPatternAlgorithm.starLattice => 'Star Repeat Size',
      RandomPatternAlgorithm.medallion => 'Medallion Scale',
      RandomPatternAlgorithm.folkRunner => 'Runner Repeat Size',
      RandomPatternAlgorithm.bandedTapestry => 'Band Repeat Size',
      RandomPatternAlgorithm.floralRosette => 'Rosette Repeat Size',
      RandomPatternAlgorithm.weaveDraft => 'Draft Repeat',
      RandomPatternAlgorithm.textPattern => 'Text Scale',
    };
  }

  String get _widthLabel {
    if (config.linkTileDimensions) {
      return switch (config.algorithm) {
        RandomPatternAlgorithm.medallion => 'Ring Spacing Scale',
        RandomPatternAlgorithm.folkRunner => 'Runner Step (W × H)',
        RandomPatternAlgorithm.bandedTapestry => 'Band Scale (W × H)',
        RandomPatternAlgorithm.floralRosette => 'Rosette Size (W × H)',
        RandomPatternAlgorithm.weaveDraft => 'Warp & Weft Repeat',
        RandomPatternAlgorithm.starLattice => 'Star Tile Size (W × H)',
        RandomPatternAlgorithm.autoMix => 'Motif Size (W × H)',
        RandomPatternAlgorithm.textPattern => 'Lettering Scale (W × H)',
      };
    }
    return switch (config.algorithm) {
      RandomPatternAlgorithm.medallion => 'Horizontal Scale (Cols)',
      RandomPatternAlgorithm.folkRunner => 'Horizontal Repeat (Cols)',
      RandomPatternAlgorithm.bandedTapestry => 'Motif Repeat Width (Cols)',
      RandomPatternAlgorithm.floralRosette => 'Rosette Width (Cols)',
      RandomPatternAlgorithm.weaveDraft => 'Warp Repeat (Cols)',
      RandomPatternAlgorithm.starLattice => 'Tile Width (Cols)',
      RandomPatternAlgorithm.autoMix => 'Motif Width (Cols)',
      RandomPatternAlgorithm.textPattern => 'Lettering Width (Cols)',
    };
  }

  String get _heightLabel {
    return switch (config.algorithm) {
      RandomPatternAlgorithm.medallion => 'Vertical Scale (Rows)',
      RandomPatternAlgorithm.folkRunner => 'Vertical Repeat (Rows)',
      RandomPatternAlgorithm.bandedTapestry => 'Band Height Scale (Rows)',
      RandomPatternAlgorithm.floralRosette => 'Rosette Height (Rows)',
      RandomPatternAlgorithm.weaveDraft => 'Weft Repeat (Rows)',
      RandomPatternAlgorithm.starLattice => 'Tile Height (Rows)',
      RandomPatternAlgorithm.autoMix => 'Motif Height (Rows)',
      RandomPatternAlgorithm.textPattern => 'Lettering Height (Rows)',
    };
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool usesTile = config.algorithm.usesTileDimensions;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool showBounds = usesTile && constraints.maxWidth >= 310.0;
            return Row(
              children: <Widget>[
                Expanded(
                  child: PatternSectionTitle(
                    label: _sectionTitle,
                    trailingText: showBounds
                        ? '${RandomPatternConfig.minTileSize}–${RandomPatternConfig.maxTileSize} boxes'
                        : null,
                  ),
                ),
                if (usesTile) ...<Widget>[
                  const SizedBox(width: 8),
                  Tooltip(
                    message: config.linkTileDimensions
                        ? 'Unlink width and height'
                        : 'Link width and height',
                    child: FilterChip(
                      selected: config.linkTileDimensions,
                      onSelected: onToggleLink,
                      avatar: Icon(
                        config.linkTileDimensions
                            ? Icons.link_rounded
                            : Icons.link_off_rounded,
                        size: 15,
                        color: config.linkTileDimensions
                            ? colorScheme.primary
                            : colorScheme.onSurfaceVariant,
                      ),
                      label: Text(
                        config.linkTileDimensions ? 'Linked' : 'Unlinked',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: config.linkTileDimensions
                              ? colorScheme.onPrimaryContainer
                              : colorScheme.onSurface,
                        ),
                      ),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      selectedColor: colorScheme.primaryContainer,
                      side: BorderSide(
                        color: config.linkTileDimensions
                            ? colorScheme.primary
                            : colorScheme.outline,
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 6),
        if (!usesTile)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Text(
              'This pattern structure evaluates stitches without a repeat size.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else ...<Widget>[
          _TileDimensionControl(
            label: _widthLabel,
            value: config.tileWidth,
            displayText: config.linkTileDimensions
                ? '${config.tileWidth} × ${config.tileHeight}'
                : '${config.tileWidth} boxes',
            onChanged: onWidthChanged,
          ),
          if (!config.linkTileDimensions) ...<Widget>[
            const SizedBox(height: 6),
            _TileDimensionControl(
              label: _heightLabel,
              value: config.tileHeight,
              displayText: '${config.tileHeight} boxes',
              onChanged: onHeightChanged,
            ),
          ],
          if (config.algorithm.supportsHalfDrop) ...<Widget>[
            const SizedBox(height: 4),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(
                'Half-Drop Offset',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                'Shifts odd motif columns vertically by half a repeat',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              value: config.halfDropOffset,
              onChanged: onHalfDropChanged,
            ),
          ],
        ],
      ],
    );
  }
}

class _TileDimensionControl extends StatelessWidget {
  const _TileDimensionControl({
    required this.label,
    required this.value,
    required this.displayText,
    required this.onChanged,
  });

  final String label;
  final int value;
  final String displayText;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool canDecrement = value > RandomPatternConfig.minTileSize;
    final bool canIncrement = value < RandomPatternConfig.maxTileSize;
    final double stepperExtent =
        ResponsiveLayout.useCompactTouchTargets(context) ? 34.0 : 28.0;

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.remove_rounded, size: 16),
                tooltip: 'Decrease $label',
                visualDensity: VisualDensity.compact,
                constraints: BoxConstraints(
                  minWidth: stepperExtent,
                  minHeight: stepperExtent,
                ),
                padding: EdgeInsets.zero,
                onPressed: canDecrement ? () => onChanged(value - 1) : null,
              ),
              Container(
                constraints: const BoxConstraints(minWidth: 58),
                alignment: Alignment.center,
                child: Text(
                  displayText,
                  style: AppTheme.tabularStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.primary,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add_rounded, size: 16),
                tooltip: 'Increase $label',
                visualDensity: VisualDensity.compact,
                constraints: BoxConstraints(
                  minWidth: stepperExtent,
                  minHeight: stepperExtent,
                ),
                padding: EdgeInsets.zero,
                onPressed: canIncrement ? () => onChanged(value + 1) : null,
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            ),
            child: Slider(
              value: value
                  .clamp(
                    RandomPatternConfig.minTileSize,
                    RandomPatternConfig.maxTileSize,
                  )
                  .toDouble(),
              min: RandomPatternConfig.minTileSize.toDouble(),
              max: RandomPatternConfig.maxTileSize.toDouble(),
              divisions:
                  RandomPatternConfig.maxTileSize -
                  RandomPatternConfig.minTileSize,
              onChanged: (double v) => onChanged(v.round()),
            ),
          ),
        ],
      ),
    );
  }
}

class PatternDensitySection extends StatelessWidget {
  const PatternDensitySection({
    super.key,
    required this.density,
    required this.presets,
    required this.onChanged,
  });

  final double density;
  final List<int> presets;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final int minPct = (RandomPatternConfig.minDensity * 100).round();
    final int densityPct = (density * 100).round().clamp(minPct, 100);
    final int divisions =
        ((RandomPatternConfig.maxDensity - RandomPatternConfig.minDensity) *
                100)
            .round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Expanded(child: PatternSectionTitle(label: 'Stitch Density')),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                '$densityPct%',
                style: AppTheme.tabularStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3.5,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7.5),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 15),
          ),
          child: Slider(
            key: const Key('random_pattern_density_slider'),
            value: density.clamp(
              RandomPatternConfig.minDensity,
              RandomPatternConfig.maxDensity,
            ),
            min: RandomPatternConfig.minDensity,
            max: RandomPatternConfig.maxDensity,
            divisions: divisions > 0 ? divisions : null,
            label: '$densityPct%',
            onChanged: onChanged,
          ),
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: presets
              .map((int pct) {
                return PatternStyledChoiceChip(
                  label: '$pct%',
                  selected: densityPct == pct,
                  useTabular: true,
                  onSelected: () => onChanged(pct / 100.0),
                );
              })
              .toList(growable: false),
        ),
      ],
    );
  }
}

class PatternPaletteSection extends StatelessWidget {
  const PatternPaletteSection({
    super.key,
    required this.config,
    required this.chartColors,
    required this.colorCounts,
    required this.controllerCustomColors,
    required this.resolvedPalette,
    required this.onModeChanged,
    required this.onColorCountChanged,
    required this.onToggleCustomColor,
    required this.onUseChartColors,
    required this.onClearCustomColors,
  });

  final RandomPatternConfig config;
  final List<Color> chartColors;
  final Map<Color, int> colorCounts;
  final List<Color> controllerCustomColors;
  final List<Color> resolvedPalette;
  final ValueChanged<RandomPatternPaletteMode> onModeChanged;
  final ValueChanged<int> onColorCountChanged;
  final ValueChanged<Color> onToggleCustomColor;
  final VoidCallback onUseChartColors;
  final VoidCallback onClearCustomColors;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const PatternSectionTitle(label: 'Palette'),
        const SizedBox(height: 6),
        SegmentedButton<RandomPatternPaletteMode>(
          key: const Key('random_pattern_palette_selector'),
          showSelectedIcon: false,
          style: const ButtonStyle(
            padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
              EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            ),
            visualDensity: VisualDensity.compact,
          ),
          segments: RandomPatternPaletteMode.values
              .map((RandomPatternPaletteMode mode) {
                return ButtonSegment<RandomPatternPaletteMode>(
                  value: mode,
                  label: Text(
                    mode.label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      height: 1.15,
                    ),
                  ),
                );
              })
              .toList(growable: false),
          selected: <RandomPatternPaletteMode>{config.paletteMode},
          onSelectionChanged: (Set<RandomPatternPaletteMode> selection) {
            if (selection.isNotEmpty) {
              onModeChanged(selection.first);
            }
          },
        ),
        const SizedBox(height: 10),
        switch (config.paletteMode) {
          RandomPatternPaletteMode.auto => _AutoPaletteControls(
            colorCount: config.colorCount,
            onChanged: onColorCountChanged,
          ),
          RandomPatternPaletteMode.chart => _ChartPaletteStatus(
            chartColors: chartColors,
            colorCounts: colorCounts,
            fallbackPalette: resolvedPalette,
          ),
          RandomPatternPaletteMode.custom => _CustomPaletteControls(
            selectedColors: config.customColors,
            chartColors: chartColors,
            controllerCustomColors: controllerCustomColors,
            onToggleColor: onToggleCustomColor,
            onUseChart: onUseChartColors,
            onClear: onClearCustomColors,
          ),
        },
        if (config.paletteMode != RandomPatternPaletteMode.custom) ...<Widget>[
          const SizedBox(height: 4),
          Text(
            config.paletteMode == RandomPatternPaletteMode.auto
                ? 'Curated craft palette of ${config.colorCount} ${config.colorCount == 1 ? 'shade' : 'shades'} seeded by #${config.seed}.'
                : chartColors.isNotEmpty
                ? 'Uses the ${chartColors.length} active stitch ${chartColors.length == 1 ? 'color' : 'colors'} currently on your chart.'
                : 'Falls back to Auto Palette until you paint stitches on the chart.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _AutoPaletteControls extends StatelessWidget {
  const _AutoPaletteControls({
    required this.colorCount,
    required this.onChanged,
  });

  final int colorCount;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Color Count',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              '$colorCount ${colorCount == 1 ? 'color' : 'colors'}',
              style: AppTheme.tabularStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colorScheme.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: List<Widget>.generate(
            RandomPatternConfig.maxColorCount -
                RandomPatternConfig.minColorCount +
                1,
            (int index) {
              final int count = RandomPatternConfig.minColorCount + index;
              return PatternStyledChoiceChip(
                label: '$count',
                selected: colorCount == count,
                useTabular: true,
                onSelected: () => onChanged(count),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ChartPaletteStatus extends StatelessWidget {
  const _ChartPaletteStatus({
    required this.chartColors,
    required this.colorCounts,
    required this.fallbackPalette,
  });

  final List<Color> chartColors;
  final Map<Color, int> colorCounts;
  final List<Color> fallbackPalette;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    if (chartColors.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: colorScheme.outline),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(
              Icons.info_outline_rounded,
              size: 16,
              color: colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Your chart has no painted stitches yet. Using ${fallbackPalette.length} Auto Palette fallback colors until stitches are painted.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: chartColors
          .map((Color color) {
            final String hex = ChartPalette.toHex(color);
            final String name = ChartPalette.nameFor(color) ?? hex;
            final int count = colorCounts[color] ?? 0;
            return Tooltip(
              message: '$name ($hex) • $count stitches',
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: colorScheme.onSurface.withValues(alpha: 0.35),
                  ),
                ),
              ),
            );
          })
          .toList(growable: false),
    );
  }
}

class _CustomPaletteControls extends StatelessWidget {
  const _CustomPaletteControls({
    required this.selectedColors,
    required this.chartColors,
    required this.controllerCustomColors,
    required this.onToggleColor,
    required this.onUseChart,
    required this.onClear,
  });

  final List<Color> selectedColors;
  final List<Color> chartColors;
  final List<Color> controllerCustomColors;
  final ValueChanged<Color> onToggleColor;
  final VoidCallback onUseChart;
  final VoidCallback onClear;

  List<({Color color, String label})> _buildSwatches() {
    final Set<int> seen = <int>{};
    final List<({Color color, String label})> entries =
        <({Color color, String label})>[];

    for (final NamedCraftColor item in ChartPalette.colors) {
      final Color opaque = ChartPalette.forceOpaque(item.color);
      if (seen.add(opaque.toARGB32())) {
        entries.add((color: opaque, label: item.name));
      }
    }
    for (final Color c in controllerCustomColors) {
      final Color opaque = ChartPalette.forceOpaque(c);
      if (seen.add(opaque.toARGB32())) {
        entries.add((
          color: opaque,
          label: ChartPalette.nameFor(opaque) ?? 'Custom',
        ));
      }
    }
    for (final Color c in selectedColors) {
      final Color opaque = ChartPalette.forceOpaque(c);
      if (seen.add(opaque.toARGB32())) {
        entries.add((
          color: opaque,
          label: ChartPalette.nameFor(opaque) ?? 'Selected',
        ));
      }
    }
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final Set<int> selectedArgs = selectedColors
        .map((Color c) => ChartPalette.forceOpaque(c).toARGB32())
        .toSet();
    final List<({Color color, String label})> swatches = _buildSwatches();

    final bool useCompactTouch = ResponsiveLayout.useCompactTouchTargets(
      context,
    );
    final double swatchSize = useCompactTouch ? 30.0 : 26.0;
    final double swatchSpacing = useCompactTouch ? 8.0 : 6.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: <Widget>[
              Text(
                '${selectedColors.length} selected',
                style: AppTheme.tabularStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextButton(
                    onPressed: chartColors.isNotEmpty ? onUseChart : null,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('Use Chart'),
                  ),
                  TextButton(
                    onPressed: selectedColors.isNotEmpty ? onClear : null,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('Clear'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: swatchSpacing,
          runSpacing: swatchSpacing,
          children: swatches
              .map((({Color color, String label}) entry) {
                final bool isSelected = selectedArgs.contains(
                  entry.color.toARGB32(),
                );
                final String hex = ChartPalette.toHex(entry.color);
                final Color checkColor = entry.color.computeLuminance() > 0.55
                    ? AppTheme.slateInk
                    : Colors.white;

                return Tooltip(
                  message: '${entry.label} ($hex)',
                  child: Semantics(
                    button: true,
                    selected: isSelected,
                    label: '${entry.label} $hex',
                    child: InkWell(
                      onTap: () => onToggleColor(entry.color),
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        width: swatchSize,
                        height: swatchSize,
                        decoration: BoxDecoration(
                          color: entry.color,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: isSelected
                                ? colorScheme.primary
                                : colorScheme.onSurface.withValues(alpha: 0.28),
                            width: isSelected ? 2.2 : 1.0,
                          ),
                        ),
                        child: isSelected
                            ? Center(
                                child: Icon(
                                  Icons.check_rounded,
                                  size: 15,
                                  color: checkColor,
                                ),
                              )
                            : null,
                      ),
                    ),
                  ),
                );
              })
              .toList(growable: false),
        ),
        if (selectedColors.isEmpty) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            'Select 1 or more swatches above (uses Auto Palette while empty).',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class PatternSeedSection extends StatelessWidget {
  const PatternSeedSection({
    super.key,
    required this.seedController,
    required this.seedFocusNode,
    required this.seedError,
    required this.lockSeed,
    required this.onSeedChanged,
    required this.onSeedSubmitted,
    required this.onNewSeed,
    required this.onLockSeedChanged,
  });

  final TextEditingController seedController;
  final FocusNode seedFocusNode;
  final String? seedError;
  final bool lockSeed;
  final ValueChanged<String> onSeedChanged;
  final ValueChanged<String> onSeedSubmitted;
  final VoidCallback onNewSeed;
  final ValueChanged<bool> onLockSeedChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const PatternSectionTitle(label: 'Reproducibility & Seed'),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final Widget seedField = TextField(
              key: const Key('random_pattern_seed_input'),
              controller: seedController,
              focusNode: seedFocusNode,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              autocorrect: false,
              enableSuggestions: false,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              style: AppTheme.tabularStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
              decoration: InputDecoration(
                labelText:
                    'Seed (${RandomPatternConfig.minSeed}–${RandomPatternConfig.maxSeed})',
                errorText: seedError,
                errorMaxLines: 2,
              ),
              onChanged: onSeedChanged,
              onSubmitted: onSeedSubmitted,
            );

            final Widget newSeedButton = OutlinedButton.icon(
              key: const Key('random_pattern_new_seed_button'),
              onPressed: onNewSeed,
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
              icon: const Icon(Icons.casino_outlined, size: 17),
              label: const Text('New Seed'),
            );

            if (constraints.maxWidth < 270.0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  seedField,
                  const SizedBox(height: 8),
                  newSeedButton,
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(child: seedField),
                const SizedBox(width: 8),
                newSeedButton,
              ],
            );
          },
        ),
        const SizedBox(height: 4),
        SwitchListTile.adaptive(
          key: const Key('random_pattern_lock_seed_switch'),
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(
            'Lock Seed',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            'When locked, Generate keeps this exact seed',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          value: lockSeed,
          onChanged: onLockSeedChanged,
        ),
      ],
    );
  }
}

class PatternPlacementSection extends StatelessWidget {
  const PatternPlacementSection({
    super.key,
    required this.fillEmptyOnly,
    required this.isChartFull,
    required this.onChanged,
  });

  final bool fillEmptyOnly;
  final bool isChartFull;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const PatternSectionTitle(label: 'Placement Target'),
        const SizedBox(height: 6),
        SegmentedButton<bool>(
          key: const Key('random_pattern_placement_selector'),
          showSelectedIcon: false,
          style: const ButtonStyle(
            padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
              EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            ),
            visualDensity: VisualDensity.compact,
          ),
          segments: const <ButtonSegment<bool>>[
            ButtonSegment<bool>(
              value: false,
              label: Text(
                'Replace Chart',
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ButtonSegment<bool>(
              value: true,
              label: Text(
                'Fill Empty Only',
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          selected: <bool>{fillEmptyOnly},
          onSelectionChanged: (Set<bool> selection) {
            if (selection.isNotEmpty) {
              onChanged(selection.first);
            }
          },
        ),
        const SizedBox(height: 6),
        Text(
          fillEmptyOnly
              ? (isChartFull
                    ? 'Keeps existing stitches (chart currently has no empty boxes).'
                    : 'Keeps existing stitches and fills unpainted boxes only.')
              : 'Replaces the current grid pattern (Undo is always supported).',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class PatternSectionTitle extends StatelessWidget {
  const PatternSectionTitle({
    super.key,
    required this.label,
    this.trailingText,
  });

  final String label;
  final String? trailingText;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (trailingText != null) ...<Widget>[
          const SizedBox(width: 8),
          Text(
            trailingText!,
            textAlign: TextAlign.right,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.tabularStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class PatternStyledChoiceChip extends StatelessWidget {
  const PatternStyledChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.useTabular = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;
  final bool useTabular;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color textColor = selected
        ? colorScheme.onPrimaryContainer
        : colorScheme.onSurface;
    final TextStyle labelStyle = useTabular
        ? AppTheme.tabularStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: textColor,
          )
        : TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: textColor,
          );

    return ChoiceChip(
      label: Text(label, style: labelStyle),
      selected: selected,
      onSelected: (_) => onSelected(),
      showCheckmark: false,
      selectedColor: colorScheme.primaryContainer,
      backgroundColor: colorScheme.surfaceContainerLowest,
      side: BorderSide(
        color: selected ? colorScheme.primary : colorScheme.outline,
      ),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    );
  }
}
