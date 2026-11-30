import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive_layout.dart';
import '../../color_palette/models/craft_palette.dart';
import '../../color_palette/widgets/color_swatch_button.dart';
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
              .where(
                (RandomPatternAlgorithm algo) =>
                    algo != RandomPatternAlgorithm.textPattern,
              )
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
    this.compactLabelOf,
    required this.description,
    required this.onChanged,
  });

  final String title;
  final Key? segmentedKey;
  final T value;
  final List<T> values;
  final String Function(T item) labelOf;
  final String Function(T item)? compactLabelOf;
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
        _ResponsiveSegmentedControl<T>(
          segmentedKey: segmentedKey,
          value: value,
          values: values,
          labelOf: labelOf,
          compactLabelOf: compactLabelOf,
          onChanged: onChanged,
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

class _ResponsiveSegmentedControl<T> extends StatelessWidget {
  const _ResponsiveSegmentedControl({
    required this.segmentedKey,
    required this.value,
    required this.values,
    required this.labelOf,
    required this.onChanged,
    this.compactLabelOf,
    this.fontSize = 12.0,
  });

  final Key? segmentedKey;
  final T value;
  final List<T> values;
  final String Function(T item) labelOf;
  final String Function(T item)? compactLabelOf;
  final ValueChanged<T> onChanged;
  final double fontSize;

  bool _labelsFitSingleLine(
    BuildContext context,
    List<String> labels,
    double maxWidth,
    TextStyle labelStyle,
  ) {
    if (labels.isEmpty || !maxWidth.isFinite) {
      return true;
    }
    final double segmentWidth = maxWidth / labels.length;
    final double availableTextWidth = segmentWidth - 22.0;
    if (availableTextWidth <= 20.0) {
      return false;
    }
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final TextDirection direction = Directionality.of(context);
    for (final String text in labels) {
      final TextPainter painter = TextPainter(
        text: TextSpan(text: text, style: labelStyle),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      if (painter.width > availableTextWidth) {
        return false;
      }
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final bool useTouch = ResponsiveLayout.useCompactTouchTargets(context);
    final double targetHeight = useTouch
        ? ResponsiveLayout.minTouchTargetSize
        : 36.0;
    final TextStyle labelStyle = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w600,
      height: 1.15,
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final List<String> fullLabels = values
            .map(labelOf)
            .toList(growable: false);
        List<String>? activeLabels;

        if (_labelsFitSingleLine(
          context,
          fullLabels,
          constraints.maxWidth,
          labelStyle,
        )) {
          activeLabels = fullLabels;
        } else if (compactLabelOf != null) {
          final List<String> compactLabels = values
              .map(compactLabelOf!)
              .toList(growable: false);
          if (_labelsFitSingleLine(
            context,
            compactLabels,
            constraints.maxWidth,
            labelStyle,
          )) {
            activeLabels = compactLabels;
          }
        }

        if (activeLabels == null) {
          return Wrap(
            key: segmentedKey,
            spacing: 6,
            runSpacing: 6,
            children: values
                .map((T item) {
                  return PatternStyledChoiceChip(
                    label: labelOf(item),
                    selected: item == value,
                    onSelected: () => onChanged(item),
                  );
                })
                .toList(growable: false),
          );
        }

        return SegmentedButton<T>(
          key: segmentedKey,
          showSelectedIcon: false,
          style: ButtonStyle(
            padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
              EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            ),
            minimumSize: WidgetStatePropertyAll<Size>(Size(0, targetHeight)),
            tapTargetSize: useTouch
                ? MaterialTapTargetSize.padded
                : MaterialTapTargetSize.shrinkWrap,
            visualDensity: useTouch
                ? VisualDensity.standard
                : VisualDensity.compact,
          ),
          segments: List<ButtonSegment<T>>.generate(values.length, (int index) {
            return ButtonSegment<T>(
              value: values[index],
              label: Text(
                activeLabels![index],
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: labelStyle,
              ),
            );
          }, growable: false),
          selected: <T>{value},
          onSelectionChanged: (Set<T> selection) {
            if (selection.isNotEmpty) {
              onChanged(selection.first);
            }
          },
        );
      },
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
      RandomPatternAlgorithm.diamondLattice => 'Lattice Repeat Size',
      RandomPatternAlgorithm.chevronZigzag => 'Chevron Repeat Size',
      RandomPatternAlgorithm.mandalaMedallion => 'Medallion Scale',
      RandomPatternAlgorithm.floralBotanical => 'Floral Repeat Size',
      RandomPatternAlgorithm.nordicStar => 'Star Repeat Size',
      RandomPatternAlgorithm.ginghamPlaid => 'Plaid Check Size',
      RandomPatternAlgorithm.basketWeave => 'Weave Block Size',
      RandomPatternAlgorithm.mosaicTile => 'Tile Repeat Size',
      RandomPatternAlgorithm.tribalKilim => 'Kilim Repeat Size',
      RandomPatternAlgorithm.polkaScatter => 'Motif Spacing',
      RandomPatternAlgorithm.heartSampler => 'Heart Repeat Size',
      RandomPatternAlgorithm.christmasTree => 'Tree Repeat Size',
      RandomPatternAlgorithm.sacredCross => 'Cross Repeat Size',
      RandomPatternAlgorithm.stainedGlass => 'Window Pane Size',
      RandomPatternAlgorithm.textPattern => 'Text Scale',
    };
  }

  String get _widthLabel {
    if (config.linkTileDimensions) {
      return switch (config.algorithm) {
        RandomPatternAlgorithm.mandalaMedallion => 'Ring Spacing Scale',
        RandomPatternAlgorithm.tribalKilim => 'Kilim Step (W × H)',
        RandomPatternAlgorithm.chevronZigzag => 'Chevron Scale (W × H)',
        RandomPatternAlgorithm.floralBotanical => 'Floral Size (W × H)',
        RandomPatternAlgorithm.basketWeave => 'Block Repeat (W × H)',
        RandomPatternAlgorithm.ginghamPlaid => 'Check Repeat (W × H)',
        RandomPatternAlgorithm.nordicStar => 'Star Tile Size (W × H)',
        RandomPatternAlgorithm.diamondLattice => 'Diamond Size (W × H)',
        RandomPatternAlgorithm.mosaicTile => 'Tile Size (W × H)',
        RandomPatternAlgorithm.polkaScatter => 'Scatter Cell (W × H)',
        RandomPatternAlgorithm.heartSampler => 'Heart Size (W × H)',
        RandomPatternAlgorithm.christmasTree => 'Tree Size (W × H)',
        RandomPatternAlgorithm.sacredCross => 'Cross Size (W × H)',
        RandomPatternAlgorithm.stainedGlass => 'Pane Size (W × H)',
        RandomPatternAlgorithm.autoMix => 'Motif Size (W × H)',
        RandomPatternAlgorithm.textPattern => 'Lettering Scale (W × H)',
      };
    }
    return switch (config.algorithm) {
      RandomPatternAlgorithm.mandalaMedallion => 'Horizontal Scale (Cols)',
      RandomPatternAlgorithm.tribalKilim => 'Horizontal Repeat (Cols)',
      RandomPatternAlgorithm.chevronZigzag => 'Chevron Width (Cols)',
      RandomPatternAlgorithm.floralBotanical => 'Floral Width (Cols)',
      RandomPatternAlgorithm.basketWeave => 'Warp Block (Cols)',
      RandomPatternAlgorithm.ginghamPlaid => 'Plaid Width (Cols)',
      RandomPatternAlgorithm.nordicStar => 'Star Width (Cols)',
      RandomPatternAlgorithm.diamondLattice => 'Diamond Width (Cols)',
      RandomPatternAlgorithm.mosaicTile => 'Tile Width (Cols)',
      RandomPatternAlgorithm.polkaScatter => 'Scatter Width (Cols)',
      RandomPatternAlgorithm.heartSampler => 'Heart Width (Cols)',
      RandomPatternAlgorithm.christmasTree => 'Tree Width (Cols)',
      RandomPatternAlgorithm.sacredCross => 'Cross Width (Cols)',
      RandomPatternAlgorithm.stainedGlass => 'Pane Width (Cols)',
      RandomPatternAlgorithm.autoMix => 'Motif Width (Cols)',
      RandomPatternAlgorithm.textPattern => 'Lettering Width (Cols)',
    };
  }

  String get _heightLabel {
    return switch (config.algorithm) {
      RandomPatternAlgorithm.mandalaMedallion => 'Vertical Scale (Rows)',
      RandomPatternAlgorithm.tribalKilim => 'Vertical Repeat (Rows)',
      RandomPatternAlgorithm.chevronZigzag => 'Chevron Height (Rows)',
      RandomPatternAlgorithm.floralBotanical => 'Floral Height (Rows)',
      RandomPatternAlgorithm.basketWeave => 'Weft Block (Rows)',
      RandomPatternAlgorithm.ginghamPlaid => 'Plaid Height (Rows)',
      RandomPatternAlgorithm.nordicStar => 'Star Height (Rows)',
      RandomPatternAlgorithm.diamondLattice => 'Diamond Height (Rows)',
      RandomPatternAlgorithm.mosaicTile => 'Tile Height (Rows)',
      RandomPatternAlgorithm.polkaScatter => 'Scatter Height (Rows)',
      RandomPatternAlgorithm.heartSampler => 'Heart Height (Rows)',
      RandomPatternAlgorithm.christmasTree => 'Tree Height (Rows)',
      RandomPatternAlgorithm.sacredCross => 'Cross Height (Rows)',
      RandomPatternAlgorithm.stainedGlass => 'Pane Height (Rows)',
      RandomPatternAlgorithm.autoMix => 'Motif Height (Rows)',
      RandomPatternAlgorithm.textPattern => 'Lettering Height (Rows)',
    };
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool usesTile = config.algorithm.usesTileDimensions;
    final bool useTouch = ResponsiveLayout.useCompactTouchTargets(context);

    final Widget linkChip = Tooltip(
      message: config.linkTileDimensions
          ? 'Unlink width and height'
          : 'Link width and height',
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: useTouch ? ResponsiveLayout.minTouchTargetSize : 0.0,
        ),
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
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: config.linkTileDimensions
                  ? colorScheme.onPrimaryContainer
                  : colorScheme.onSurface,
            ),
          ),
          showCheckmark: false,
          visualDensity: useTouch
              ? VisualDensity.standard
              : VisualDensity.compact,
          materialTapTargetSize: useTouch
              ? MaterialTapTargetSize.padded
              : MaterialTapTargetSize.shrinkWrap,
          selectedColor: colorScheme.primaryContainer,
          side: BorderSide(
            color: config.linkTileDimensions
                ? colorScheme.primary
                : colorScheme.outline,
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool showBounds = usesTile && constraints.maxWidth >= 320.0;
            final PatternSectionTitle headerTitle = PatternSectionTitle(
              label: _sectionTitle,
              trailingText: showBounds
                  ? '${RandomPatternConfig.minTileSize}–${RandomPatternConfig.maxTileSize} boxes'
                  : null,
            );
            if (constraints.maxWidth < 260.0 && usesTile) {
              return Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: <Widget>[headerTitle, linkChip],
              );
            }
            return Row(
              children: <Widget>[
                Expanded(child: headerTitle),
                if (usesTile) ...<Widget>[const SizedBox(width: 8), linkChip],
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
              dense: !useTouch,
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
    final bool useTouch = ResponsiveLayout.useCompactTouchTargets(context);
    final double stepperExtent = ResponsiveLayout.interactiveTargetSize(
      context,
      desktopSize: 32.0,
    );

    final Widget decrementButton = IconButton(
      icon: const Icon(Icons.remove_rounded, size: 17),
      tooltip: 'Decrease $label',
      visualDensity: useTouch ? VisualDensity.standard : VisualDensity.compact,
      constraints: BoxConstraints(
        minWidth: stepperExtent,
        minHeight: stepperExtent,
      ),
      padding: EdgeInsets.zero,
      onPressed: canDecrement ? () => onChanged(value - 1) : null,
    );

    final Widget valueReadout = Container(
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
    );

    final Widget incrementButton = IconButton(
      icon: const Icon(Icons.add_rounded, size: 17),
      tooltip: 'Increase $label',
      visualDensity: useTouch ? VisualDensity.standard : VisualDensity.compact,
      constraints: BoxConstraints(
        minWidth: stepperExtent,
        minHeight: stepperExtent,
      ),
      padding: EdgeInsets.zero,
      onPressed: canIncrement ? () => onChanged(value + 1) : null,
    );

    final TextStyle? labelStyle = theme.textTheme.bodySmall?.copyWith(
      color: colorScheme.onSurface,
      fontWeight: FontWeight.w600,
    );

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
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final bool stackHeader = useTouch && constraints.maxWidth < 290.0;
              if (stackHeader) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: labelStyle,
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        decrementButton,
                        valueReadout,
                        incrementButton,
                      ],
                    ),
                  ],
                );
              }
              return Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 2,
                      style: labelStyle,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  decrementButton,
                  valueReadout,
                  incrementButton,
                ],
              );
            },
          ),
          SliderTheme(
            data: _buildSliderTheme(context, trackHeight: 3.0),
            child: Slider(
              value: value
                  .clamp(
                    RandomPatternConfig.minTileSize,
                    RandomPatternConfig.maxTileSize,
                  )
                  .toDouble(),
              min: RandomPatternConfig.minTileSize.toDouble(),
              max: RandomPatternConfig.maxTileSize.toDouble(),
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
          data: _buildSliderTheme(context, trackHeight: 3.5),
          child: Slider(
            key: const Key('random_pattern_density_slider'),
            value: density.clamp(
              RandomPatternConfig.minDensity,
              RandomPatternConfig.maxDensity,
            ),
            min: RandomPatternConfig.minDensity,
            max: RandomPatternConfig.maxDensity,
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

/// Quick-tuning sliders for the active pattern design configuration.
class PatternDesignSlidersSection extends StatelessWidget {
  const PatternDesignSlidersSection({
    super.key,
    required this.config,
    required this.onScaleChanged,
    required this.onHeightChanged,
    required this.onDensityChanged,
    required this.onBorderThicknessChanged,
  });

  final RandomPatternConfig config;
  final ValueChanged<int> onScaleChanged;
  final ValueChanged<int> onHeightChanged;
  final ValueChanged<double> onDensityChanged;
  final ValueChanged<int> onBorderThicknessChanged;

  @override
  Widget build(BuildContext context) {
    final int minPct = (RandomPatternConfig.minDensity * 100).round();
    final int densityPct = (config.density * 100).round().clamp(minPct, 100);
    final String scaleLabel = config.linkTileDimensions
        ? '${config.tileWidth} boxes'
        : '${config.tileWidth}×${config.tileHeight}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const PatternSectionTitle(label: 'Design Tuning'),
        const SizedBox(height: 8),
        _DesignSliderRow(
          sliderKey: const Key('random_pattern_design_scale_slider'),
          label: config.linkTileDimensions ? 'Motif Scale' : 'Motif Width',
          valueLabel: config.linkTileDimensions
              ? scaleLabel
              : '${config.tileWidth} cols',
          value: config.tileWidth
              .clamp(
                RandomPatternConfig.minTileSize,
                RandomPatternConfig.maxTileSize,
              )
              .toDouble(),
          min: RandomPatternConfig.minTileSize.toDouble(),
          max: RandomPatternConfig.maxTileSize.toDouble(),
          onChanged: (double v) => onScaleChanged(v.round()),
        ),
        if (!config.linkTileDimensions) ...<Widget>[
          const SizedBox(height: 6),
          _DesignSliderRow(
            sliderKey: const Key('random_pattern_design_height_slider'),
            label: 'Motif Height',
            valueLabel: '${config.tileHeight} rows',
            value: config.tileHeight
                .clamp(
                  RandomPatternConfig.minTileSize,
                  RandomPatternConfig.maxTileSize,
                )
                .toDouble(),
            min: RandomPatternConfig.minTileSize.toDouble(),
            max: RandomPatternConfig.maxTileSize.toDouble(),
            onChanged: (double v) => onHeightChanged(v.round()),
          ),
        ],
        const SizedBox(height: 6),
        _DesignSliderRow(
          sliderKey: const Key('random_pattern_design_density_slider'),
          label: 'Stitch Density',
          valueLabel: '$densityPct%',
          value: config.density.clamp(
            RandomPatternConfig.minDensity,
            RandomPatternConfig.maxDensity,
          ),
          min: RandomPatternConfig.minDensity,
          max: RandomPatternConfig.maxDensity,
          onChanged: onDensityChanged,
        ),
      ],
    );
  }
}

class _DesignSliderRow extends StatelessWidget {
  const _DesignSliderRow({
    required this.sliderKey,
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final Key sliderKey;
  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                valueLabel,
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
          data: _buildSliderTheme(context, trackHeight: 3.0),
          child: Slider(
            key: sliderKey,
            value: value,
            min: min,
            max: max,
            label: valueLabel,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}

SliderThemeData _buildSliderTheme(
  BuildContext context, {
  required double trackHeight,
}) {
  final bool useTouch = ResponsiveLayout.useCompactTouchTargets(context);
  return SliderTheme.of(context).copyWith(
    trackHeight: trackHeight,
    thumbShape: RoundSliderThumbShape(enabledThumbRadius: useTouch ? 8.5 : 7.0),
    overlayShape: RoundSliderOverlayShape(
      overlayRadius: useTouch ? 22.0 : 16.0,
    ),
  );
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

  String _compactModeLabel(RandomPatternPaletteMode mode) {
    return switch (mode) {
      RandomPatternPaletteMode.auto => 'Auto',
      RandomPatternPaletteMode.custom => 'Custom',
    };
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const PatternSectionTitle(label: 'Palette'),
        const SizedBox(height: 6),
        _ResponsiveSegmentedControl<RandomPatternPaletteMode>(
          segmentedKey: const Key('random_pattern_palette_selector'),
          value: config.paletteMode,
          values: RandomPatternPaletteMode.values,
          labelOf: (RandomPatternPaletteMode mode) => mode.label,
          compactLabelOf: _compactModeLabel,
          fontSize: 11.5,
          onChanged: onModeChanged,
        ),
        const SizedBox(height: 10),
        switch (config.paletteMode) {
          RandomPatternPaletteMode.auto => _AutoPaletteControls(
            colorCount: config.colorCount,
            onChanged: onColorCountChanged,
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
    final double swatchSize = ResponsiveLayout.interactiveTargetSize(
      context,
      desktopSize: 28.0,
    );
    final double swatchSpacing = useCompactTouch ? 8.0 : 6.0;
    final ButtonStyle actionStyle = TextButton.styleFrom(
      padding: EdgeInsets.symmetric(
        horizontal: useCompactTouch ? 10 : 8,
        vertical: useCompactTouch ? 8 : 4,
      ),
      minimumSize: Size(
        0,
        useCompactTouch ? ResponsiveLayout.minTouchTargetSize : 32.0,
      ),
      tapTargetSize: useCompactTouch
          ? MaterialTapTargetSize.padded
          : MaterialTapTargetSize.shrinkWrap,
    );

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
                    style: actionStyle,
                    child: const Text('Use Chart'),
                  ),
                  TextButton(
                    onPressed: selectedColors.isNotEmpty ? onClear : null,
                    style: actionStyle,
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
                return ColorSwatchButton(
                  swatchKey: ValueKey<String>(
                    'random_pattern_custom_swatch_$hex',
                  ),
                  color: entry.color,
                  tooltip: '${entry.label} ($hex)',
                  semanticLabel: '${entry.label} $hex',
                  selected: isSelected,
                  size: swatchSize,
                  onTap: () => onToggleColor(entry.color),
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
    required this.onSeedChanged,
    required this.onSeedSubmitted,
    required this.onNewSeed,
  });

  final TextEditingController seedController;
  final FocusNode seedFocusNode;
  final String? seedError;
  final ValueChanged<String> onSeedChanged;
  final ValueChanged<String> onSeedSubmitted;
  final VoidCallback onNewSeed;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool useTouch = ResponsiveLayout.useCompactTouchTargets(context);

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
              style: OutlinedButton.styleFrom(
                minimumSize: Size(
                  0,
                  useTouch ? ResponsiveLayout.minTouchTargetSize : 42.0,
                ),
                tapTargetSize: useTouch
                    ? MaterialTapTargetSize.padded
                    : MaterialTapTargetSize.shrinkWrap,
              ),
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
          flex: 3,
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
          Flexible(
            flex: 2,
            child: Text(
              trailingText!,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.tabularStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: colorScheme.onSurfaceVariant,
              ),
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
    final bool useTouch = ResponsiveLayout.useCompactTouchTargets(context);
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

    final Widget chip = ChoiceChip(
      label: Text(label, style: labelStyle),
      selected: selected,
      onSelected: (_) => onSelected(),
      showCheckmark: false,
      selectedColor: colorScheme.primaryContainer,
      backgroundColor: colorScheme.surfaceContainerLowest,
      side: BorderSide(
        color: selected ? colorScheme.primary : colorScheme.outline,
      ),
      visualDensity: useTouch ? VisualDensity.standard : VisualDensity.compact,
      materialTapTargetSize: useTouch
          ? MaterialTapTargetSize.padded
          : MaterialTapTargetSize.shrinkWrap,
      padding: EdgeInsets.symmetric(
        horizontal: useTouch ? 10 : 8,
        vertical: useTouch ? 6 : 4,
      ),
    );

    if (!useTouch) {
      return chip;
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: ResponsiveLayout.minTouchTargetSize,
        minHeight: ResponsiveLayout.minTouchTargetSize,
      ),
      child: chip,
    );
  }
}
