import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// Adaptive window classes derived strictly from available layout constraints
/// rather than hardware guesses or device orientation.
enum StudioViewportClass {
  /// Narrow phone/split-pane layout (`width < 680`).
  compact,

  /// Wide but short landscape phone viewport (`width >= 680 && height < 500`).
  shortLandscape,

  /// Tablet or half-screen desktop (`680 <= width < 1140 && height >= 500`).
  tablet,

  /// Full 3-column desktop studio (`width >= 1140 && height >= 500`).
  desktop,
}

/// Breakpoints and adaptive layout helpers for Crossly's web UI.
abstract final class ResponsiveLayout {
  static const double compactMaxWidth = 680.0;
  static const double shortLandscapeMinWidth = 540.0;
  static const double tabletMaxWidth = 1140.0;
  static const double wideDesktopMinWidth = 1280.0;
  static const double inlineToolbarMinWidth = 1400.0;
  static const double shortViewportMaxHeight = 500.0;

  /// Resolves the active [StudioViewportClass] from [constraints].
  static StudioViewportClass classify(BoxConstraints constraints) {
    final double width = constraints.maxWidth;
    final double height = constraints.maxHeight;
    if (height < shortViewportMaxHeight && width >= shortLandscapeMinWidth) {
      return StudioViewportClass.shortLandscape;
    }
    if (width < compactMaxWidth) {
      return StudioViewportClass.compact;
    }
    if (width < tabletMaxWidth) {
      return StudioViewportClass.tablet;
    }
    return StudioViewportClass.desktop;
  }

  /// Responsive dialog inset padding keeping dialogs comfortable on `320px`
  /// mobile viewports while preserving clean margins on desktop.
  static EdgeInsets dialogInsetPadding(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    final bool isCompact = size.width < compactMaxWidth;
    final bool isShort = size.height < shortViewportMaxHeight;
    return EdgeInsets.symmetric(
      horizontal: isCompact ? 12.0 : 24.0,
      vertical: isShort ? 12.0 : 20.0,
    );
  }

  /// Computes a safe maximum dialog body height accounting for inset padding
  /// and soft keyboard insets on mobile web viewports.
  static double dialogMaxHeight(BuildContext context, {double cap = 760.0}) {
    final Size size = MediaQuery.sizeOf(context);
    final EdgeInsets viewInsets = MediaQuery.viewInsetsOf(context);
    final EdgeInsets inset = dialogInsetPadding(context);
    final double available = size.height - viewInsets.bottom - inset.vertical;
    if (available <= 0) {
      return cap;
    }
    return available < cap ? available : cap;
  }

  /// Returns whether interactive touch targets should expand for smaller screens.
  static bool useCompactTouchTargets(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    return size.width < compactMaxWidth || size.height < shortViewportMaxHeight;
  }
}

/// Enables mouse, trackpad, touch, and stylus dragging for horizontal utility
/// strips (such as compact toolbars and status strips) without altering vertical
/// text-editing panels.
class HorizontalStripScrollBehavior extends MaterialScrollBehavior {
  const HorizontalStripScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const <PointerDeviceKind>{
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
  };
}
