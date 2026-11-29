import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';

/// Top studio header housing brand mark, app version, toolbar, and theme toggle.
class StudioHeader extends StatelessWidget {
  const StudioHeader({
    super.key,
    this.toolbar,
    required this.isDarkMode,
    this.onToggleTheme,
  });

  final Widget? toolbar;
  final bool isDarkMode;
  final VoidCallback? onToggleTheme;

  static const Key headerKey = Key('studio_header');
  static const Key themeToggleKey = Key('studio_theme_toggle');

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    return Container(
      key: headerKey,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(bottom: BorderSide(color: colorScheme.outline)),
      ),
      child: Row(
        children: <Widget>[
          const _LoomBrandMark(),
          const SizedBox(width: 10),
          Column(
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
              ),
            ],
          ),
          if (toolbar != null) ...<Widget>[
            const SizedBox(width: 16),
            Expanded(
              child: Align(alignment: Alignment.centerRight, child: toolbar!),
            ),
          ] else
            const Spacer(),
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
                minimumSize: const Size(34, 34),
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
