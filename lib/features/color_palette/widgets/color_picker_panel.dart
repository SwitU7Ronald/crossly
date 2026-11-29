import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/input_formatters.dart';
import '../../../core/utils/measurement_utils.dart';
import '../../../core/utils/responsive_layout.dart';
import '../models/craft_palette.dart';
import '../repositories/color_palette_repository.dart';
import 'color_swatch_button.dart';
import 'hsv_color_pickers.dart';

/// Solid color selection panel with editable 6-digit `#RRGGBB` hex input,
/// interactive 2D Saturation/Value picker, Hue slider, curated craft palette,
/// recent/custom swatches, and clickable per-color stitch breakdown.
class ColorPickerPanel extends StatefulWidget {
  const ColorPickerPanel({
    super.key,
    required this.paletteRepository,
    required this.usageProvider,
  });

  final ColorPaletteRepository paletteRepository;
  final ColorUsageProvider usageProvider;

  @override
  State<ColorPickerPanel> createState() => _ColorPickerPanelState();
}

class _ColorPickerPanelState extends State<ColorPickerPanel> {
  late final TextEditingController _hexController;
  late final FocusNode _hexFocusNode;

  late HSVColor _hsv;
  late Color _lastActiveColor;
  late List<Color> _lastCustomColors;
  late Map<Color, int> _lastColorCounts;

  String? _hexError;
  bool _isApplyingHex = false;

  @override
  void initState() {
    super.initState();
    _lastActiveColor = widget.paletteRepository.activeColor;
    _lastCustomColors = List<Color>.of(widget.paletteRepository.customColors);
    _lastColorCounts = Map<Color, int>.of(widget.usageProvider.colorCounts);
    _hsv = HSVColor.fromColor(_lastActiveColor).withAlpha(1.0);

    _hexController = TextEditingController(
      text: ChartPalette.toHex(_lastActiveColor),
    );
    _hexFocusNode = FocusNode()..addListener(_handleHexFocusChange);
    widget.paletteRepository.addListener(_handleSourcesChanged);
    widget.usageProvider.addListener(_handleSourcesChanged);
  }

  @override
  void didUpdateWidget(covariant ColorPickerPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.paletteRepository != oldWidget.paletteRepository) {
      oldWidget.paletteRepository.removeListener(_handleSourcesChanged);
      widget.paletteRepository.addListener(_handleSourcesChanged);
    }
    if (widget.usageProvider != oldWidget.usageProvider) {
      oldWidget.usageProvider.removeListener(_handleSourcesChanged);
      widget.usageProvider.addListener(_handleSourcesChanged);
    }
    if (widget.paletteRepository != oldWidget.paletteRepository ||
        widget.usageProvider != oldWidget.usageProvider) {
      _syncAllFromRepositories();
    }
  }

  @override
  void dispose() {
    widget.paletteRepository.removeListener(_handleSourcesChanged);
    widget.usageProvider.removeListener(_handleSourcesChanged);
    _hexFocusNode
      ..removeListener(_handleHexFocusChange)
      ..dispose();
    _hexController.dispose();
    super.dispose();
  }

  void _syncAllFromRepositories() {
    _lastActiveColor = widget.paletteRepository.activeColor;
    _lastCustomColors = List<Color>.of(widget.paletteRepository.customColors);
    _lastColorCounts = Map<Color, int>.of(widget.usageProvider.colorCounts);
    _hsv = HSVColor.fromColor(_lastActiveColor).withAlpha(1.0);
    _setHexText(ChartPalette.toHex(_lastActiveColor));
    _hexError = null;
  }

  void _handleSourcesChanged() {
    final Color nextColor = widget.paletteRepository.activeColor;
    final List<Color> nextCustom = widget.paletteRepository.customColors;
    final Map<Color, int> nextCounts = widget.usageProvider.colorCounts;

    final bool colorChanged = nextColor != _lastActiveColor;
    final bool customChanged = !_listsEqual(_lastCustomColors, nextCustom);
    final bool countsChanged = !_mapsEqual(_lastColorCounts, nextCounts);

    if (!colorChanged && !customChanged && !countsChanged) {
      return;
    }

    if (colorChanged) {
      _lastActiveColor = nextColor;
      final Color currentHsvOpaque = ChartPalette.forceOpaque(_hsv.toColor());
      if (currentHsvOpaque.toARGB32() != nextColor.toARGB32()) {
        _hsv = HSVColor.fromColor(nextColor).withAlpha(1.0);
      }
      if (!_isApplyingHex) {
        _setHexText(ChartPalette.toHex(nextColor));
        _hexError = null;
      }
    }

    if (customChanged) {
      _lastCustomColors = List<Color>.of(nextCustom);
    }
    if (countsChanged) {
      _lastColorCounts = Map<Color, int>.of(nextCounts);
    }

    if (mounted) {
      setState(() {});
    }
  }

  void _setHexText(String hex) {
    if (_hexController.text == hex) {
      return;
    }
    _hexController.value = TextEditingValue(
      text: hex,
      selection: TextSelection.collapsed(offset: hex.length),
    );
  }

  void _handleHexFocusChange() {
    if (!_hexFocusNode.hasFocus) {
      final Color? parsed = ChartPalette.tryParseHex(_hexController.text);
      if (parsed != null) {
        _setHexText(ChartPalette.toHex(parsed));
        if (_hexError != null) {
          setState(() => _hexError = null);
        }
      }
    }
  }

  void _onHexChanged(String raw) {
    final Color? parsed = ChartPalette.tryParseHex(raw);
    if (parsed == null) {
      setState(() {
        _hexError = 'Use 6-digit #RRGGBB (solid)';
      });
      return;
    }
    setState(() {
      _hexError = null;
      _hsv = HSVColor.fromColor(parsed).withAlpha(1.0);
    });
    _isApplyingHex = true;
    try {
      widget.paletteRepository.setActiveColor(parsed, saveToCustom: true);
    } finally {
      _isApplyingHex = false;
    }
  }

  void _onHexSubmitted(String raw) {
    final Color? parsed = ChartPalette.tryParseHex(raw);
    if (parsed == null) {
      setState(() {
        _hexError = 'Use 6-digit #RRGGBB (solid)';
      });
      return;
    }
    _setHexText(ChartPalette.toHex(parsed));
    setState(() => _hexError = null);
    widget.paletteRepository.setActiveColor(parsed, saveToCustom: true);
  }

  void _applyHsvPick(HSVColor nextHsv, {required bool commit}) {
    final Color solid = ChartPalette.forceOpaque(nextHsv.toColor());
    _hexFocusNode.unfocus();
    setState(() {
      _hsv = nextHsv.withAlpha(1.0);
      _hexError = null;
      _setHexText(ChartPalette.toHex(solid));
    });
    widget.paletteRepository.setActiveColor(solid, saveToCustom: commit);
  }

  void _selectColor(Color color) {
    _hexFocusNode.unfocus();
    final Color opaque = ChartPalette.forceOpaque(color);
    setState(() {
      _hexError = null;
      _hsv = HSVColor.fromColor(opaque).withAlpha(1.0);
      _setHexText(ChartPalette.toHex(opaque));
    });
    widget.paletteRepository.setActiveColor(opaque);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color activeColor = widget.paletteRepository.activeColor;
    final String activeHex = ChartPalette.toHex(activeColor);
    final String? paletteName = ChartPalette.nameFor(activeColor);
    final List<Color> customColors = widget.paletteRepository.customColors;
    final List<MapEntry<Color, int>> breakdownEntries =
        widget.usageProvider.colorCounts.entries.toList()..sort((a, b) {
          final int countCmp = b.value.compareTo(a.value);
          if (countCmp != 0) {
            return countCmp;
          }
          return a.key.toARGB32().compareTo(b.key.toARGB32());
        });

    final bool useCompactTouch = ResponsiveLayout.useCompactTouchTargets(
      context,
    );
    final double svHeight = useCompactTouch ? 132.0 : 148.0;
    final double swatchSize = useCompactTouch ? 32.0 : 26.0;
    final double customSwatchSize = useCompactTouch ? 30.0 : 24.0;
    final double swatchSpacing = useCompactTouch ? 8.0 : 6.0;

    return SingleChildScrollView(
      key: const PageStorageKey<String>('color_picker_panel_scroll'),
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.palette_outlined,
                size: 17,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Floss & Yarn Color',
                  style: theme.textTheme.titleSmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text('Solid RGB', style: theme.textTheme.labelSmall),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Tooltip(
                message: paletteName != null
                    ? '$paletteName ($activeHex)'
                    : 'Active solid color ($activeHex)',
                child: Container(
                  key: const Key('color_picker_active_swatch'),
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: activeColor,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: theme.colorScheme.outline,
                      width: 1.5,
                    ),
                    boxShadow: const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x14000000),
                        blurRadius: 3,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      paletteName ?? 'Custom Color',
                      style: theme.textTheme.labelLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    TextField(
                      key: const Key('color_picker_hex_input'),
                      controller: _hexController,
                      focusNode: _hexFocusNode,
                      autocorrect: false,
                      enableSuggestions: false,
                      textCapitalization: TextCapitalization.characters,
                      textInputAction: TextInputAction.done,
                      inputFormatters: <TextInputFormatter>[
                        AppInputFormatters.hexColor(),
                      ],
                      style: AppTheme.tabularStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Hex (#RRGGBB)',
                        errorText: _hexError,
                        errorMaxLines: 2,
                      ),
                      onChanged: _onHexChanged,
                      onSubmitted: _onHexSubmitted,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // 2D Saturation / Value Picker
          InteractiveColorSurface(
            surfaceKey: const Key('color_picker_sv_box'),
            height: svHeight,
            borderRadius: 8,
            cursor: SystemMouseCursors.precise,
            painter: SvBoxPainter(hsv: _hsv),
            onPosition: (Offset pos, Size size, bool commit) {
              final double s = (pos.dx / size.width).clamp(0.0, 1.0);
              final double v = 1.0 - (pos.dy / size.height).clamp(0.0, 1.0);
              _applyHsvPick(
                _hsv.withSaturation(s).withValue(v),
                commit: commit,
              );
            },
            onCommit: () => _applyHsvPick(_hsv, commit: true),
          ),
          const SizedBox(height: 6),
          // Hue Slider (expanded touch target around visual track)
          InteractiveColorSurface(
            surfaceKey: const Key('color_picker_hue_slider'),
            height: 20,
            hitHeight: useCompactTouch ? 38 : 28,
            horizontalOnly: true,
            borderRadius: 10,
            cursor: SystemMouseCursors.click,
            painter: HueSliderPainter(hue: _hsv.hue),
            onPosition: (Offset pos, Size size, bool commit) {
              final double hue =
                  ((pos.dx / size.width).clamp(0.0, 1.0)) * 360.0;
              _applyHsvPick(_hsv.withHue(hue), commit: commit);
            },
            onCommit: () => _applyHsvPick(_hsv, commit: true),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Craft Palette',
                  style: theme.textTheme.labelMedium,
                ),
              ),
              Text(
                '${ChartPalette.colors.length} shades',
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            key: const Key('color_picker_palette_grid'),
            spacing: swatchSpacing,
            runSpacing: swatchSpacing,
            children: ChartPalette.colors
                .map((NamedCraftColor item) {
                  final bool isSelected =
                      activeColor.toARGB32() == item.color.toARGB32();
                  return ColorSwatchButton(
                    swatchKey: ValueKey<String>(
                      'palette_swatch_${ChartPalette.toHex(item.color)}',
                    ),
                    color: item.color,
                    tooltip: '${item.name} (${ChartPalette.toHex(item.color)})',
                    semanticLabel: item.name,
                    selected: isSelected,
                    size: swatchSize,
                    onTap: () => _selectColor(item.color),
                  );
                })
                .toList(growable: false),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Custom Colors',
                  style: theme.textTheme.labelMedium,
                ),
              ),
              TextButton.icon(
                key: const Key('color_picker_save_custom_color'),
                onPressed: widget.paletteRepository.containsCustomColor(
                  activeColor,
                )
                    ? null
                    : () => widget.paletteRepository.addCustomColor(activeColor),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  minimumSize: const Size(0, 26),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: theme.textTheme.labelSmall,
                ),
                icon: Icon(
                  widget.paletteRepository.containsCustomColor(activeColor)
                      ? Icons.check_rounded
                      : Icons.add_rounded,
                  size: 14,
                ),
                label: Text(
                  widget.paletteRepository.containsCustomColor(activeColor)
                      ? 'Saved'
                      : 'Save',
                ),
              ),
              if (customColors.isNotEmpty) ...<Widget>[
                const SizedBox(width: 2),
                Tooltip(
                  message: 'Clear all custom colors',
                  child: TextButton(
                    key: const Key('color_picker_clear_custom_colors'),
                    onPressed: widget.paletteRepository.clearCustomColors,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      minimumSize: const Size(0, 26),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: theme.colorScheme.error,
                      textStyle: theme.textTheme.labelSmall,
                    ),
                    child: const Text('Clear'),
                  ),
                ),
              ],
              const SizedBox(width: 4),
              Text(
                '${customColors.length}/${ColorPaletteRepository.maxCustomColors}',
                style: AppTheme.tabularStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (customColors.isEmpty)
            Text(
              'Picked or saved custom colors appear here.',
              style: theme.textTheme.bodySmall,
            )
          else
            Wrap(
              key: const Key('color_picker_custom_colors'),
              spacing: swatchSpacing,
              runSpacing: swatchSpacing,
              children: customColors
                  .map((Color color) {
                    final String hex = ChartPalette.toHex(color);
                    final bool isSelected =
                        activeColor.toARGB32() == color.toARGB32();
                    return _CustomColorSwatch(
                      swatchKey: ValueKey<String>('custom_swatch_$hex'),
                      removeKey: ValueKey<String>('custom_swatch_remove_$hex'),
                      color: color,
                      hex: hex,
                      selected: isSelected,
                      size: customSwatchSize,
                      alwaysShowRemove: useCompactTouch,
                      onSelect: () => _selectColor(color),
                      onRemove: () =>
                          widget.paletteRepository.removeCustomColor(color),
                    );
                  })
                  .toList(growable: false),
            ),
          const SizedBox(height: 14),
          const Divider(),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: Text('Used Colors', style: theme.textTheme.labelMedium),
              ),
              Text(
                '${breakdownEntries.length} used',
                style: AppTheme.tabularStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (breakdownEntries.isEmpty)
            Container(
              key: const Key('color_picker_stitch_breakdown'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHigh.withValues(
                  alpha: 0.5,
                ),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
              child: Text(
                'No stitches painted yet. Select a color and paint on the grid.',
                style: theme.textTheme.bodySmall,
              ),
            )
          else
            Column(
              key: const Key('color_picker_stitch_breakdown'),
              mainAxisSize: MainAxisSize.min,
              children: breakdownEntries
                  .map((MapEntry<Color, int> entry) {
                    final Color color = entry.key;
                    final int count = entry.value;
                    final String hex = ChartPalette.toHex(color);
                    final String label = ChartPalette.nameFor(color) ?? hex;
                    final bool isSelected =
                        activeColor.toARGB32() == color.toARGB32();
                    final int paintedTotal = widget.usageProvider.paintedCount;
                    final double sharePct = paintedTotal > 0
                        ? (count / paintedTotal) * 100.0
                        : 0.0;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Material(
                        color: isSelected
                            ? theme.colorScheme.primaryContainer
                            : theme.colorScheme.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(7),
                        child: InkWell(
                          key: ValueKey<String>('breakdown_color_$hex'),
                          borderRadius: BorderRadius.circular(7),
                          onTap: () => _selectColor(color),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: isSelected
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.outline,
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                Container(
                                  width: 16,
                                  height: 16,
                                  decoration: BoxDecoration(
                                    color: color,
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                      color: theme.colorScheme.onSurface
                                          .withValues(alpha: 0.35),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        label,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: isSelected
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                          color: theme.colorScheme.onSurface,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      if (label != hex)
                                        Text(
                                          hex,
                                          style: AppTheme.tabularStyle(
                                            fontSize: 10.5,
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${MeasurementUtils.formatBoxCount(count)} (${sharePct.toStringAsFixed(0)}%)',
                                  style: AppTheme.tabularStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: isSelected
                                        ? theme.colorScheme.primary
                                        : theme.colorScheme.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  })
                  .toList(growable: false),
            ),
        ],
      ),
    );
  }
}

bool _listsEqual(List<Color> a, List<Color> b) {
  if (a.length != b.length) {
    return false;
  }
  for (int i = 0; i < a.length; i++) {
    if (a[i].toARGB32() != b[i].toARGB32()) {
      return false;
    }
  }
  return true;
}

bool _mapsEqual(Map<Color, int> a, Map<Color, int> b) {
  if (a.length != b.length) {
    return false;
  }
  for (final MapEntry<Color, int> entry in a.entries) {
    if (b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}

/// Custom color swatch with hover/touch remove button and secondary-click removal.
class _CustomColorSwatch extends StatefulWidget {
  const _CustomColorSwatch({
    required this.swatchKey,
    required this.removeKey,
    required this.color,
    required this.hex,
    required this.selected,
    required this.size,
    required this.alwaysShowRemove,
    required this.onSelect,
    required this.onRemove,
  });

  final Key swatchKey;
  final Key removeKey;
  final Color color;
  final String hex;
  final bool selected;
  final double size;
  final bool alwaysShowRemove;
  final VoidCallback onSelect;
  final VoidCallback onRemove;

  @override
  State<_CustomColorSwatch> createState() => _CustomColorSwatchState();
}

class _CustomColorSwatchState extends State<_CustomColorSwatch> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool showRemove = widget.alwaysShowRemove || _hovered;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onSecondaryTap: widget.onRemove,
        onLongPress: widget.onRemove,
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            ColorSwatchButton(
              swatchKey: widget.swatchKey,
              color: widget.color,
              tooltip: 'Custom ${widget.hex} (right-click or × to remove)',
              semanticLabel: 'Custom ${widget.hex}',
              selected: widget.selected,
              size: widget.size,
              onTap: widget.onSelect,
            ),
            if (showRemove)
              Positioned(
                top: -5,
                right: -5,
                child: Tooltip(
                  message: 'Remove ${widget.hex}',
                  child: Material(
                    color: theme.colorScheme.surface,
                    shape: CircleBorder(
                      side: BorderSide(
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                    elevation: 1,
                    child: InkWell(
                      key: widget.removeKey,
                      onTap: widget.onRemove,
                      customBorder: const CircleBorder(),
                      child: SizedBox(
                        width: 15,
                        height: 15,
                        child: Icon(
                          Icons.close_rounded,
                          size: 10,
                          color: theme.colorScheme.onSurface,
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
  }
}
