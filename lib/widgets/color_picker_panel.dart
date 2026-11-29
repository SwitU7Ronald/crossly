import 'package:material_ui/material_ui.dart';

import '../controllers/chart_controller.dart';
import '../models/chart_models.dart';
import '../theme/app_theme.dart';

/// Solid color selection panel with editable 6-digit `#RRGGBB` hex input,
/// interactive 2D Saturation/Value picker, Hue slider, curated craft palette,
/// recent/custom swatches, and clickable per-color stitch breakdown.
class ColorPickerPanel extends StatefulWidget {
  const ColorPickerPanel({super.key, required this.controller});

  final ChartController controller;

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
    _lastActiveColor = widget.controller.activeColor;
    _lastCustomColors = List<Color>.of(widget.controller.customColors);
    _lastColorCounts = Map<Color, int>.of(widget.controller.colorCounts);
    _hsv = HSVColor.fromColor(_lastActiveColor).withAlpha(1.0);

    _hexController = TextEditingController(
      text: ChartPalette.toHex(_lastActiveColor),
    );
    _hexFocusNode = FocusNode()..addListener(_handleHexFocusChange);
    widget.controller.addListener(_handleControllerChanged);
  }

  @override
  void didUpdateWidget(covariant ColorPickerPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller.removeListener(_handleControllerChanged);
      widget.controller.addListener(_handleControllerChanged);
      _syncAllFromController();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    _hexFocusNode
      ..removeListener(_handleHexFocusChange)
      ..dispose();
    _hexController.dispose();
    super.dispose();
  }

  void _syncAllFromController() {
    _lastActiveColor = widget.controller.activeColor;
    _lastCustomColors = List<Color>.of(widget.controller.customColors);
    _lastColorCounts = Map<Color, int>.of(widget.controller.colorCounts);
    _hsv = HSVColor.fromColor(_lastActiveColor).withAlpha(1.0);
    _setHexText(ChartPalette.toHex(_lastActiveColor));
    _hexError = null;
  }

  void _handleControllerChanged() {
    final Color nextColor = widget.controller.activeColor;
    final List<Color> nextCustom = widget.controller.customColors;
    final Map<Color, int> nextCounts = widget.controller.colorCounts;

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
      widget.controller.setActiveColor(parsed, saveToCustom: true);
    } finally {
      _isApplyingHex = false;
    }
  }

  void _onHexSubmitted(String raw) {
    final Color? parsed = ChartPalette.tryParseHex(raw);
    if (parsed != null) {
      _setHexText(ChartPalette.toHex(parsed));
      setState(() => _hexError = null);
      widget.controller.setActiveColor(parsed, saveToCustom: true);
    }
  }

  void _applyHsvPick(HSVColor nextHsv, {required bool commit}) {
    final Color solid = ChartPalette.forceOpaque(nextHsv.toColor());
    _hexFocusNode.unfocus();
    setState(() {
      _hsv = nextHsv.withAlpha(1.0);
      _hexError = null;
      _setHexText(ChartPalette.toHex(solid));
    });
    widget.controller.setActiveColor(solid, saveToCustom: commit);
  }

  void _selectColor(Color color) {
    _hexFocusNode.unfocus();
    final Color opaque = ChartPalette.forceOpaque(color);
    setState(() {
      _hexError = null;
      _hsv = HSVColor.fromColor(opaque).withAlpha(1.0);
      _setHexText(ChartPalette.toHex(opaque));
    });
    widget.controller.setActiveColor(opaque);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color activeColor = widget.controller.activeColor;
    final String activeHex = ChartPalette.toHex(activeColor);
    final String? paletteName = ChartPalette.nameFor(activeColor);
    final List<Color> customColors = widget.controller.customColors;
    final List<MapEntry<Color, int>> breakdownEntries =
        widget.controller.colorCounts.entries.toList()..sort((a, b) {
          final int countCmp = b.value.compareTo(a.value);
          if (countCmp != 0) {
            return countCmp;
          }
          return a.key.toARGB32().compareTo(b.key.toARGB32());
        });

    return SingleChildScrollView(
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
                child: Text(
                  'Solid RGB',
                  style: theme.textTheme.labelSmall,
                ),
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
          _InteractiveColorSurface(
            surfaceKey: const Key('color_picker_sv_box'),
            height: 148,
            borderRadius: 8,
            cursor: SystemMouseCursors.precise,
            painter: _SvBoxPainter(hsv: _hsv),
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
          const SizedBox(height: 10),
          // Hue Slider
          _InteractiveColorSurface(
            surfaceKey: const Key('color_picker_hue_slider'),
            height: 20,
            borderRadius: 10,
            cursor: SystemMouseCursors.click,
            painter: _HueSliderPainter(hue: _hsv.hue),
            onPosition: (Offset pos, Size size, bool commit) {
              final double hue = ((pos.dx / size.width).clamp(0.0, 1.0)) * 360.0;
              _applyHsvPick(_hsv.withHue(hue), commit: commit);
            },
            onCommit: () => _applyHsvPick(_hsv, commit: true),
          ),
          const SizedBox(height: 14),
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
            spacing: 6,
            runSpacing: 6,
            children: ChartPalette.colors.map((NamedCraftColor item) {
              final bool isSelected =
                  activeColor.toARGB32() == item.color.toARGB32();
              return _ColorSwatchButton(
                swatchKey: ValueKey<String>(
                  'palette_swatch_${ChartPalette.toHex(item.color)}',
                ),
                color: item.color,
                tooltip: '${item.name} (${ChartPalette.toHex(item.color)})',
                semanticLabel: item.name,
                selected: isSelected,
                size: 26,
                onTap: () => _selectColor(item.color),
              );
            }).toList(growable: false),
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
              Text(
                '${customColors.length}/${ChartController.maxCustomColors}',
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
              'Picked custom colors appear here.',
              style: theme.textTheme.bodySmall,
            )
          else
            Wrap(
              key: const Key('color_picker_custom_colors'),
              spacing: 6,
              runSpacing: 6,
              children: customColors.map((Color color) {
                final String hex = ChartPalette.toHex(color);
                final bool isSelected =
                    activeColor.toARGB32() == color.toARGB32();
                return _ColorSwatchButton(
                  swatchKey: ValueKey<String>('custom_swatch_$hex'),
                  color: color,
                  tooltip: 'Custom $hex',
                  semanticLabel: 'Custom $hex',
                  selected: isSelected,
                  size: 24,
                  onTap: () => _selectColor(color),
                );
              }).toList(growable: false),
            ),
          const SizedBox(height: 14),
          const Divider(),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Used Colors',
                  style: theme.textTheme.labelMedium,
                ),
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
                color: theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Theme.of(context).colorScheme.outline),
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
              children: breakdownEntries.map((MapEntry<Color, int> entry) {
                final Color color = entry.key;
                final int count = entry.value;
                final String hex = ChartPalette.toHex(color);
                final String label = ChartPalette.nameFor(color) ?? hex;
                final bool isSelected =
                    activeColor.toARGB32() == color.toARGB32();
                final int paintedTotal = widget.controller.paintedCount;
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
                                        color: theme.colorScheme.onSurfaceVariant,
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
              }).toList(growable: false),
            ),
        ],
      ),
    );
  }
}

class _InteractiveColorSurface extends StatefulWidget {
  const _InteractiveColorSurface({
    required this.surfaceKey,
    required this.height,
    required this.borderRadius,
    required this.cursor,
    required this.painter,
    required this.onPosition,
    required this.onCommit,
  });

  final Key surfaceKey;
  final double height;
  final double borderRadius;
  final MouseCursor cursor;
  final CustomPainter painter;
  final void Function(Offset localPosition, Size size, bool commit) onPosition;
  final VoidCallback onCommit;

  @override
  State<_InteractiveColorSurface> createState() =>
      _InteractiveColorSurfaceState();
}

class _InteractiveColorSurfaceState extends State<_InteractiveColorSurface> {
  bool _dragging = false;

  void _finishDrag() {
    if (_dragging) {
      _dragging = false;
      widget.onCommit();
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Size size = Size(constraints.maxWidth, widget.height);
        return GestureDetector(
          key: widget.surfaceKey,
          onPanDown: (DragDownDetails details) {
            if (size.width <= 0 || size.height <= 0) {
              return;
            }
            _dragging = true;
            widget.onPosition(details.localPosition, size, false);
          },
          onPanUpdate: (DragUpdateDetails details) {
            if (size.width <= 0 || size.height <= 0) {
              return;
            }
            widget.onPosition(details.localPosition, size, false);
          },
          onPanEnd: (_) => _finishDrag(),
          onPanCancel: _finishDrag,
          child: MouseRegion(
            cursor: widget.cursor,
            child: Container(
              width: size.width,
              height: size.height,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(widget.borderRadius),
                border: Border.all(color: Theme.of(context).colorScheme.outline),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(widget.borderRadius - 1),
                child: RepaintBoundary(
                  child: CustomPaint(
                    size: size,
                    painter: widget.painter,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ColorSwatchButton extends StatelessWidget {
  const _ColorSwatchButton({
    required this.swatchKey,
    required this.color,
    required this.tooltip,
    required this.semanticLabel,
    required this.selected,
    required this.size,
    required this.onTap,
  });

  final Key swatchKey;
  final Color color;
  final String tooltip;
  final String semanticLabel;
  final bool selected;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color checkColor = color.computeLuminance() > 0.55
        ? AppTheme.slateInk
        : Colors.white;
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          key: swatchKey,
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: selected
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.28),
                width: selected ? 2.2 : 1.0,
              ),
              boxShadow: selected
                  ? const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x28334E68),
                        blurRadius: 3,
                        spreadRadius: 0.5,
                      ),
                    ]
                  : null,
            ),
            child: selected
                ? Center(
                    child: Icon(
                      Icons.check_rounded,
                      size: size * 0.58,
                      color: checkColor,
                    ),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

class _SvBoxPainter extends CustomPainter {
  const _SvBoxPainter({required this.hsv});

  final HSVColor hsv;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final Color hueColor = HSVColor.fromAHSV(1.0, hsv.hue, 1.0, 1.0).toColor();

    final Paint satPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: <Color>[Colors.white, hueColor],
      ).createShader(rect);
    canvas.drawRect(rect, satPaint);

    final Paint valPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[Colors.transparent, Colors.black],
      ).createShader(rect);
    canvas.drawRect(rect, valPaint);

    final Offset thumb = Offset(
      (hsv.saturation.clamp(0.0, 1.0)) * size.width,
      (1.0 - hsv.value.clamp(0.0, 1.0)) * size.height,
    );
    final Paint outerRing = Paint()
      ..color = Colors.black.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    final Paint innerRing = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawCircle(thumb, 7.0, outerRing);
    canvas.drawCircle(thumb, 5.2, innerRing);
  }

  @override
  bool shouldRepaint(covariant _SvBoxPainter oldDelegate) {
    return oldDelegate.hsv != hsv;
  }
}

class _HueSliderPainter extends CustomPainter {
  const _HueSliderPainter({required this.hue});

  final double hue;

  static const List<Color> _hueStops = <Color>[
    Color(0xFFFF0000),
    Color(0xFFFFFF00),
    Color(0xFF00FF00),
    Color(0xFF00FFFF),
    Color(0xFF0000FF),
    Color(0xFFFF00FF),
    Color(0xFFFF0000),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final Paint trackPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: _hueStops,
      ).createShader(rect);
    canvas.drawRect(rect, trackPaint);

    final double thumbX = ((hue / 360.0).clamp(0.0, 1.0)) * size.width;
    final Offset center = Offset(
      thumbX.clamp(6.0, size.width - 6.0),
      size.height / 2,
    );

    final Paint fillPaint = Paint()..color = Colors.white;
    final Paint strokePaint = Paint()
      ..color = AppTheme.gridOuterBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawCircle(center, 6.5, fillPaint);
    canvas.drawCircle(center, 6.5, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _HueSliderPainter oldDelegate) {
    return (oldDelegate.hue - hue).abs() > 1e-4;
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
