import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// Legacy 4-tier shell viewport classes retained for incremental migration of
/// `StudioPage`. New responsive code should use [StudioBreakpoint] together with
/// [ResponsiveLayout.isShortLandscape] and [ResponsiveLayout.isCompactHeight].
enum StudioViewportClass {
  /// Narrow phone/split-pane layout (`width < 680`).
  compact,

  /// Wide but short landscape phone viewport (`width < 1024 && height < 500`).
  shortLandscape,

  /// Tablet or half-screen desktop (`680 <= width < 1024 && height >= 500`).
  tablet,

  /// Full multi-column desktop studio (`width >= 1024`).
  desktop,
}

/// Logical width-based breakpoints for Crossly's adaptive web interface.
///
/// Height and soft-keyboard constraints are intentionally decoupled from these
/// width tiers; use [ResponsiveLayout.isShortLandscape] and
/// [ResponsiveLayout.isCompactHeight] when adapting vertical density.
enum StudioBreakpoint {
  /// Ultra-narrow and standard phones (`width < 430`).
  compactMobile,

  /// Large phones and narrow split-screen panes (`430 <= width < 680`).
  expandedMobile,

  /// Portrait tablets and half-screen windows (`680 <= width < 1024`).
  tablet,

  /// Landscape tablets and compact laptops (`1024 <= width < 1280`).
  compactDesktop,

  /// Standard desktop monitors (`1280 <= width < 1920`).
  desktop,

  /// Wide and ultrawide studio displays (`width >= 1920`).
  wideDesktop;

  /// Whether the viewport width is within mobile phone tiers (`< 680`).
  bool get isMobile => this == compactMobile || this == expandedMobile;

  /// Whether the viewport is ultra-narrow mobile (`< 430`).
  bool get isCompactMobile => this == compactMobile;

  /// Whether the viewport is in the tablet tier (`680..1023`).
  bool get isTablet => this == tablet;

  /// Whether the viewport supports multi-column desktop layouts (`>= 1024`).
  bool get isDesktop =>
      this == compactDesktop || this == desktop || this == wideDesktop;

  /// Whether the viewport is standard desktop or wider (`>= 1280`).
  bool get isWide => this == desktop || this == wideDesktop;

  /// Whether the viewport is an ultrawide display (`>= 1920`).
  bool get isUltrawide => this == wideDesktop;
}

/// Breakpoints, touch ergonomics, and proportional layout helpers for Crossly.
abstract final class ResponsiveLayout {
  static const double compactMobileMaxWidth = 430.0;
  static const double expandedMobileMaxWidth = 680.0;
  static const double compactMaxWidth = 680.0;
  static const double shortLandscapeMinWidth = 540.0;
  static const double tabletMaxWidth = 1024.0;
  static const double compactDesktopMaxWidth = 1280.0;
  static const double desktopMinWidth = 1280.0;
  static const double wideDesktopMinWidth = 1920.0;
  static const double inlineToolbarMinWidth = 1560.0;

  static const double shortViewportMaxHeight = 500.0;
  static const double fullScreenDialogMaxHeight = 460.0;
  static const double compactHeightThreshold = 540.0;

  static const double minTouchTargetSize = 44.0;
  static const double defaultDesktopTargetSize = 38.0;

  /// Resolves the width-based [StudioBreakpoint] for a given logical [width].
  static StudioBreakpoint breakpointForWidth(double width) {
    if (!width.isFinite) {
      return StudioBreakpoint.desktop;
    }
    if (width < compactMobileMaxWidth) {
      return StudioBreakpoint.compactMobile;
    }
    if (width < expandedMobileMaxWidth) {
      return StudioBreakpoint.expandedMobile;
    }
    if (width < tabletMaxWidth) {
      return StudioBreakpoint.tablet;
    }
    if (width < compactDesktopMaxWidth) {
      return StudioBreakpoint.compactDesktop;
    }
    if (width < wideDesktopMinWidth) {
      return StudioBreakpoint.desktop;
    }
    return StudioBreakpoint.wideDesktop;
  }

  /// Resolves the active [StudioBreakpoint] from [MediaQuery.sizeOf].
  static StudioBreakpoint breakpointOf(BuildContext context) {
    return breakpointForWidth(MediaQuery.sizeOf(context).width);
  }

  /// Resolves the active [StudioBreakpoint] purely from [constraints.maxWidth].
  static StudioBreakpoint classifyWidth(BoxConstraints constraints) {
    return breakpointForWidth(constraints.maxWidth);
  }

  /// Resolves the legacy [StudioViewportClass] from [constraints].
  ///
  /// Desktop widths (`>= 1024`) are never downgraded into [StudioViewportClass.shortLandscape]
  /// when window height is constrained (e.g. `1440x490`).
  static StudioViewportClass classify(BoxConstraints constraints) {
    final double width = constraints.maxWidth;
    final double height = constraints.maxHeight;
    if (width >= tabletMaxWidth) {
      return StudioViewportClass.desktop;
    }
    if (width < compactMaxWidth) {
      if (height < shortViewportMaxHeight && width >= shortLandscapeMinWidth) {
        return StudioViewportClass.shortLandscape;
      }
      return StudioViewportClass.compact;
    }
    if (height < shortViewportMaxHeight && width > height) {
      return StudioViewportClass.shortLandscape;
    }
    return StudioViewportClass.tablet;
  }

  /// Resolves [StudioViewportClass] using un-keyboarded viewport height from
  /// [context] so soft-keyboard shrinkage never flips tablet/phone layouts into
  /// [StudioViewportClass.shortLandscape].
  static StudioViewportClass classifyContext(
    BuildContext context,
    BoxConstraints constraints,
  ) {
    final double width = constraints.maxWidth.isFinite
        ? constraints.maxWidth
        : MediaQuery.sizeOf(context).width;
    final double height = unkeyboardedViewportHeight(context);
    return classify(BoxConstraints(maxWidth: width, maxHeight: height));
  }

  /// Full layout viewport height prior to `Scaffold`/`Dialog` keyboard insets.
  ///
  /// Inside `Scaffold.body` and `Dialog`, `MediaQuery.sizeOf(context).height`
  /// preserves the un-keyboarded viewport height while child [BoxConstraints]
  /// shrink by `viewInsets.bottom`.
  static double unkeyboardedViewportHeight(BuildContext context) {
    return MediaQuery.sizeOf(context).height;
  }

  /// Remaining vertical viewport height above any active soft keyboard.
  static double availableViewportHeight(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    final EdgeInsets viewInsets = MediaQuery.viewInsetsOf(context);
    return math.max(0.0, size.height - viewInsets.bottom);
  }

  /// Whether a soft keyboard is likely open based on [MediaQuery.viewInsetsOf].
  static bool isKeyboardOpen(BuildContext context, {double threshold = 80.0}) {
    return MediaQuery.viewInsetsOf(context).bottom > threshold;
  }

  /// Whether the viewport is a genuine short landscape mobile/tablet screen
  /// (`width < 1024`, un-keyboarded `height < 500`, and `width > height`).
  ///
  /// Wide desktop windows (e.g. `1440x490`) and portrait devices with an open
  /// soft keyboard return `false`; use [isCompactHeight] for tight vertical
  /// density adaptations on any width class.
  static bool isShortLandscape(
    BuildContext context, {
    BoxConstraints? constraints,
  }) {
    final Size size = MediaQuery.sizeOf(context);
    final double width = constraints != null && constraints.maxWidth.isFinite
        ? constraints.maxWidth
        : size.width;
    final double height = size.height;
    return width < tabletMaxWidth &&
        height < shortViewportMaxHeight &&
        width > height;
  }

  /// Whether current vertical space (accounting for [constraints] or soft
  /// keyboard insets) is vertically tight and should compact vertical spacing.
  static bool isCompactHeight(
    BuildContext context, {
    BoxConstraints? constraints,
    double threshold = compactHeightThreshold,
  }) {
    final double currentHeight =
        constraints != null && constraints.maxHeight.isFinite
        ? constraints.maxHeight
        : availableViewportHeight(context);
    return currentHeight < threshold;
  }

  /// Whether dialogs should expand to a compact near-fullscreen frame to avoid
  /// narrow horizontal cramping or vertical keyboard/short-landscape overflow.
  static bool useFullScreenDialog(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    final double availableHeight = availableViewportHeight(context);
    return size.width <= compactMobileMaxWidth ||
        (size.width < tabletMaxWidth &&
            (size.height < fullScreenDialogMaxHeight ||
                availableHeight < 420.0));
  }

  /// Whether the active platform is primarily touch-driven (iOS, Android, Fuchsia).
  static bool isTouchPlatform() {
    return defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.fuchsia;
  }

  /// Whether the active platform follows Apple primary shortcut conventions (`Cmd`).
  static bool isApplePlatform() {
    return defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  /// Primary command modifier label for platform-appropriate shortcut hints.
  static String primaryShortcutModifier() {
    return isApplePlatform() ? 'Cmd' : 'Ctrl';
  }

  /// Whether interactive controls should expand to touch-friendly hit targets
  /// (`>= 44px`), covering mobile widths (`< 680`) and native touch platforms
  /// (iOS, Android, Fuchsia across phone and tablet viewports).
  static bool useCompactTouchTargets(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    return size.width < compactMaxWidth || isTouchPlatform();
  }

  /// Minimum interactive hit-target extent for buttons, toggles, and swatches.
  static double interactiveTargetSize(
    BuildContext context, {
    double desktopSize = defaultDesktopTargetSize,
  }) {
    return useCompactTouchTargets(context) ? minTouchTargetSize : desktopSize;
  }

  /// Whether the current viewport width is at least desktop (`>= 1024`).
  static bool isDesktopViewport(
    BuildContext context, {
    double? availableWidth,
  }) {
    final double width = availableWidth ?? MediaQuery.sizeOf(context).width;
    return width >= tabletMaxWidth;
  }

  /// Whether the current viewport width is standard desktop or wider (`>= 1280`).
  static bool isWideViewport(BuildContext context, {double? availableWidth}) {
    final double width = availableWidth ?? MediaQuery.sizeOf(context).width;
    return width >= desktopMinWidth;
  }

  /// Whether the current viewport width is ultrawide (`>= 1920`).
  static bool isUltrawideViewport(
    BuildContext context, {
    double? availableWidth,
  }) {
    final double width = availableWidth ?? MediaQuery.sizeOf(context).width;
    return width >= wideDesktopMinWidth;
  }

  /// Responsive dialog inset padding keeping dialogs roomy on `320px` mobile
  /// and short landscape viewports while preserving crisp margins on desktop.
  static EdgeInsets dialogInsetPadding(BuildContext context) {
    if (useFullScreenDialog(context)) {
      return const EdgeInsets.all(8.0);
    }
    final StudioBreakpoint bp = breakpointOf(context);
    final bool compactHeight = isCompactHeight(
      context,
      threshold: shortViewportMaxHeight,
    );
    return EdgeInsets.symmetric(
      horizontal: bp.isMobile ? 14.0 : 24.0,
      vertical: compactHeight ? 12.0 : 20.0,
    );
  }

  /// Computes a safe maximum dialog width bounded by viewport width and [cap].
  static double dialogMaxWidth(BuildContext context, {double cap = 520.0}) {
    final Size size = MediaQuery.sizeOf(context);
    final EdgeInsets inset = dialogInsetPadding(context);
    final double available = math.max(0.0, size.width - inset.horizontal);
    if (available <= 0.0) {
      return cap;
    }
    if (size.width <= compactMobileMaxWidth) {
      return available;
    }
    final StudioBreakpoint bp = breakpointForWidth(size.width);
    final double proportionCap = bp == StudioBreakpoint.tablet
        ? size.width * 0.88
        : cap;
    return math.min(available, math.min(cap, proportionCap));
  }

  /// Computes a safe maximum dialog height accounting for inset padding and
  /// active soft keyboard insets on web viewports.
  static double dialogMaxHeight(BuildContext context, {double cap = 760.0}) {
    final EdgeInsets inset = dialogInsetPadding(context);
    final double available = availableViewportHeight(context) - inset.vertical;
    if (available <= 0.0) {
      return cap;
    }
    return math.min(available, cap);
  }

  /// Proportional width for the left dimensions sidebar in dual-sidebar modes.
  static double leftSidebarWidth(double viewportWidth) {
    return switch (breakpointForWidth(viewportWidth)) {
      StudioBreakpoint.compactMobile => 240.0,
      StudioBreakpoint.expandedMobile => 256.0,
      StudioBreakpoint.tablet => 256.0,
      StudioBreakpoint.compactDesktop => viewportWidth < 1160.0 ? 236.0 : 248.0,
      StudioBreakpoint.desktop => viewportWidth >= 1600.0 ? 300.0 : 280.0,
      StudioBreakpoint.wideDesktop => (viewportWidth * 0.145).clamp(
        312.0,
        360.0,
      ),
    };
  }

  /// Context convenience wrapper for [leftSidebarWidth].
  static double leftSidebarWidthOf(
    BuildContext context, {
    double? viewportWidth,
  }) {
    return leftSidebarWidth(viewportWidth ?? MediaQuery.sizeOf(context).width);
  }

  /// Proportional width for the right color-picker sidebar in dual-sidebar modes.
  static double rightSidebarWidth(double viewportWidth) {
    return switch (breakpointForWidth(viewportWidth)) {
      StudioBreakpoint.compactMobile => 248.0,
      StudioBreakpoint.expandedMobile => 264.0,
      StudioBreakpoint.tablet => 264.0,
      StudioBreakpoint.compactDesktop => viewportWidth < 1160.0 ? 252.0 : 264.0,
      StudioBreakpoint.desktop => viewportWidth >= 1600.0 ? 312.0 : 292.0,
      StudioBreakpoint.wideDesktop => (viewportWidth * 0.155).clamp(
        320.0,
        380.0,
      ),
    };
  }

  /// Context convenience wrapper for [rightSidebarWidth].
  static double rightSidebarWidthOf(
    BuildContext context, {
    double? viewportWidth,
  }) {
    return rightSidebarWidth(viewportWidth ?? MediaQuery.sizeOf(context).width);
  }

  /// Proportional width for single-sidebar inspector layouts (tablet, drawers,
  /// and short-landscape overlays).
  static double singleSidebarWidth(double viewportWidth) {
    if (viewportWidth < expandedMobileMaxWidth) {
      return (viewportWidth * 0.82).clamp(240.0, 320.0);
    }
    if (viewportWidth < 820.0) {
      return (viewportWidth * 0.36).clamp(248.0, 290.0);
    }
    if (viewportWidth < tabletMaxWidth) {
      return 300.0;
    }
    if (viewportWidth >= wideDesktopMinWidth) {
      return (viewportWidth * 0.16).clamp(320.0, 380.0);
    }
    return 312.0;
  }

  /// Context convenience wrapper for [singleSidebarWidth].
  static double singleSidebarWidthOf(
    BuildContext context, {
    double? viewportWidth,
  }) {
    return singleSidebarWidth(
      viewportWidth ?? MediaQuery.sizeOf(context).width,
    );
  }

  /// Adaptive inner padding for sidebars, drawers, and inspector sheets.
  static EdgeInsets panelPadding(
    BuildContext context, {
    double? containerWidth,
  }) {
    final double width = containerWidth ?? MediaQuery.sizeOf(context).width;
    if (width < 264.0) {
      return const EdgeInsets.symmetric(horizontal: 10.0, vertical: 10.0);
    }
    if (width < compactMobileMaxWidth) {
      return const EdgeInsets.all(12.0);
    }
    if (width < compactDesktopMaxWidth) {
      return const EdgeInsets.all(14.0);
    }
    return const EdgeInsets.all(16.0);
  }

  /// Adaptive vertical spacing between logical sections inside panels and dialogs.
  static double sectionSpacing(BuildContext context, {double? containerWidth}) {
    final double width = containerWidth ?? MediaQuery.sizeOf(context).width;
    if (isCompactHeight(context) || width < compactMobileMaxWidth) {
      return 10.0;
    }
    if (width < compactDesktopMaxWidth) {
      return 12.0;
    }
    return 14.0;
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
