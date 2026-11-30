import 'package:material_ui/material_ui.dart';

/// Signature for builders that receive a managed [ScrollController] bound to an
/// [AdaptiveScrollbar].
typedef AdaptiveScrollableBuilder = Widget Function(
  BuildContext context,
  ScrollController controller,
);

/// Reusable scrollbar wrapper that pairs a [Scrollbar] with its scrollable
/// [ScrollController] so overflow indicators remain discoverable on desktop and
/// compact mobile/short-landscape viewports.
class AdaptiveScrollbar extends StatefulWidget {
  /// Wraps [child] with a [Scrollbar] attached to an explicit [controller].
  const AdaptiveScrollbar({
    super.key,
    required ScrollController this.controller,
    required Widget this.child,
    this.thumbVisibility = true,
    this.interactive = true,
  }) : builder = null;

  /// Builds a scrollable via [builder], automatically creating and disposing a
  /// [ScrollController] when [controller] is omitted.
  const AdaptiveScrollbar.builder({
    super.key,
    this.controller,
    required AdaptiveScrollableBuilder this.builder,
    this.thumbVisibility = true,
    this.interactive = true,
  }) : child = null;

  final ScrollController? controller;
  final Widget? child;
  final AdaptiveScrollableBuilder? builder;

  /// Whether the scrollbar thumb remains visible whenever content overflows.
  final bool thumbVisibility;

  /// Whether the scrollbar thumb can be dragged directly by pointer input.
  final bool interactive;

  @override
  State<AdaptiveScrollbar> createState() => _AdaptiveScrollbarState();
}

class _AdaptiveScrollbarState extends State<AdaptiveScrollbar> {
  ScrollController? _ownedController;

  ScrollController get _effectiveController {
    return widget.controller ?? (_ownedController ??= ScrollController());
  }

  @override
  void didUpdateWidget(covariant AdaptiveScrollbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != null && _ownedController != null) {
      _ownedController!.dispose();
      _ownedController = null;
    }
  }

  @override
  void dispose() {
    _ownedController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ScrollController controller = _effectiveController;
    final Widget scrollChild = widget.builder != null
        ? widget.builder!(context, controller)
        : widget.child!;
    return Scrollbar(
      controller: controller,
      thumbVisibility: widget.thumbVisibility,
      interactive: widget.interactive,
      child: scrollChild,
    );
  }
}

/// Drop-in [SingleChildScrollView] wrapped in an [AdaptiveScrollbar] that stays
/// cleanly paired with a single [ScrollController].
class AdaptiveScrollView extends StatelessWidget {
  const AdaptiveScrollView({
    super.key,
    this.controller,
    this.padding,
    this.physics,
    this.scrollDirection = Axis.vertical,
    this.thumbVisibility = true,
    this.interactive = true,
    required this.child,
  });

  final ScrollController? controller;
  final EdgeInsetsGeometry? padding;
  final ScrollPhysics? physics;
  final Axis scrollDirection;
  final bool thumbVisibility;
  final bool interactive;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AdaptiveScrollbar.builder(
      controller: controller,
      thumbVisibility: thumbVisibility,
      interactive: interactive,
      builder: (BuildContext context, ScrollController activeController) {
        return SingleChildScrollView(
          controller: activeController,
          scrollDirection: scrollDirection,
          padding: padding,
          physics: physics,
          child: child,
        );
      },
    );
  }
}
