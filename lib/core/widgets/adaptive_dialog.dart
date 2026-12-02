import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../utils/responsive_layout.dart';
import 'adaptive_scrollbar.dart';

/// Shared adaptive modal dialog shell for Crossly's configuration, import/export,
/// confirmation, and pattern-generation dialogs.
///
/// Automatically transitions between a centered max-width card on tablet/desktop
/// and a roomy near-fullscreen frame on narrow phones (`<= 430px`) or short
/// landscape screens (`< 460px` height), keeping a sticky header, scrollable
/// overflow-safe body with visible scrollbar, and sticky footer action bar.
class AdaptiveDialog extends StatelessWidget {
  const AdaptiveDialog({
    super.key,
    required this.title,
    this.subtitle,
    this.leadingIcon,
    this.leadingIconColor,
    this.leading,
    this.headerTrailing,
    required this.body,
    this.scrollable = true,
    this.bodyPadding,
    this.leadingAction,
    this.secondaryAction,
    this.primaryAction,
    this.footer,
    this.maxWidth = 480.0,
    this.maxHeight = 760.0,
    this.fullScreenOnCompact = true,
    this.showCloseButton = true,
    this.onClose,
    this.closeButtonKey,
    this.scrollController,
  });

  /// Convenience helper to present an [AdaptiveDialog] via [showDialog].
  static Future<T?> show<T>({
    required BuildContext context,
    required String title,
    String? subtitle,
    IconData? leadingIcon,
    Color? leadingIconColor,
    Widget? leading,
    Widget? headerTrailing,
    required Widget body,
    bool scrollable = true,
    EdgeInsetsGeometry? bodyPadding,
    Widget? leadingAction,
    Widget? secondaryAction,
    Widget? primaryAction,
    Widget? footer,
    double maxWidth = 480.0,
    double maxHeight = 760.0,
    bool fullScreenOnCompact = true,
    bool showCloseButton = true,
    VoidCallback? onClose,
    Key? closeButtonKey,
    ScrollController? scrollController,
    bool barrierDismissible = true,
    bool useRootNavigator = true,
  }) {
    return showDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      useRootNavigator: useRootNavigator,
      builder: (BuildContext dialogContext) {
        return AdaptiveDialog(
          title: title,
          subtitle: subtitle,
          leadingIcon: leadingIcon,
          leadingIconColor: leadingIconColor,
          leading: leading,
          headerTrailing: headerTrailing,
          body: body,
          scrollable: scrollable,
          bodyPadding: bodyPadding,
          leadingAction: leadingAction,
          secondaryAction: secondaryAction,
          primaryAction: primaryAction,
          footer: footer,
          maxWidth: maxWidth,
          maxHeight: maxHeight,
          fullScreenOnCompact: fullScreenOnCompact,
          showCloseButton: showCloseButton,
          onClose: onClose,
          closeButtonKey: closeButtonKey,
          scrollController: scrollController,
        );
      },
    );
  }

  /// Primary dialog heading rendered in the sticky header.
  final String title;

  /// Optional secondary heading text rendered below [title].
  final String? subtitle;

  /// Optional icon rendered before [title] when [leading] is null.
  final IconData? leadingIcon;

  /// Optional tint for [leadingIcon] (defaults to [ColorScheme.primary]).
  final Color? leadingIconColor;

  /// Optional custom leading widget rendered before [title].
  final Widget? leading;

  /// Optional trailing action(s) placed before the close button in the header.
  final Widget? headerTrailing;

  /// Main dialog content. Wrapped in a scrollable [AdaptiveScrollView] when
  /// [scrollable] is `true`.
  final Widget body;

  /// Whether [body] should be wrapped in a scrollable container with a visible
  /// scrollbar on overflow. Set `false` for custom multi-pane layouts.
  final bool scrollable;

  /// Padding applied around [body]. Defaults to adaptive `12px`/`16px` padding.
  final EdgeInsetsGeometry? bodyPadding;

  /// Optional left-aligned secondary footer action (for example `Reset`).
  final Widget? leadingAction;

  /// Optional right-aligned dismiss/cancel action placed left of [primaryAction].
  final Widget? secondaryAction;

  /// Optional right-aligned primary confirmation/submit action.
  final Widget? primaryAction;

  /// Optional custom sticky footer widget overriding [leadingAction],
  /// [secondaryAction], and [primaryAction].
  final Widget? footer;

  /// Maximum dialog width on tablet and desktop viewports.
  final double maxWidth;

  /// Maximum dialog height before clamping to viewport and keyboard insets.
  final double maxHeight;

  /// Whether narrow phones (`<= 430px`) and short landscape screens (`< 460px`
  /// height) expand to a compact near-fullscreen frame.
  final bool fullScreenOnCompact;

  /// Whether a close `×` button is shown on the trailing edge of the header.
  final bool showCloseButton;

  /// Callback invoked when the close button is pressed. Defaults to popping
  /// the enclosing route via `Navigator.of(context).maybePop()`.
  final VoidCallback? onClose;

  /// Optional widget key applied to the header close button.
  final Key? closeButtonKey;

  /// Optional external [ScrollController] used when [scrollable] is `true`.
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool compactFrame =
        fullScreenOnCompact && ResponsiveLayout.useFullScreenDialog(context);
    final bool compactVertical =
        compactFrame || ResponsiveLayout.isCompactHeight(context);
    final bool useTouch = ResponsiveLayout.useCompactTouchTargets(context);

    final EdgeInsets insetPadding = compactFrame
        ? const EdgeInsets.all(8.0)
        : ResponsiveLayout.dialogInsetPadding(context);
    final double effectiveMaxWidth = ResponsiveLayout.dialogMaxWidth(
      context,
      cap: maxWidth,
    );
    final double effectiveMaxHeight = ResponsiveLayout.dialogMaxHeight(
      context,
      cap: maxHeight,
    );
    final double effectiveMinWidth = math.min(280.0, effectiveMaxWidth);
    final EdgeInsetsGeometry effectiveBodyPadding =
        bodyPadding ?? EdgeInsets.all(compactFrame ? 12.0 : 16.0);

    final bool hasFooter =
        footer != null ||
        leadingAction != null ||
        secondaryAction != null ||
        primaryAction != null;

    final Widget headerWidget = _AdaptiveDialogHeader(
      title: title,
      subtitle: subtitle,
      leadingIcon: leadingIcon,
      leadingIconColor: leadingIconColor,
      leading: leading,
      headerTrailing: headerTrailing,
      showCloseButton: showCloseButton,
      closeButtonKey: closeButtonKey,
      compactFrame: compactFrame,
      compactVertical: compactVertical,
      useTouch: useTouch,
      onClose: onClose ?? () => Navigator.of(context).maybePop(),
    );

    final Widget paddedBody = effectiveBodyPadding == EdgeInsets.zero
        ? body
        : Padding(padding: effectiveBodyPadding, child: body);

    final Widget bodyContent = scrollable
        ? AdaptiveScrollView(
            controller: scrollController,
            padding: effectiveBodyPadding,
            child: body,
          )
        : paddedBody;

    final Widget? footerWidget = hasFooter
        ? _AdaptiveDialogFooterContainer(
            compactFrame: compactFrame,
            compactVertical: compactVertical,
            useTouch: useTouch,
            child:
                footer ??
                _AdaptiveDialogActionsBar(
                  leadingAction: leadingAction,
                  secondaryAction: secondaryAction,
                  primaryAction: primaryAction,
                ),
          )
        : null;

    return Dialog(
      backgroundColor: colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      insetPadding: insetPadding,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(compactFrame ? 12.0 : 14.0),
        side: BorderSide(color: colorScheme.outline),
      ),
      constraints: BoxConstraints(
        minWidth: effectiveMinWidth,
        maxWidth: effectiveMaxWidth,
        maxHeight: effectiveMaxHeight,
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          // Short viewports (or landscape mobile screens shrunk by an active
          // soft keyboard) scroll the whole dialog shell so body content is
          // never trapped in a tiny viewport sliver between header and footer.
          final bool keyboardOpen = ResponsiveLayout.isKeyboardOpen(context);
          final bool extremeShortViewport =
              constraints.maxHeight.isFinite &&
              (constraints.maxHeight < 210.0 ||
                  (keyboardOpen && constraints.maxHeight < 280.0));
          if (extremeShortViewport) {
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  headerWidget,
                  const Divider(height: 1),
                  paddedBody,
                  ?footerWidget,
                ],
              ),
            );
          }

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              headerWidget,
              const Divider(height: 1),
              Flexible(child: bodyContent),
              ?footerWidget,
            ],
          );
        },
      ),
    );
  }
}

class _AdaptiveDialogHeader extends StatelessWidget {
  const _AdaptiveDialogHeader({
    required this.title,
    required this.subtitle,
    required this.leadingIcon,
    required this.leadingIconColor,
    required this.leading,
    required this.headerTrailing,
    required this.showCloseButton,
    required this.closeButtonKey,
    required this.compactFrame,
    required this.compactVertical,
    required this.useTouch,
    required this.onClose,
  });

  final String title;
  final String? subtitle;
  final IconData? leadingIcon;
  final Color? leadingIconColor;
  final Widget? leading;
  final Widget? headerTrailing;
  final bool showCloseButton;
  final Key? closeButtonKey;
  final bool compactFrame;
  final bool compactVertical;
  final bool useTouch;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final double closeExtent = useTouch
        ? ResponsiveLayout.minTouchTargetSize
        : 36.0;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        compactFrame ? 10.0 : 16.0,
        compactVertical ? 8.0 : 10.0,
        compactFrame ? 4.0 : 8.0,
        compactVertical ? 8.0 : 10.0,
      ),
      child: Row(
        children: <Widget>[
          if (leading != null) ...<Widget>[
            leading!,
            const SizedBox(width: 8),
          ] else if (leadingIcon != null) ...<Widget>[
            Icon(
              leadingIcon,
              size: 20,
              color: leadingIconColor ?? colorScheme.primary,
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Semantics(
              header: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: theme.textTheme.titleMedium,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (subtitle != null) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: theme.textTheme.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (headerTrailing != null) ...<Widget>[
            const SizedBox(width: 6),
            headerTrailing!,
          ],
          if (showCloseButton) ...<Widget>[
            const SizedBox(width: 2),
            IconButton(
              key: closeButtonKey,
              tooltip: 'Close',
              onPressed: onClose,
              padding: EdgeInsets.zero,
              constraints: BoxConstraints(
                minWidth: closeExtent,
                minHeight: closeExtent,
              ),
              icon: const Icon(Icons.close_rounded, size: 20),
            ),
          ],
        ],
      ),
    );
  }
}

class _AdaptiveDialogFooterContainer extends StatelessWidget {
  const _AdaptiveDialogFooterContainer({
    required this.compactFrame,
    required this.compactVertical,
    required this.useTouch,
    required this.child,
  });

  final bool compactFrame;
  final bool compactVertical;
  final bool useTouch;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final Widget themedChild = useTouch
        ? Theme(
            data: theme.copyWith(
              materialTapTargetSize: MaterialTapTargetSize.padded,
            ),
            child: child,
          )
        : child;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        border: Border(top: BorderSide(color: colorScheme.outlineVariant)),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: compactFrame ? 10.0 : 16.0,
        vertical: compactVertical ? 8.0 : 10.0,
      ),
      child: themedChild,
    );
  }
}

class _AdaptiveDialogActionsBar extends StatelessWidget {
  const _AdaptiveDialogActionsBar({
    required this.leadingAction,
    required this.secondaryAction,
    required this.primaryAction,
  });

  final Widget? leadingAction;
  final Widget? secondaryAction;
  final Widget? primaryAction;

  @override
  Widget build(BuildContext context) {
    final List<Widget> trailingActions = <Widget>[
      ?secondaryAction,
      ?primaryAction,
    ];

    if (leadingAction == null) {
      return Align(
        alignment: Alignment.centerRight,
        child: Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8.0,
          runSpacing: 8.0,
          children: trailingActions,
        ),
      );
    }

    if (trailingActions.isEmpty) {
      return Align(alignment: Alignment.centerLeft, child: leadingAction!);
    }

    return Row(
      children: <Widget>[
        leadingAction!,
        const SizedBox(width: 8.0),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8.0,
              runSpacing: 8.0,
              children: trailingActions,
            ),
          ),
        ),
      ],
    );
  }
}
