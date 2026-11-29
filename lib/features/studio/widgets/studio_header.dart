import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';

/// Top studio header housing brand mark, app version, optional inline toolbar,
/// optional quick panel actions, and theme toggle.
class StudioHeader extends StatelessWidget {
  const StudioHeader({
    super.key,
    this.toolbar,
    this.trailingActions = const <Widget>[],
    required this.isDarkMode,
    this.onToggleTheme,
    this.isCompact = false,
  });

  final Widget? toolbar;
  final List<Widget> trailingActions;
  final bool isDarkMode;
  final VoidCallback? onToggleTheme;
  final bool isCompact;

  static const Key headerKey = Key('studio_header');
  static const Key themeToggleKey = Key('studio_theme_toggle');

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final double buttonExtent = isCompact ? 44.0 : 40.0;

    final Widget brandRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const ExcludeSemantics(child: _LoomBrandMark()),
        const SizedBox(width: 10),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                AppConstants.appName,
                style: theme.textTheme.titleMedium?.copyWith(height: 1.1),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                AppConstants.appVersion,
                key: const Key('header_app_version'),
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 10,
                  height: 1.1,
                  color: colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );

    return Container(
      key: headerKey,
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 10 : 14,
        vertical: isCompact ? 5 : 6,
      ),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(bottom: BorderSide(color: colorScheme.outline)),
      ),
      child: Row(
        children: <Widget>[
          if (toolbar != null) ...<Widget>[
            brandRow,
            const SizedBox(width: 14),
            Expanded(
              child: Align(alignment: Alignment.centerRight, child: toolbar!),
            ),
          ] else
            Expanded(child: brandRow),
          if (trailingActions.isNotEmpty) ...<Widget>[
            const SizedBox(width: 8),
            ...trailingActions,
          ],
          if (onToggleTheme != null) ...<Widget>[
            const SizedBox(width: 8),
            IconButton(
              key: themeToggleKey,
              onPressed: onToggleTheme,
              tooltip: isDarkMode
                  ? 'Switch to light mode'
                  : 'Switch to dark mode',
              icon: Icon(
                isDarkMode
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
                size: 20,
              ),
              style: IconButton.styleFrom(
                foregroundColor: colorScheme.onSurface,
                backgroundColor: colorScheme.surfaceContainerHigh,
                side: BorderSide(color: colorScheme.outline),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                minimumSize: Size(buttonExtent, buttonExtent),
                padding: const EdgeInsets.all(6),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LoomBrandMark extends StatelessWidget {
  const _LoomBrandMark();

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
    return Container(
      width: 28,
      height: 28,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: colorScheme.outline),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List<Widget>.generate(3, (int r) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List<Widget>.generate(3, (int c) {
              return Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: cells[r * 3 + c],
                  borderRadius: BorderRadius.circular(1),
                ),
              );
            }),
          );
        }),
      ),
    );
  }
}
