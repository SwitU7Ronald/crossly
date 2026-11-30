import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';

/// Selectable solid-color swatch tile used in palette grids and custom swatches.
class ColorSwatchButton extends StatefulWidget {
  const ColorSwatchButton({
    super.key,
    required this.swatchKey,
    required this.color,
    required this.tooltip,
    required this.semanticLabel,
    required this.selected,
    required this.size,
    required this.onTap,
    this.hitSize,
    this.focusNode,
    this.onFocusChange,
  });

  final Key swatchKey;
  final Color color;
  final String tooltip;
  final String semanticLabel;
  final bool selected;
  final double size;
  final VoidCallback onTap;

  /// Optional expanded interactive hit extent (e.g. `44.0` on touch viewports)
  /// centered around the visual [size] tile.
  final double? hitSize;

  /// Optional external focus node for keyboard navigation tracking.
  final FocusNode? focusNode;

  /// Optional listener notified when keyboard focus enters or leaves.
  final ValueChanged<bool>? onFocusChange;

  @override
  State<ColorSwatchButton> createState() => _ColorSwatchButtonState();
}

class _ColorSwatchButtonState extends State<ColorSwatchButton> {
  bool _focused = false;

  void _handleFocusChange(bool focused) {
    if (_focused != focused) {
      setState(() => _focused = focused);
    }
    widget.onFocusChange?.call(focused);
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color checkColor = widget.color.computeLuminance() > 0.36
        ? AppTheme.slateInk
        : Colors.white;
    final double effectiveHitSize = widget.hitSize != null
        ? math.max(widget.size, widget.hitSize!)
        : widget.size;
    final bool showDualRing = widget.selected || _focused;
    final Color outerRingColor = widget.selected && _focused
        ? colorScheme.secondary
        : colorScheme.primary;

    final Widget swatchTile = showDualRing
        ? Container(
            width: widget.size,
            height: widget.size,
            padding: const EdgeInsets.all(1.5),
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: outerRingColor, width: 2.0),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: outerRingColor.withValues(
                    alpha: _focused ? 0.38 : 0.24,
                  ),
                  blurRadius: _focused ? 4 : 3,
                  spreadRadius: _focused ? 1.0 : 0.4,
                ),
              ],
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: widget.color,
                borderRadius: BorderRadius.circular(3.5),
                border: Border.all(
                  color: colorScheme.onSurface.withValues(alpha: 0.16),
                  width: 0.5,
                ),
              ),
              child: widget.selected
                  ? Center(
                      child: Icon(
                        Icons.check_rounded,
                        size: math.max(11.0, widget.size * 0.50),
                        color: checkColor,
                      ),
                    )
                  : null,
            ),
          )
        : Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              color: widget.color,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: colorScheme.onSurface.withValues(alpha: 0.28),
                width: 1.0,
              ),
            ),
          );

    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.semanticLabel,
      child: Tooltip(
        message: widget.tooltip,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: widget.swatchKey,
            focusNode: widget.focusNode,
            onFocusChange: _handleFocusChange,
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(
              effectiveHitSize > widget.size ? 8 : 6,
            ),
            child: SizedBox(
              width: effectiveHitSize,
              height: effectiveHitSize,
              child: Center(child: swatchTile),
            ),
          ),
        ),
      ),
    );
  }
}
