import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';

/// Selectable solid-color swatch tile used in palette grids and custom swatches.
class ColorSwatchButton extends StatelessWidget {
  const ColorSwatchButton({
    super.key,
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
                    : Theme.of(context).colorScheme.onSurface
                          .withValues(alpha: 0.28),
                width: selected ? 2.2 : 1.0,
              ),
              boxShadow: selected
                  ? <BoxShadow>[
                      BoxShadow(
                        color: Theme.of(context).colorScheme.primary
                            .withValues(alpha: 0.28),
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
