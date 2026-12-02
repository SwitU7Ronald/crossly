import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive_layout.dart';
import '../../../core/widgets/responsive_segmented_control.dart';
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
                return StyledChoiceChip(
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
        const PatternSectionTitle(label: 'Border Frame'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: PatternBorderStyle.values
              .map((PatternBorderStyle style) {
                return StyledChoiceChip(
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
                          child: StyledChoiceChip(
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
        ResponsiveSegmentedControl<T>(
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

class PatternSymmetrySection extends StatelessWidget {
  const PatternSymmetrySection({
    super.key,
    required this.symmetry,
    required this.algorithm,
    required this.halfDropOffset,
    required this.onChanged,
  });

  final PatternSymmetry symmetry;
  final RandomPatternAlgorithm algorithm;
  final bool halfDropOffset;
  final ValueChanged<PatternSymmetry> onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final PatternSymmetry effective = symmetry.resolveEffective(
      algorithm,
      halfDropOffset: halfDropOffset,
    );

    final String helperText = symmetry == PatternSymmetry.auto
        ? (algorithm == RandomPatternAlgorithm.autoMix
              ? 'Matches the natural symmetry of the selected craft structure.'
              : 'Using ${effective.label} symmetry for ${algorithm.label}.')
        : 'Forces ${symmetry.label.toLowerCase()} symmetry across the inner motif field.';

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
                return StyledChoiceChip(
                  label: sym.label,
                  selected: sym == symmetry,
                  onSelected: () => onChanged(sym),
                );
              })
              .toList(growable: false),
        ),
        const SizedBox(height: 6),
        Text(
          helperText,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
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
      RandomPatternAlgorithm.polkaScatter => 'Scatter Cell Size',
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
          key: const Key('random_pattern_link_tile_chip'),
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
        if (usesTile) ...<Widget>[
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
              key: const Key('random_pattern_half_drop_switch'),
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

class _TileDimensionControl extends StatefulWidget {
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
  State<_TileDimensionControl> createState() => _TileDimensionControlState();
}

class _TileDimensionControlState extends State<_TileDimensionControl> {
  double? _dragValue;
  int? _lastDispatched;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final int activeValue = (_dragValue?.round() ?? widget.value).clamp(
      RandomPatternConfig.minTileSize,
      RandomPatternConfig.maxTileSize,
    );
    final bool canDecrement = activeValue > RandomPatternConfig.minTileSize;
    final bool canIncrement = activeValue < RandomPatternConfig.maxTileSize;
    final bool useTouch = ResponsiveLayout.useCompactTouchTargets(context);
    final double stepperExtent = ResponsiveLayout.interactiveTargetSize(
      context,
      desktopSize: 32.0,
    );

    final Widget decrementButton = IconButton(
      icon: const Icon(Icons.remove_rounded, size: 17),
      tooltip: 'Decrease ${widget.label}',
      visualDensity: useTouch ? VisualDensity.standard : VisualDensity.compact,
      constraints: BoxConstraints(
        minWidth: stepperExtent,
        minHeight: stepperExtent,
      ),
      padding: EdgeInsets.zero,
      onPressed: canDecrement ? () => widget.onChanged(activeValue - 1) : null,
    );

    final Widget valueReadout = Container(
      constraints: const BoxConstraints(minWidth: 58),
      alignment: Alignment.center,
      child: Text(
        _dragValue != null ? '$activeValue' : widget.displayText,
        style: AppTheme.tabularStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: colorScheme.primary,
        ),
      ),
    );

    final Widget incrementButton = IconButton(
      icon: const Icon(Icons.add_rounded, size: 17),
      tooltip: 'Increase ${widget.label}',
      visualDensity: useTouch ? VisualDensity.standard : VisualDensity.compact,
      constraints: BoxConstraints(
        minWidth: stepperExtent,
        minHeight: stepperExtent,
      ),
      padding: EdgeInsets.zero,
      onPressed: canIncrement ? () => widget.onChanged(activeValue + 1) : null,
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
                      widget.label,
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
                      widget.label,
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
              value: (_dragValue ?? widget.value.toDouble()).clamp(
                RandomPatternConfig.minTileSize.toDouble(),
                RandomPatternConfig.maxTileSize.toDouble(),
              ),
              min: RandomPatternConfig.minTileSize.toDouble(),
              max: RandomPatternConfig.maxTileSize.toDouble(),
              onChanged: (double v) {
                setState(() => _dragValue = v);
                final int rounded = v.round();
                if (_lastDispatched != rounded) {
                  _lastDispatched = rounded;
                  widget.onChanged(rounded);
                }
              },
              onChangeEnd: (double v) {
                _lastDispatched = null;
                setState(() => _dragValue = null);
                widget.onChanged(v.round());
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Quick-tuning sliders for the active pattern or text design configuration.
class PatternDesignSlidersSection extends StatelessWidget {
  const PatternDesignSlidersSection({
    super.key,
    required this.config,
    required this.onDensityChanged,
    required this.onStrokeThicknessChanged,
    required this.onMotifSpacingChanged,
    required this.onPatternRotationChanged,
    required this.onPatternJitterChanged,
    this.isTextMode = false,
  });

  final RandomPatternConfig config;
  final ValueChanged<double> onDensityChanged;
  final ValueChanged<int> onStrokeThicknessChanged;
  final ValueChanged<int> onMotifSpacingChanged;
  final ValueChanged<int> onPatternRotationChanged;
  final ValueChanged<double> onPatternJitterChanged;
  final bool isTextMode;

  @override
  Widget build(BuildContext context) {
    final int densityPct = (config.density * 100).round().clamp(
      (RandomPatternConfig.minDensity * 100).round(),
      100,
    );
    final int jitterPct = (config.patternJitter * 100).round().clamp(0, 100);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PatternSectionTitle(
          label: isTextMode ? 'Text Stitch Tuning' : 'Design Tuning',
        ),
        const SizedBox(height: 8),
        PatternDesignSliderRow(
          sliderKey: const Key('random_pattern_stroke_thickness_slider'),
          label: isTextMode ? 'Stroke Boldness' : 'Stroke Thickness',
          valueLabel: '${config.strokeThickness}×',
          valueLabelBuilder: (double v) => '${v.round()}×',
          isInteger: true,
          value: config.strokeThickness.toDouble(),
          min: RandomPatternConfig.minStrokeThickness.toDouble(),
          max: RandomPatternConfig.maxStrokeThickness.toDouble(),
          onChanged: (double v) => onStrokeThicknessChanged(v.round()),
        ),
        if (!isTextMode) ...<Widget>[
          const SizedBox(height: 6),
          PatternDesignSliderRow(
            sliderKey: const Key('random_pattern_motif_spacing_slider'),
            label: 'Motif Spacing',
            valueLabel:
                '${config.motifSpacing} ${config.motifSpacing == 1 ? 'box' : 'boxes'}',
            valueLabelBuilder: (double v) {
              final int n = v.round();
              return '$n ${n == 1 ? 'box' : 'boxes'}';
            },
            isInteger: true,
            value: config.motifSpacing.toDouble(),
            min: RandomPatternConfig.minMotifSpacing.toDouble(),
            max: RandomPatternConfig.maxMotifSpacing.toDouble(),
            onChanged: (double v) => onMotifSpacingChanged(v.round()),
          ),
        ],
        const SizedBox(height: 6),
        PatternDesignSliderRow(
          sliderKey: const Key('random_pattern_rotation_slider'),
          label: isTextMode ? 'Text Rotation' : 'Pattern Rotation',
          valueLabel: '${config.patternRotation}°',
          valueLabelBuilder: (double v) =>
              '${v.round().clamp(RandomPatternConfig.minPatternRotation, RandomPatternConfig.maxPatternRotation)}°',
          isInteger: true,
          value: config.patternRotation.toDouble(),
          min: RandomPatternConfig.minPatternRotation.toDouble(),
          max: RandomPatternConfig.maxPatternRotation.toDouble(),
          onChanged: (double v) => onPatternRotationChanged(
            v.round().clamp(
              RandomPatternConfig.minPatternRotation,
              RandomPatternConfig.maxPatternRotation,
            ),
          ),
        ),
        const SizedBox(height: 6),
        PatternDesignSliderRow(
          sliderKey: const Key('random_pattern_density_slider'),
          label: 'Stitch Density',
          valueLabel: '$densityPct%',
          valueLabelBuilder: (double v) => '${(v * 100).round()}%',
          value: config.density.clamp(
            RandomPatternConfig.minDensity,
            RandomPatternConfig.maxDensity,
          ),
          min: RandomPatternConfig.minDensity,
          max: RandomPatternConfig.maxDensity,
          onChanged: onDensityChanged,
        ),
        const SizedBox(height: 6),
        PatternDesignSliderRow(
          sliderKey: const Key('random_pattern_jitter_slider'),
          label: 'Organic Variation',
          valueLabel: '$jitterPct%',
          valueLabelBuilder: (double v) => '${(v * 100).round()}%',
          value: config.patternJitter.clamp(
            RandomPatternConfig.minPatternJitter,
            RandomPatternConfig.maxPatternJitter,
          ),
          min: RandomPatternConfig.minPatternJitter,
          max: RandomPatternConfig.maxPatternJitter,
          onChanged: onPatternJitterChanged,
        ),
      ],
    );
  }
}

class PatternDesignSliderRow extends StatefulWidget {
  const PatternDesignSliderRow({
    super.key,
    required this.sliderKey,
    required this.label,
    required this.valueLabel,
    this.valueLabelBuilder,
    this.isInteger = false,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final Key sliderKey;
  final String label;
  final String valueLabel;
  final String Function(double value)? valueLabelBuilder;
  final bool isInteger;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  State<PatternDesignSliderRow> createState() => _PatternDesignSliderRowState();
}

class _PatternDesignSliderRowState extends State<PatternDesignSliderRow> {
  double? _dragValue;
  Timer? _throttleTimer;
  double? _pendingValue;
  int? _lastDispatchedInt;

  @override
  void dispose() {
    _throttleTimer?.cancel();
    super.dispose();
  }

  void _dispatchValue(double v) {
    if (widget.isInteger) {
      final int rounded = v.round();
      if (_lastDispatchedInt == rounded) {
        return;
      }
      _lastDispatchedInt = rounded;
      widget.onChanged(rounded.toDouble());
      return;
    }

    _pendingValue = v;
    if (_throttleTimer?.isActive ?? false) {
      return;
    }
    _throttleTimer = Timer(const Duration(milliseconds: 16), () {
      final double? latest = _pendingValue;
      _pendingValue = null;
      if (latest != null && mounted) {
        widget.onChanged(latest);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final double effectiveValue = (_dragValue ?? widget.value).clamp(
      widget.min,
      widget.max,
    );
    final String displayLabel =
        _dragValue != null && widget.valueLabelBuilder != null
        ? widget.valueLabelBuilder!(effectiveValue)
        : widget.valueLabel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                widget.label,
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
                displayLabel,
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
            key: widget.sliderKey,
            value: effectiveValue,
            min: widget.min,
            max: widget.max,
            label: displayLabel,
            onChanged: (double v) {
              setState(() => _dragValue = v);
              _dispatchValue(v);
            },
            onChangeEnd: (double v) {
              _throttleTimer?.cancel();
              _pendingValue = null;
              _lastDispatchedInt = null;
              setState(() => _dragValue = null);
              widget.onChanged(widget.isInteger ? v.roundToDouble() : v);
            },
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
    required this.onGroundModeChanged,
    required this.onModeChanged,
    required this.onColorCountChanged,
    required this.onColorVibrancyChanged,
    required this.onRandomizeColorSeed,
    required this.onToggleCustomColor,
    required this.onUseChartColors,
    required this.onClearCustomColors,
  });

  final RandomPatternConfig config;
  final List<Color> chartColors;
  final Map<Color, int> colorCounts;
  final List<Color> controllerCustomColors;
  final List<Color> resolvedPalette;
  final ValueChanged<PatternGroundMode> onGroundModeChanged;
  final ValueChanged<RandomPatternPaletteMode> onModeChanged;
  final ValueChanged<int> onColorCountChanged;
  final ValueChanged<double> onColorVibrancyChanged;
  final VoidCallback onRandomizeColorSeed;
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
        CraftSegmentedSection<PatternGroundMode>(
          title: 'Background Cloth',
          segmentedKey: const Key('random_pattern_ground_selector'),
          value: config.groundMode,
          values: PatternGroundMode.values,
          labelOf: (PatternGroundMode item) => item.label,
          description: config.groundMode.description,
          onChanged: onGroundModeChanged,
        ),
        const SizedBox(height: 14),
        const PatternSectionTitle(label: 'Palette'),
        const SizedBox(height: 6),
        ResponsiveSegmentedControl<RandomPatternPaletteMode>(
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
            colorVibrancy: config.colorVibrancy,
            colorSeed: config.colorSeed,
            groundMode: config.groundMode,
            onChanged: onColorCountChanged,
            onVibrancyChanged: onColorVibrancyChanged,
            onRandomizeColorSeed: onRandomizeColorSeed,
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
        if (config.paletteMode == RandomPatternPaletteMode.auto) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            'Craft palette of ${config.colorCount} colors (color seed #${config.colorSeed}).',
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
    required this.colorVibrancy,
    required this.colorSeed,
    required this.groundMode,
    required this.onChanged,
    required this.onVibrancyChanged,
    required this.onRandomizeColorSeed,
  });

  final int colorCount;
  final double colorVibrancy;
  final int colorSeed;
  final PatternGroundMode groundMode;
  final ValueChanged<int> onChanged;
  final ValueChanged<double> onVibrancyChanged;
  final VoidCallback onRandomizeColorSeed;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final int vibrancyPct = (colorVibrancy * 100).round().clamp(0, 100);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Color Count',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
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
              return StyledChoiceChip(
                label: '$count',
                selected: colorCount == count,
                useTabular: true,
                onSelected: () => onChanged(count),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        PatternDesignSliderRow(
          sliderKey: const Key('random_pattern_vibrancy_slider'),
          label: 'Color Vibrancy',
          valueLabel: '$vibrancyPct%',
          valueLabelBuilder: (double v) => '${(v * 100).round()}%',
          value: colorVibrancy.clamp(
            RandomPatternConfig.minColorVibrancy,
            RandomPatternConfig.maxColorVibrancy,
          ),
          min: RandomPatternConfig.minColorVibrancy,
          max: RandomPatternConfig.maxColorVibrancy,
          onChanged: onVibrancyChanged,
        ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const Key('random_pattern_new_color_seed_button'),
            onPressed: onRandomizeColorSeed,
            icon: const Icon(Icons.shuffle_rounded, size: 15),
            label: Text(
              colorSeed == 0
                  ? 'New Color Palette'
                  : 'New Color Palette (#$colorSeed)',
            ),
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              textStyle: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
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
    for (final Color c in chartColors) {
      final Color opaque = ChartPalette.forceOpaque(c);
      if (seen.add(opaque.toARGB32())) {
        entries.add((
          color: opaque,
          label: ChartPalette.nameFor(opaque) ?? 'Chart Color',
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
