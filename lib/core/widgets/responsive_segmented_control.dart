import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/responsive_layout.dart';

/// Shared choice chip styled to match Crossly's theme tokens and touch targets.
class StyledChoiceChip extends StatelessWidget {
  const StyledChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.icon,
    this.tooltip,
    this.useTabular = false,
  });

  final String label;
  final bool selected;
  final VoidCallback? onSelected;
  final IconData? icon;
  final String? tooltip;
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
      avatar: icon != null
          ? Icon(
              icon,
              size: 15,
              color: selected
                  ? colorScheme.onPrimaryContainer
                  : colorScheme.onSurfaceVariant,
            )
          : null,
      label: Text(label, style: labelStyle),
      tooltip: tooltip,
      selected: selected,
      onSelected: onSelected == null ? null : (_) => onSelected!(),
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

/// Adaptive segmented selector that renders as a single-line [SegmentedButton]
/// when labels fit cleanly, tries optional [compactLabelOf] labels if needed,
/// and falls back to a multi-row [Wrap] of [StyledChoiceChip]s on ultra-narrow
/// viewports or large accessibility/browser zoom text scales.
class ResponsiveSegmentedControl<T> extends StatelessWidget {
  const ResponsiveSegmentedControl({
    super.key,
    this.segmentedKey,
    required this.value,
    required this.values,
    required this.labelOf,
    required this.onChanged,
    this.compactLabelOf,
    this.tooltipOf,
    this.iconOf,
    this.fontSize = 12.0,
    this.desktopHeight = 36.0,
  });

  final Key? segmentedKey;
  final T value;
  final List<T> values;
  final String Function(T item) labelOf;
  final String Function(T item)? compactLabelOf;
  final String Function(T item)? tooltipOf;
  final IconData? Function(T item)? iconOf;
  final ValueChanged<T> onChanged;
  final double fontSize;
  final double desktopHeight;

  bool _labelsFitSingleLine(
    BuildContext context,
    List<String> labels,
    double maxWidth,
    TextStyle labelStyle,
    bool hasIcons,
  ) {
    if (labels.isEmpty || !maxWidth.isFinite) {
      return true;
    }
    final double segmentWidth = maxWidth / labels.length;
    final double iconAllowance = hasIcons ? 24.0 : 0.0;
    final double availableTextWidth = segmentWidth - 22.0 - iconAllowance;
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
        : desktopHeight;
    final TextStyle labelStyle = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w600,
      height: 1.15,
    );
    final bool hasIcons = iconOf != null && values.any((T v) => iconOf!(v) != null);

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
          hasIcons,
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
            hasIcons,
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
                  return StyledChoiceChip(
                    label: labelOf(item),
                    icon: iconOf?.call(item),
                    tooltip: tooltipOf?.call(item),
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
            final T item = values[index];
            final IconData? icon = iconOf?.call(item);
            return ButtonSegment<T>(
              value: item,
              tooltip: tooltipOf?.call(item),
              icon: icon != null ? Icon(icon, size: 16) : null,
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
