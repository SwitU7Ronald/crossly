import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/responsive_layout.dart';
import '../../../core/widgets/crossly_brand_mark.dart';

/// Top studio header housing brand mark, app version, optional inline toolbar,
/// optional quick panel actions, and theme toggle.
class StudioHeader extends StatelessWidget {
  const StudioHeader({
    super.key,
    this.toolbar,
    this.trailingActions = const <Widget>[],
    required this.isDarkMode,
    this.onToggleTheme,
    this.onReturnFocus,
    this.isCompact = false,
  });

  final Widget? toolbar;
  final List<Widget> trailingActions;
  final bool isDarkMode;
  final VoidCallback? onToggleTheme;
  final VoidCallback? onReturnFocus;
  final bool isCompact;

  static const Key headerKey = Key('studio_header');
  static const Key themeToggleKey = Key('studio_theme_toggle');

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final StudioBreakpoint bp = ResponsiveLayout.breakpointOf(context);
    final bool isShortHeight = MediaQuery.sizeOf(context).height < 420.0;
    final double rawButtonExtent = ResponsiveLayout.interactiveTargetSize(
      context,
      desktopSize: 40.0,
    );
    final double buttonExtent = isShortHeight
        ? 36.0.clamp(36.0, rawButtonExtent)
        : rawButtonExtent;
    final double markSize = isCompact ? 22.0 : 28.0;

    final Widget brandRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CrosslyBrandMark(size: markSize),
        SizedBox(width: isCompact ? 8 : 10),
        Flexible(
          child: isCompact
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        AppConstants.appName,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 15,
                          height: 1.15,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      AppConstants.appVersion,
                      key: const Key('header_app_version'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10.5,
                        height: 1.15,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      AppConstants.appName,
                      style: theme.textTheme.titleMedium?.copyWith(
                        height: 1.15,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      AppConstants.appVersion,
                      key: const Key('header_app_version'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 11,
                        height: 1.15,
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

    return Semantics(
      header: true,
      container: true,
      child: Container(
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
              Flexible(flex: 0, child: brandRow),
              const SizedBox(width: 14),
              Expanded(
                child: Align(
                  alignment: bp.isUltrawide
                      ? Alignment.center
                      : Alignment.centerRight,
                  child: toolbar!,
                ),
              ),
            ] else
              Expanded(child: brandRow),
            if (trailingActions.isNotEmpty) ...<Widget>[
              const SizedBox(width: 8),
              Flexible(
                flex: 0,
                child: ScrollConfiguration(
                  behavior: const HorizontalStripScrollBehavior(),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: trailingActions,
                    ),
                  ),
                ),
              ),
            ],
            if (onToggleTheme != null) ...<Widget>[
              const SizedBox(width: 8),
              IconButton(
                key: themeToggleKey,
                onPressed: () {
                  onToggleTheme!();
                  if (FocusManager.instance.highlightMode ==
                      FocusHighlightMode.touch) {
                    onReturnFocus?.call();
                  }
                },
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
      ),
    );
  }
}
