import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/input_formatters.dart';
import '../../../core/utils/measurement_utils.dart';
import '../../../core/utils/responsive_layout.dart';
import '../../../core/widgets/adaptive_scrollbar.dart';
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

  String? _hexError;
  bool _isApplyingHex = false;
  bool _managingCustomColors = false;

  @override
  void initState() {
    super.initState();
    _lastActiveColor = widget.paletteRepository.activeColor;
    _lastCustomColors = List<Color>.of(widget.paletteRepository.customColors);
    _hsv = HSVColor.fromColor(_lastActiveColor).withAlpha(1.0);

    _hexController = TextEditingController(
      text: ChartPalette.toHex(_lastActiveColor),
    );
    _hexFocusNode = FocusNode()..addListener(_handleHexFocusChange);
    widget.paletteRepository.addListener(_handlePaletteChanged);
  }

  @override
  void didUpdateWidget(covariant ColorPickerPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.paletteRepository != oldWidget.paletteRepository) {
      oldWidget.paletteRepository.removeListener(_handlePaletteChanged);
      widget.paletteRepository.addListener(_handlePaletteChanged);
      _syncAllFromPalette();
    }
  }

  @override
  void dispose() {
    widget.paletteRepository.removeListener(_handlePaletteChanged);
    _hexFocusNode
      ..removeListener(_handleHexFocusChange)
      ..dispose();
    _hexController.dispose();
    super.dispose();
  }

  void _syncAllFromPalette() {
    _lastActiveColor = widget.paletteRepository.activeColor;
    _lastCustomColors = List<Color>.of(widget.paletteRepository.customColors);
    if (_lastCustomColors.isEmpty) {
      _managingCustomColors = false;
    }
    _hsv = HSVColor.fromColor(_lastActiveColor).withAlpha(1.0);
    _setHexText(ChartPalette.toHex(_lastActiveColor));
    _hexError = null;
  }

  void _handlePaletteChanged() {
    final Color nextColor = widget.paletteRepository.activeColor;
    final List<Color> nextCustom = widget.paletteRepository.customColors;

    final bool colorChanged = nextColor != _lastActiveColor;
    final bool customChanged = !_listsEqual(_lastCustomColors, nextCustom);

    if (!colorChanged && !customChanged) {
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
      if (_lastCustomColors.isEmpty) {
        _managingCustomColors = false;
      }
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
    _hexFocusNode.unfocus();
    FocusScope.of(context).unfocus();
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

  double _computeSvHeight({
    required double columnWidth,
    required double? availableHeight,
  }) {
    final double targetFromWidth = (columnWidth * 0.52).clamp(96.0, 152.0);
    if (availableHeight == null) {
      return targetFromWidth;
    }
    if (availableHeight < 220.0) {
      return math.min(
        targetFromWidth,
        (availableHeight * 0.44).clamp(76.0, 100.0),
      );
    }
    if (availableHeight < 340.0) {
      return math.min(
        targetFromWidth,
        (availableHeight * 0.42).clamp(84.0, 128.0),
      );
    }
    return targetFromWidth;
  }

  ButtonStyle _compactHeaderActionStyle(
    ThemeData theme, {
    required bool useCompactTouch,
    Color? foregroundColor,
    Color? backgroundColor,
  }) {
    return TextButton.styleFrom(
      foregroundColor: foregroundColor,
      backgroundColor: backgroundColor,
      padding: EdgeInsets.symmetric(
        horizontal: useCompactTouch ? 10 : 8,
        vertical: useCompactTouch ? 8 : 4,
      ),
      minimumSize: Size(0, useCompactTouch ? 44 : 32),
      tapTargetSize: useCompactTouch
          ? MaterialTapTargetSize.padded
          : MaterialTapTargetSize.shrinkWrap,
      textStyle: theme.textTheme.labelSmall?.copyWith(
        fontSize: useCompactTouch ? 12 : 11,
      ),
    );
  }

  Widget _buildHeader(ThemeData theme) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 4,
      children: <Widget>[
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.palette_outlined,
              size: 17,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                'Floss & Yarn Color',
                style: theme.textTheme.titleSmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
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
    );
  }

  Widget _buildActiveHexRow({
    required ThemeData theme,
    required Color activeColor,
    required String activeHex,
    required String? paletteName,
  }) {
    return Row(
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
              border: Border.all(color: theme.colorScheme.outline, width: 1.5),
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
    );
  }

  Widget _buildHsvPickers({
    required double svHeight,
    required bool useCompactTouch,
  }) {
    final int satPct = (_hsv.saturation * 100).round();
    final int valPct = (_hsv.value * 100).round();
    final int hueDeg = _hsv.hue.round();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        InteractiveColorSurface(
          surfaceKey: const Key('color_picker_sv_box'),
          height: svHeight,
          borderRadius: 8,
          cursor: SystemMouseCursors.precise,
          painter: SvBoxPainter(hsv: _hsv),
          semanticLabel: 'Color saturation and brightness',
          semanticValue: 'Saturation $satPct%, Brightness $valPct%',
          semanticHint:
              'Drag or use arrow keys to adjust saturation and brightness',
          semanticIncreasedValue:
              'Saturation $satPct%, Brightness ${math.min(100, valPct + 5)}%',
          semanticDecreasedValue:
              'Saturation $satPct%, Brightness ${math.max(0, valPct - 5)}%',
          onIncrease: () => _applyHsvPick(
            _hsv.withValue((_hsv.value + 0.05).clamp(0.0, 1.0)),
            commit: true,
          ),
          onDecrease: () => _applyHsvPick(
            _hsv.withValue((_hsv.value - 0.05).clamp(0.0, 1.0)),
            commit: true,
          ),
          onKeyStep: (double dx, double dy) {
            final double nextS = (_hsv.saturation + dx * 0.02).clamp(0.0, 1.0);
            final double nextV = (_hsv.value + dy * 0.02).clamp(0.0, 1.0);
            _applyHsvPick(
              _hsv.withSaturation(nextS).withValue(nextV),
              commit: false,
            );
          },
          onPosition: (Offset pos, Size size, bool commit) {
            final double s = (pos.dx / size.width).clamp(0.0, 1.0);
            final double v = 1.0 - (pos.dy / size.height).clamp(0.0, 1.0);
            _applyHsvPick(_hsv.withSaturation(s).withValue(v), commit: commit);
          },
          onCommit: () => _applyHsvPick(_hsv, commit: true),
        ),
        const SizedBox(height: 6),
        InteractiveColorSurface(
          surfaceKey: const Key('color_picker_hue_slider'),
          height: 20,
          hitHeight: useCompactTouch ? 44 : 28,
          horizontalOnly: true,
          borderRadius: 10,
          cursor: SystemMouseCursors.click,
          painter: HueSliderPainter(hue: _hsv.hue),
          semanticLabel: 'Hue',
          semanticValue: '$hueDeg°',
          semanticHint: 'Drag or use left and right arrow keys to change hue',
          semanticIncreasedValue: '${math.min(360, hueDeg + 10)}°',
          semanticDecreasedValue: '${math.max(0, hueDeg - 10)}°',
          onIncrease: () => _applyHsvPick(
            _hsv.withHue((_hsv.hue + 10.0).clamp(0.0, 360.0)),
            commit: true,
          ),
          onDecrease: () => _applyHsvPick(
            _hsv.withHue((_hsv.hue - 10.0).clamp(0.0, 360.0)),
            commit: true,
          ),
          onKeyStep: (double dx, double _) {
            final double nextHue = dx.abs() >= 1000.0
                ? (dx > 0 ? 360.0 : 0.0)
                : (_hsv.hue + dx * 2.0).clamp(0.0, 360.0);
            _applyHsvPick(_hsv.withHue(nextHue), commit: false);
          },
          onPosition: (Offset pos, Size size, bool commit) {
            final double hue = ((pos.dx / size.width).clamp(0.0, 1.0)) * 360.0;
            _applyHsvPick(_hsv.withHue(hue), commit: commit);
          },
          onCommit: () => _applyHsvPick(_hsv, commit: true),
        ),
      ],
    );
  }

  Widget _buildCraftPaletteSection({
    required ThemeData theme,
    required Color activeColor,
    required double swatchSize,
    required double? swatchHitSize,
    required double swatchSpacing,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Craft Palette',
                style: theme.textTheme.labelMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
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
                  hitSize: swatchHitSize,
                  onTap: () => _selectColor(item.color),
                );
              })
              .toList(growable: false),
        ),
      ],
    );
  }

  Widget _buildCustomColorsSection({
    required ThemeData theme,
    required Color activeColor,
    required List<Color> customColors,
    required bool useCompactTouch,
    required double swatchSize,
    required double? swatchHitSize,
    required double swatchSpacing,
  }) {
    final bool isSaved = widget.paletteRepository.containsCustomColor(
      activeColor,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: <Widget>[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text('Custom Colors', style: theme.textTheme.labelMedium),
                const SizedBox(width: 6),
                Text(
                  '${customColors.length}/${ColorPaletteRepository.maxCustomColors}',
                  style: AppTheme.tabularStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                TextButton.icon(
                  key: const Key('color_picker_save_custom_color'),
                  onPressed: isSaved
                      ? null
                      : () => widget.paletteRepository.addCustomColor(
                          activeColor,
                        ),
                  style: _compactHeaderActionStyle(
                    theme,
                    useCompactTouch: useCompactTouch,
                  ),
                  icon: Icon(
                    isSaved ? Icons.check_rounded : Icons.add_rounded,
                    size: 14,
                  ),
                  label: Text(isSaved ? 'Saved' : 'Save'),
                ),
                if (customColors.isNotEmpty) ...<Widget>[
                  TextButton.icon(
                    key: const Key('color_picker_manage_custom_colors'),
                    onPressed: () => setState(() {
                      _managingCustomColors = !_managingCustomColors;
                    }),
                    style: _compactHeaderActionStyle(
                      theme,
                      useCompactTouch: useCompactTouch,
                      foregroundColor: _managingCustomColors
                          ? theme.colorScheme.onPrimaryContainer
                          : null,
                      backgroundColor: _managingCustomColors
                          ? theme.colorScheme.primaryContainer
                          : null,
                    ),
                    icon: Icon(
                      _managingCustomColors
                          ? Icons.check_rounded
                          : Icons.tune_rounded,
                      size: 14,
                    ),
                    label: Text(_managingCustomColors ? 'Done' : 'Manage'),
                  ),
                  Tooltip(
                    message: 'Clear all custom colors',
                    child: TextButton(
                      key: const Key('color_picker_clear_custom_colors'),
                      onPressed: widget.paletteRepository.clearCustomColors,
                      style: _compactHeaderActionStyle(
                        theme,
                        useCompactTouch: useCompactTouch,
                        foregroundColor: theme.colorScheme.error,
                      ),
                      child: const Text('Clear'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (customColors.isEmpty)
          Text(
            'Picked or saved custom colors appear here.',
            style: theme.textTheme.bodySmall,
          )
        else if (_managingCustomColors)
          Wrap(
            key: const Key('color_picker_custom_colors'),
            spacing: 6,
            runSpacing: 6,
            children: customColors
                .map((Color color) {
                  final String hex = ChartPalette.toHex(color);
                  final bool isSelected =
                      activeColor.toARGB32() == color.toARGB32();
                  return _ManagedCustomColorPill(
                    swatchKey: ValueKey<String>('custom_swatch_$hex'),
                    removeKey: ValueKey<String>('custom_swatch_remove_$hex'),
                    color: color,
                    hex: hex,
                    selected: isSelected,
                    useCompactTouch: useCompactTouch,
                    onSelect: () => _selectColor(color),
                    onRemove: () =>
                        widget.paletteRepository.removeCustomColor(color),
                  );
                })
                .toList(growable: false),
          )
        else
          Wrap(
            key: const Key('color_picker_custom_colors'),
            spacing: useCompactTouch ? swatchSpacing : 2.0,
            runSpacing: useCompactTouch ? swatchSpacing : 2.0,
            children: customColors
                .map((Color color) {
                  final String hex = ChartPalette.toHex(color);
                  final bool isSelected =
                      activeColor.toARGB32() == color.toARGB32();
                  if (useCompactTouch) {
                    return ColorSwatchButton(
                      swatchKey: ValueKey<String>('custom_swatch_$hex'),
                      color: color,
                      tooltip: 'Custom $hex (use Manage to remove)',
                      semanticLabel: 'Custom $hex',
                      selected: isSelected,
                      size: swatchSize,
                      hitSize: swatchHitSize,
                      onTap: () => _selectColor(color),
                    );
                  }
                  return _DesktopCustomColorSwatch(
                    swatchKey: ValueKey<String>('custom_swatch_$hex'),
                    removeKey: ValueKey<String>('custom_swatch_remove_$hex'),
                    color: color,
                    hex: hex,
                    selected: isSelected,
                    size: swatchSize,
                    onSelect: () => _selectColor(color),
                    onRemove: () =>
                        widget.paletteRepository.removeCustomColor(color),
                  );
                })
                .toList(growable: false),
          ),
      ],
    );
  }

  Widget _buildUsedColorsSection({
    required bool useCompactTouch,
  }) {
    return _UsedColorsSection(
      paletteRepository: widget.paletteRepository,
      usageProvider: widget.usageProvider,
      useCompactTouch: useCompactTouch,
      onSelectColor: _selectColor,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color activeColor = widget.paletteRepository.activeColor;
    final String activeHex = ChartPalette.toHex(activeColor);
    final String? paletteName = ChartPalette.nameFor(activeColor);
    final List<Color> customColors = widget.paletteRepository.customColors;

    final bool useCompactTouch = ResponsiveLayout.useCompactTouchTargets(
      context,
    );
    final double swatchSize = useCompactTouch ? 34.0 : 26.0;
    final double? swatchHitSize = useCompactTouch ? 44.0 : null;
    final double swatchSpacing = useCompactTouch ? 4.0 : 6.0;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final EdgeInsets panelPadding = ResponsiveLayout.panelPadding(
          context,
          containerWidth: constraints.maxWidth,
        );
        final double sectionSpacing = ResponsiveLayout.sectionSpacing(
          context,
          containerWidth: constraints.maxWidth,
        );
        final double innerWidth = math.max(
          0.0,
          constraints.maxWidth - panelPadding.horizontal,
        );
        final double textScale = math.max(
          1.0,
          MediaQuery.textScalerOf(context).scale(12.0) / 12.0,
        );
        final double? availHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : null;
        final bool isTwoColumn =
            constraints.maxWidth >= 440.0 && (innerWidth / textScale) >= 380.0;
        const double colGap = 14.0;
        final double svColumnWidth = isTwoColumn
            ? (innerWidth - colGap) * 0.46
            : innerWidth;
        final double svHeight = _computeSvHeight(
          columnWidth: svColumnWidth,
          availableHeight: availHeight,
        );

        final Widget activeHexRow = _buildActiveHexRow(
          theme: theme,
          activeColor: activeColor,
          activeHex: activeHex,
          paletteName: paletteName,
        );
        final Widget hsvPickers = _buildHsvPickers(
          svHeight: svHeight,
          useCompactTouch: useCompactTouch,
        );
        final Widget craftPaletteSection = _buildCraftPaletteSection(
          theme: theme,
          activeColor: activeColor,
          swatchSize: swatchSize,
          swatchHitSize: swatchHitSize,
          swatchSpacing: swatchSpacing,
        );
        final Widget customColorsSection = _buildCustomColorsSection(
          theme: theme,
          activeColor: activeColor,
          customColors: customColors,
          useCompactTouch: useCompactTouch,
          swatchSize: swatchSize,
          swatchHitSize: swatchHitSize,
          swatchSpacing: swatchSpacing,
        );
        final Widget usedColorsSection = _buildUsedColorsSection(
          useCompactTouch: useCompactTouch,
        );

        return AdaptiveScrollView(
          key: const PageStorageKey<String>('color_picker_panel_scroll'),
          padding: panelPadding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _buildHeader(theme),
              SizedBox(height: isTwoColumn ? 10 : sectionSpacing),
              if (isTwoColumn) ...<Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      flex: 10,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          activeHexRow,
                          const SizedBox(height: 10),
                          hsvPickers,
                        ],
                      ),
                    ),
                    const SizedBox(width: colGap),
                    Expanded(
                      flex: 11,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          craftPaletteSection,
                          SizedBox(height: sectionSpacing),
                          customColorsSection,
                        ],
                      ),
                    ),
                  ],
                ),
                SizedBox(height: sectionSpacing),
                const Divider(),
                SizedBox(height: sectionSpacing),
                usedColorsSection,
              ] else ...<Widget>[
                activeHexRow,
                SizedBox(height: sectionSpacing),
                hsvPickers,
                SizedBox(height: sectionSpacing),
                craftPaletteSection,
                SizedBox(height: sectionSpacing),
                customColorsSection,
                SizedBox(height: sectionSpacing),
                const Divider(),
                SizedBox(height: sectionSpacing),
                usedColorsSection,
              ],
            ],
          ),
        );
      },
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

/// Isolated listener widget for the Used Colors stitch breakdown so canvas
/// painting updates only this list instead of rebuilding the entire picker panel.
class _UsedColorsSection extends StatefulWidget {
  const _UsedColorsSection({
    required this.paletteRepository,
    required this.usageProvider,
    required this.useCompactTouch,
    required this.onSelectColor,
  });

  final ColorPaletteRepository paletteRepository;
  final ColorUsageProvider usageProvider;
  final bool useCompactTouch;
  final ValueChanged<Color> onSelectColor;

  @override
  State<_UsedColorsSection> createState() => _UsedColorsSectionState();
}

class _UsedColorsSectionState extends State<_UsedColorsSection> {
  late Color _lastActiveColor;
  late Map<Color, int> _lastColorCounts;
  late List<MapEntry<Color, int>> _sortedEntries;

  @override
  void initState() {
    super.initState();
    _syncSnapshot();
    widget.paletteRepository.addListener(_handleSourcesChanged);
    widget.usageProvider.addListener(_handleSourcesChanged);
  }

  @override
  void didUpdateWidget(covariant _UsedColorsSection oldWidget) {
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
      _syncSnapshot();
    }
  }

  @override
  void dispose() {
    widget.paletteRepository.removeListener(_handleSourcesChanged);
    widget.usageProvider.removeListener(_handleSourcesChanged);
    super.dispose();
  }

  void _syncSnapshot() {
    _lastActiveColor = widget.paletteRepository.activeColor;
    _lastColorCounts = Map<Color, int>.of(widget.usageProvider.colorCounts);
    _sortedEntries = _computeSortedBreakdown(_lastColorCounts);
  }

  static List<MapEntry<Color, int>> _computeSortedBreakdown(
    Map<Color, int> counts,
  ) {
    if (counts.isEmpty) {
      return const <MapEntry<Color, int>>[];
    }
    return counts.entries.toList()..sort((a, b) {
      final int countCmp = b.value.compareTo(a.value);
      if (countCmp != 0) {
        return countCmp;
      }
      return a.key.toARGB32().compareTo(b.key.toARGB32());
    });
  }

  void _handleSourcesChanged() {
    final Color nextActive = widget.paletteRepository.activeColor;
    final Map<Color, int> nextCounts = widget.usageProvider.colorCounts;
    final bool activeChanged = nextActive != _lastActiveColor;
    final bool countsChanged = !_mapsEqual(_lastColorCounts, nextCounts);
    if (!activeChanged && !countsChanged) {
      return;
    }
    if (activeChanged) {
      _lastActiveColor = nextActive;
    }
    if (countsChanged) {
      _lastColorCounts = Map<Color, int>.of(nextCounts);
      _sortedEntries = _computeSortedBreakdown(_lastColorCounts);
    }
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final CrosslyThemeExtension tokens = AppTheme.tokensOf(context);
    final int paintedTotal = widget.usageProvider.paintedCount;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text('Used Colors', style: theme.textTheme.labelMedium),
            ),
            Text(
              '${_sortedEntries.length} used',
              style: AppTheme.tabularStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (_sortedEntries.isEmpty)
          Container(
            key: const Key('color_picker_stitch_breakdown'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              color: tokens.panelCardFill,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: tokens.panelCardBorder),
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
            children: _sortedEntries
                .map((MapEntry<Color, int> entry) {
                  final Color color = entry.key;
                  final int count = entry.value;
                  final String hex = ChartPalette.toHex(color);
                  final String label = ChartPalette.nameFor(color) ?? hex;
                  final bool isSelected =
                      _lastActiveColor.toARGB32() == color.toARGB32();
                  final double sharePct = paintedTotal > 0
                      ? (count / paintedTotal) * 100.0
                      : 0.0;
                  return _BreakdownColorRow(
                    rowKey: ValueKey<String>('breakdown_color_$hex'),
                    color: color,
                    label: label,
                    hex: hex,
                    count: count,
                    sharePct: sharePct,
                    selected: isSelected,
                    useCompactTouch: widget.useCompactTouch,
                    onTap: () => widget.onSelectColor(color),
                  );
                })
                .toList(growable: false),
          ),
      ],
    );
  }
}

class _BreakdownColorRow extends StatefulWidget {
  const _BreakdownColorRow({
    required this.rowKey,
    required this.color,
    required this.label,
    required this.hex,
    required this.count,
    required this.sharePct,
    required this.selected,
    required this.useCompactTouch,
    required this.onTap,
  });

  final Key rowKey;
  final Color color;
  final String label;
  final String hex;
  final int count;
  final double sharePct;
  final bool selected;
  final bool useCompactTouch;
  final VoidCallback onTap;

  @override
  State<_BreakdownColorRow> createState() => _BreakdownColorRowState();
}

class _BreakdownColorRowState extends State<_BreakdownColorRow> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color primaryTextColor = widget.selected
        ? theme.colorScheme.onPrimaryContainer
        : theme.colorScheme.onSurface;
    final Color secondaryTextColor = widget.selected
        ? theme.colorScheme.onPrimaryContainer.withValues(alpha: 0.85)
        : theme.colorScheme.onSurfaceVariant;
    final String boxWord = widget.count == 1 ? 'box' : 'boxes';

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Semantics(
        container: true,
        button: true,
        selected: widget.selected,
        label:
            'Select ${widget.label}, ${widget.count} $boxWord, ${widget.sharePct.toStringAsFixed(0)} percent',
        onTap: widget.onTap,
        child: Material(
          color: widget.selected
              ? theme.colorScheme.primaryContainer
              : theme.colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(7),
          child: InkWell(
            key: widget.rowKey,
            borderRadius: BorderRadius.circular(7),
            excludeFromSemantics: true,
            onFocusChange: (bool focused) {
              if (_focused != focused) {
                setState(() => _focused = focused);
              }
            },
            onTap: widget.onTap,
            child: Container(
              constraints: BoxConstraints(
                minHeight: widget.useCompactTouch ? 44.0 : 36.0,
              ),
              padding: EdgeInsets.symmetric(
                horizontal: 8,
                vertical: widget.useCompactTouch ? 8 : 6,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                  color: _focused || widget.selected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outline,
                  width: _focused ? 1.8 : 1.0,
                ),
              ),
              child: ExcludeSemantics(
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: widget.color,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.35,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            widget.label,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: widget.selected
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: primaryTextColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (widget.label != widget.hex)
                            Text(
                              widget.hex,
                              style: AppTheme.tabularStyle(
                                fontSize: 10.5,
                                color: secondaryTextColor,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${MeasurementUtils.formatBoxCount(widget.count)} (${widget.sharePct.toStringAsFixed(0)}%)',
                      style: AppTheme.tabularStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: primaryTextColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Non-overlapping custom color tile paired with an explicit accessible delete
/// button for touch-friendly and keyboard-friendly Manage mode.
class _ManagedCustomColorPill extends StatelessWidget {
  const _ManagedCustomColorPill({
    required this.swatchKey,
    required this.removeKey,
    required this.color,
    required this.hex,
    required this.selected,
    required this.useCompactTouch,
    required this.onSelect,
    required this.onRemove,
  });

  final Key swatchKey;
  final Key removeKey;
  final Color color;
  final String hex;
  final bool selected;
  final bool useCompactTouch;
  final VoidCallback onSelect;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final double actionExtent = useCompactTouch ? 44.0 : 32.0;

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: selected
              ? theme.colorScheme.primary
              : theme.colorScheme.outline,
          width: selected ? 1.5 : 1.0,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ColorSwatchButton(
            swatchKey: swatchKey,
            color: color,
            tooltip: 'Select custom $hex',
            semanticLabel: 'Select custom $hex',
            selected: selected,
            size: useCompactTouch ? 30.0 : 22.0,
            hitSize: actionExtent,
            onTap: onSelect,
          ),
          Container(
            width: 1,
            height: actionExtent - 12,
            color: theme.colorScheme.outlineVariant,
          ),
          Semantics(
            button: true,
            label: 'Remove custom color $hex',
            child: IconButton(
              key: removeKey,
              tooltip: 'Remove $hex',
              onPressed: onRemove,
              icon: Icon(Icons.close_rounded, size: useCompactTouch ? 18 : 15),
              constraints: BoxConstraints.tightFor(
                width: actionExtent,
                height: actionExtent,
              ),
              padding: EdgeInsets.zero,
              style: IconButton.styleFrom(
                foregroundColor: theme.colorScheme.error,
                tapTargetSize: useCompactTouch
                    ? MaterialTapTargetSize.padded
                    : MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Desktop-only custom color swatch with hover/focus corner remove button,
/// keyboard Delete/Backspace removal, and secondary-click removal.
class _DesktopCustomColorSwatch extends StatefulWidget {
  const _DesktopCustomColorSwatch({
    required this.swatchKey,
    required this.removeKey,
    required this.color,
    required this.hex,
    required this.selected,
    required this.size,
    required this.onSelect,
    required this.onRemove,
  });

  final Key swatchKey;
  final Key removeKey;
  final Color color;
  final String hex;
  final bool selected;
  final double size;
  final VoidCallback onSelect;
  final VoidCallback onRemove;

  @override
  State<_DesktopCustomColorSwatch> createState() =>
      _DesktopCustomColorSwatchState();
}

class _DesktopCustomColorSwatchState extends State<_DesktopCustomColorSwatch> {
  late final FocusNode _listenerFocusNode;
  bool _hovered = false;
  bool _swatchFocused = false;
  bool _removeFocused = false;

  @override
  void initState() {
    super.initState();
    _listenerFocusNode = FocusNode(skipTraversal: true);
  }

  @override
  void dispose() {
    _listenerFocusNode.dispose();
    super.dispose();
  }

  void _handleKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.delete ||
            event.logicalKey == LogicalKeyboardKey.backspace)) {
      widget.onRemove();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool showRemove = _hovered || _swatchFocused || _removeFocused;
    final double outerExtent = widget.size + 8.0;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: KeyboardListener(
        focusNode: _listenerFocusNode,
        onKeyEvent: _handleKeyEvent,
        child: GestureDetector(
          onSecondaryTap: widget.onRemove,
          child: SizedBox(
            width: outerExtent,
            height: outerExtent,
            child: Stack(
              children: <Widget>[
                Positioned(
                  left: 2,
                  bottom: 2,
                  child: ColorSwatchButton(
                    swatchKey: widget.swatchKey,
                    color: widget.color,
                    tooltip:
                        'Custom ${widget.hex} (right-click, Delete, or × to remove)',
                    semanticLabel: 'Custom ${widget.hex}',
                    selected: widget.selected,
                    size: widget.size,
                    onFocusChange: (bool focused) {
                      if (_swatchFocused != focused) {
                        setState(() => _swatchFocused = focused);
                      }
                    },
                    onTap: widget.onSelect,
                  ),
                ),
                if (showRemove)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Semantics(
                      button: true,
                      label: 'Remove custom color ${widget.hex}',
                      child: Tooltip(
                        message: 'Remove ${widget.hex}',
                        child: Material(
                          color: theme.colorScheme.surface,
                          shape: CircleBorder(
                            side: BorderSide(
                              color: _removeFocused
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.outline,
                            ),
                          ),
                          elevation: 1,
                          child: InkWell(
                            key: widget.removeKey,
                            onTap: widget.onRemove,
                            onFocusChange: (bool focused) {
                              if (_removeFocused != focused) {
                                setState(() => _removeFocused = focused);
                              }
                            },
                            customBorder: const CircleBorder(),
                            child: SizedBox(
                              width: 17,
                              height: 17,
                              child: Icon(
                                Icons.close_rounded,
                                size: 11,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
