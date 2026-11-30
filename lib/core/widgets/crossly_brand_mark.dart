import 'package:material_ui/material_ui.dart';

/// Reusable Crossly brand icon featuring the 3x3 cross-stitch X-pattern mark.
class CrosslyBrandMark extends StatelessWidget {
  const CrosslyBrandMark({super.key, this.size = 28.0});

  /// Outer width and height of the square brand mark.
  final double size;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final List<Color> cells = <Color>[
      colorScheme.primary,
      colorScheme.surfaceContainerHighest,
      colorScheme.secondary,
      colorScheme.surfaceContainerHighest,
      colorScheme.primary,
      colorScheme.surfaceContainerHighest,
      colorScheme.secondary,
      colorScheme.surfaceContainerHighest,
      colorScheme.primary,
    ];
    final double padding = size * (4.0 / 28.0);
    final double radius = size * (7.0 / 28.0);
    final double cellSize = size * (5.0 / 28.0);
    final double cellRadius = (size * (1.0 / 28.0)).clamp(1.0, 4.0);

    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(padding),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: colorScheme.outline),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List<Widget>.generate(3, (int r) {
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List<Widget>.generate(3, (int c) {
                return Container(
                  width: cellSize,
                  height: cellSize,
                  decoration: BoxDecoration(
                    color: cells[r * 3 + c],
                    borderRadius: BorderRadius.circular(cellRadius),
                  ),
                );
              }),
            );
          }),
        ),
      ),
    );
  }
}
