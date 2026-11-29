import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/chart_controller.dart';
import '../models/chart_models.dart';
import '../utils/chart_storage_service.dart';
import '../widgets/chart_canvas.dart';
import '../widgets/color_picker_panel.dart';
import '../widgets/dimensions_panel.dart';
import '../widgets/stats_bar.dart';
import '../widgets/studio_toolbar.dart';

enum _CompactInspectorTab { dimensions, colors }

/// Responsive daylight craft-studio workspace integrating dimensions,
/// solid-color palette/picker, interactive grid canvas, toolbar, and stats bar.
class StudioScreen extends StatefulWidget {
  const StudioScreen({
    super.key,
    this.controller,
    this.isDarkMode = false,
    this.onToggleTheme,
  });

  static const String appVersion = 'v1.0.1';

  /// Optional external controller (helpful for testing); created and owned
  /// internally if omitted.
  final ChartController? controller;

  /// Whether dark mode is currently active.
  final bool isDarkMode;

  /// Callback invoked when the user toggles light/dark mode.
  final VoidCallback? onToggleTheme;

  static const Key headerKey = Key('studio_header');
  static const Key themeToggleKey = Key('studio_theme_toggle');
  static const Key desktopLayoutKey = Key('studio_desktop_layout');
  static const Key compactLayoutKey = Key('studio_compact_layout');
  static const Key compactTabDimensionsKey = Key('compact_tab_dimensions');
  static const Key compactTabColorsKey = Key('compact_tab_colors');

  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  static const double _compactBreakpoint = 760.0;
  static const double _wideDesktopBreakpoint = 1120.0;

  late ChartController _controller;
  late bool _ownsController;
  final FocusNode _shortcutFocusNode = FocusNode(debugLabel: 'studio_shortcuts');

  Size? _canvasViewportSize;
  Timer? _autoSaveTimer;
  _CompactInspectorTab _compactTab = _CompactInspectorTab.dimensions;
  bool _showDimensionsPanel = true;
  bool _showColorPanel = true;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? ChartController();
    if (_ownsController) {
      ChartStorageService.loadChart(_controller);
      _controller.addListener(_scheduleAutoSave);
    }
  }

  void _scheduleAutoSave() {
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(milliseconds: 400), () {
      ChartStorageService.saveChart(_controller);
    });
  }

  @override
  void didUpdateWidget(covariant StudioScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      _autoSaveTimer?.cancel();
      if (_ownsController) {
        _controller.removeListener(_scheduleAutoSave);
        _controller.dispose();
      }
      _ownsController = widget.controller == null;
      _controller = widget.controller ?? ChartController();
      if (_ownsController) {
        ChartStorageService.loadChart(_controller);
        _controller.addListener(_scheduleAutoSave);
      }
    }
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    if (_ownsController) {
      _controller.removeListener(_scheduleAutoSave);
      ChartStorageService.saveChart(_controller);
      _controller.dispose();
    }
    _shortcutFocusNode.dispose();
    super.dispose();
  }

  void _handleViewportSizeChanged(Size size) {
    _canvasViewportSize = size;
  }

  void _fitToViewport() {
    final Size targetSize = _canvasViewportSize ?? const Size(720, 560);
    _controller.fitToViewport(targetSize);
  }

  Offset? get _viewportCenter {
    final Size? size = _canvasViewportSize;
    if (size == null) {
      return null;
    }
    return Offset(size.width / 2, size.height / 2);
  }

  bool _isTextInputFocused() {
    final FocusNode? primary = FocusManager.instance.primaryFocus;
    final BuildContext? ctx = primary?.context;
    if (ctx == null) {
      return false;
    }
    if (ctx.widget is EditableText) {
      return true;
    }
    return ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (_isTextInputFocused()) {
      return KeyEventResult.ignored;
    }

    final Set<LogicalKeyboardKey> pressed =
        HardwareKeyboard.instance.logicalKeysPressed;
    final bool hasPrimaryModifier =
        pressed.contains(LogicalKeyboardKey.controlLeft) ||
        pressed.contains(LogicalKeyboardKey.controlRight) ||
        pressed.contains(LogicalKeyboardKey.metaLeft) ||
        pressed.contains(LogicalKeyboardKey.metaRight);
    final bool hasShift =
        pressed.contains(LogicalKeyboardKey.shiftLeft) ||
        pressed.contains(LogicalKeyboardKey.shiftRight);
    final bool hasAlt =
        pressed.contains(LogicalKeyboardKey.altLeft) ||
        pressed.contains(LogicalKeyboardKey.altRight);

    final LogicalKeyboardKey key = event.logicalKey;

    // Undo / Redo
    if (hasPrimaryModifier && !hasAlt && key == LogicalKeyboardKey.keyZ) {
      if (hasShift) {
        _controller.redo();
      } else {
        _controller.undo();
      }
      return KeyEventResult.handled;
    }
    if (hasPrimaryModifier && !hasAlt && key == LogicalKeyboardKey.keyY) {
      _controller.redo();
      return KeyEventResult.handled;
    }

    // Zoom shortcuts
    if (key == LogicalKeyboardKey.equal ||
        key == LogicalKeyboardKey.add ||
        key == LogicalKeyboardKey.numpadAdd) {
      _controller.zoomBy(1.25, focalPoint: _viewportCenter);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.minus ||
        key == LogicalKeyboardKey.numpadSubtract) {
      _controller.zoomBy(1 / 1.25, focalPoint: _viewportCenter);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit0 ||
        key == LogicalKeyboardKey.numpad0) {
      _fitToViewport();
      return KeyEventResult.handled;
    }

    // Single-key tool switching when no modifier is held
    if (!hasPrimaryModifier && !hasAlt && event is KeyDownEvent) {
      if (key == LogicalKeyboardKey.keyB) {
        _controller.setTool(ChartTool.paint);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyE) {
        _controller.setTool(ChartTool.erase);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyG) {
        _controller.setTool(ChartTool.fill);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyH) {
        _controller.setTool(ChartTool.pan);
        return KeyEventResult.handled;
      }
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Focus(
      focusNode: _shortcutFocusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Scaffold(
        backgroundColor: colorScheme.surfaceContainer,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _StudioHeader(
                controller: _controller,
                onFitToViewport: _fitToViewport,
                isDarkMode: widget.isDarkMode,
                onToggleTheme: widget.onToggleTheme,
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    final double width = constraints.maxWidth;
                    if (width < _compactBreakpoint) {
                      return _buildCompactLayout();
                    }
                    final bool isWide = width >= _wideDesktopBreakpoint;
                    final double leftWidth = isWide ? 288.0 : 246.0;
                    final double rightWidth = isWide ? 296.0 : 254.0;
                    return _buildDesktopLayout(
                      leftWidth: leftWidth,
                      rightWidth: rightWidth,
                    );
                  },
                ),
              ),
              StatsBar(controller: _controller),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopLayout({
    required double leftWidth,
    required double rightWidth,
  }) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Row(
      key: StudioScreen.desktopLayoutKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          width: _showDimensionsPanel ? leftWidth : 0,
          clipBehavior: Clip.hardEdge,
          decoration: BoxDecoration(
            color: colorScheme.surface,
            border: _showDimensionsPanel
                ? Border(
                    right: BorderSide(color: colorScheme.outline),
                  )
                : null,
          ),
          child: _showDimensionsPanel
              ? DimensionsPanel(controller: _controller)
              : const SizedBox.shrink(),
        ),
        _PanelSlideToggle(
          isOpen: _showDimensionsPanel,
          isLeftSide: true,
          openTooltip: 'Hide Dimensions Panel',
          closedTooltip: 'Show Dimensions Panel',
          onTap: () => setState(() {
            _showDimensionsPanel = !_showDimensionsPanel;
          }),
        ),
        Expanded(
          child: ChartCanvas(
            controller: _controller,
            onViewportSizeChanged: _handleViewportSizeChanged,
          ),
        ),
        _PanelSlideToggle(
          isOpen: _showColorPanel,
          openTooltip: 'Hide Color Panel',
          closedTooltip: 'Show Color Panel',
          onTap: () => setState(() {
            _showColorPanel = !_showColorPanel;
          }),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          width: _showColorPanel ? rightWidth : 0,
          clipBehavior: Clip.hardEdge,
          decoration: BoxDecoration(
            color: colorScheme.surface,
            border: _showColorPanel
                ? Border(
                    left: BorderSide(color: colorScheme.outline),
                  )
                : null,
          ),
          child: _showColorPanel
              ? ColorPickerPanel(controller: _controller)
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _buildCompactLayout() {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Column(
      key: StudioScreen.compactLayoutKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          flex: 3,
          child: ChartCanvas(
            controller: _controller,
            onViewportSizeChanged: _handleViewportSizeChanged,
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHigh,
            border: Border(
              top: BorderSide(color: colorScheme.outline),
              bottom: BorderSide(color: colorScheme.outline),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            children: <Widget>[
              Expanded(
                child: _CompactTabButton(
                  tabKey: StudioScreen.compactTabDimensionsKey,
                  icon: Icons.straighten_rounded,
                  label: 'Dimensions & Grid',
                  selected: _compactTab == _CompactInspectorTab.dimensions,
                  onTap: () => setState(() {
                    _compactTab = _CompactInspectorTab.dimensions;
                  }),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _CompactTabButton(
                  tabKey: StudioScreen.compactTabColorsKey,
                  icon: Icons.palette_outlined,
                  label: 'Floss & Yarn Colors',
                  selected: _compactTab == _CompactInspectorTab.colors,
                  onTap: () => setState(() {
                    _compactTab = _CompactInspectorTab.colors;
                  }),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          flex: 2,
          child: Container(
            color: colorScheme.surface,
            child: _compactTab == _CompactInspectorTab.dimensions
                ? DimensionsPanel(controller: _controller)
                : ColorPickerPanel(controller: _controller),
          ),
        ),
      ],
    );
  }
}

class _StudioHeader extends StatelessWidget {
  const _StudioHeader({
    required this.controller,
    required this.onFitToViewport,
    required this.isDarkMode,
    this.onToggleTheme,
  });

  final ChartController controller;
  final VoidCallback onFitToViewport;
  final bool isDarkMode;
  final VoidCallback? onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    return Container(
      key: StudioScreen.headerKey,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(
          bottom: BorderSide(color: colorScheme.outline),
        ),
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
                'Crossly',
                style: theme.textTheme.titleMedium?.copyWith(height: 1.1),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                StudioScreen.appVersion,
                key: const Key('header_app_version'),
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 10,
                  height: 1.1,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: StudioToolbar(
                controller: controller,
                onFitToViewport: onFitToViewport,
              ),
            ),
          ),
          if (onToggleTheme != null) ...<Widget>[
            const SizedBox(width: 8),
            IconButton(
              key: StudioScreen.themeToggleKey,
              onPressed: onToggleTheme,
              tooltip:
                  isDarkMode ? 'Switch to light mode' : 'Switch to dark mode',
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

class _CompactTabButton extends StatelessWidget {
  const _CompactTabButton({
    required this.tabKey,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Key tabKey;
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color fg = selected ? colorScheme.onPrimary : colorScheme.onSurface;
    return Material(
      color: selected ? colorScheme.primary : colorScheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        key: tabKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? colorScheme.primary : colorScheme.outline,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon, size: 15, color: fg),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PanelSlideToggle extends StatelessWidget {
  const _PanelSlideToggle({
    required this.isOpen,
    required this.openTooltip,
    required this.closedTooltip,
    required this.onTap,
    this.isLeftSide = false,
  });

  final bool isOpen;
  final String openTooltip;
  final String closedTooltip;
  final VoidCallback onTap;
  final bool isLeftSide;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final IconData icon = isLeftSide
        ? (isOpen ? Icons.chevron_left_rounded : Icons.chevron_right_rounded)
        : (isOpen ? Icons.chevron_right_rounded : Icons.chevron_left_rounded);

    return Tooltip(
      message: isOpen ? openTooltip : closedTooltip,
      child: Material(
        color: colorScheme.surfaceContainerHigh,
        child: InkWell(
          onTap: onTap,
          child: Container(
            width: 22,
            decoration: BoxDecoration(
              border: Border(
                left: isLeftSide
                    ? BorderSide.none
                    : BorderSide(color: colorScheme.outline),
                right: isLeftSide
                    ? BorderSide(color: colorScheme.outline)
                    : BorderSide.none,
              ),
            ),
            child: Center(
              child: Icon(
                icon,
                size: 18,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
