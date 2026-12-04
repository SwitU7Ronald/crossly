import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import '../../../core/utils/responsive_layout.dart';
import '../../chart_canvas/repositories/chart_canvas_repository.dart';
import '../../chart_canvas/widgets/chart_canvas.dart';
import '../../color_palette/repositories/color_palette_repository.dart';
import '../../color_palette/widgets/color_picker_panel.dart';
import '../../dimensions/widgets/dimensions_panel.dart';
import '../../import_export/repositories/chart_export_repository.dart';
import '../../import_export/repositories/chart_file_repository.dart';
import '../../random_pattern/repositories/random_pattern_repository.dart';
import '../repositories/studio_storage_repository.dart';
import '../utils/studio_shortcuts.dart';
import '../widgets/stats_bar.dart';
import '../widgets/studio_header.dart';
import '../widgets/studio_toolbar.dart';

enum _InspectorTab { dimensions, colors }

/// Responsive craft-studio workspace integrating dimensions, solid-color
/// palette/picker, interactive grid canvas, toolbar, and stats bar across
/// compact mobile, expanded mobile, tablet, compact desktop, desktop, and
/// wide desktop viewports.
class StudioPage extends StatefulWidget {
  const StudioPage({
    super.key,
    required this.chartRepository,
    required this.paletteRepository,
    required this.patternRepository,
    required this.exportRepository,
    required this.fileRepository,
    required this.storageRepository,
    this.isDarkMode = false,
    this.onToggleTheme,
    this.enableAutoPersistence = true,
  });

  final ChartCanvasRepository chartRepository;
  final ColorPaletteRepository paletteRepository;
  final RandomPatternRepository patternRepository;
  final ChartExportRepository exportRepository;
  final ChartFileRepository fileRepository;
  final StudioStorageRepository storageRepository;

  /// Whether dark mode is currently active.
  final bool isDarkMode;

  /// Callback invoked when the user toggles light/dark mode.
  final VoidCallback? onToggleTheme;

  /// Whether chart changes are automatically persisted to `localStorage`.
  final bool enableAutoPersistence;

  static const Key desktopLayoutKey = Key('studio_desktop_layout');
  static const Key compactLayoutKey = Key('studio_compact_layout');
  static const Key compactTabDimensionsKey = Key('compact_tab_dimensions');
  static const Key compactTabColorsKey = Key('compact_tab_colors');

  @override
  State<StudioPage> createState() => _StudioPageState();
}

class _StudioPageState extends State<StudioPage> with WidgetsBindingObserver {
  final FocusNode _shortcutFocusNode = FocusNode(
    debugLabel: StudioShortcuts.studioFocusLabel,
  );
  final FocusScopeNode _inspectorFocusScopeNode = FocusScopeNode(
    debugLabel: 'studio_inspector_scope',
  );
  final GlobalKey _chartCanvasKey = GlobalKey(
    debugLabel: 'studio_chart_canvas',
  );
  final GlobalKey _studioToolbarKey = GlobalKey(
    debugLabel: 'studio_toolbar',
  );
  final GlobalKey _dimensionsPanelKey = GlobalKey(
    debugLabel: 'studio_dimensions_panel',
  );
  final GlobalKey _colorPickerPanelKey = GlobalKey(
    debugLabel: 'studio_color_picker_panel',
  );
  final ValueNotifier<double> _compactInspectorFraction = ValueNotifier<double>(
    0.42,
  );

  Size? _canvasViewportSize;
  Timer? _autoSaveTimer;
  bool _hasPendingAutoSave = false;

  _InspectorTab _activeInspectorTab = _InspectorTab.dimensions;
  bool _showCompactInspector = false;
  bool _hasUserToggledCompactInspector = false;
  bool _showTabletSidebar = true;
  bool _showShortLandscapeSidebar = false;
  bool _showDimensionsPanel = true;
  bool _showColorPanel = true;

  StudioBreakpoint _currentBreakpoint = StudioBreakpoint.desktop;
  bool _currentShortLandscape = false;

  JSFunction? _jsFlushHandler;
  JSFunction? _jsVisibilityHandler;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _attachWebFlushListeners();
    _attachAutoSave(widget.chartRepository, widget.paletteRepository);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hasUserToggledCompactInspector) {
      final Size size = MediaQuery.sizeOf(context);
      final StudioBreakpoint bp = ResponsiveLayout.breakpointForWidth(
        size.width,
      );
      final bool shortLandscape = ResponsiveLayout.isShortLandscape(context);
      final bool shouldStartOpen =
          bp == StudioBreakpoint.expandedMobile &&
          !shortLandscape &&
          size.height >= 640.0;
      if (_showCompactInspector != shouldStartOpen) {
        _showCompactInspector = shouldStartOpen;
      }
    }
  }

  void _attachWebFlushListeners() {
    if (!kIsWeb) {
      return;
    }
    try {
      void onFlush(web.Event _) => _flushAutoSave();
      void onVisibilityChange(web.Event _) {
        if (web.document.visibilityState == 'hidden') {
          _flushAutoSave();
        }
      }

      _jsFlushHandler = onFlush.toJS;
      _jsVisibilityHandler = onVisibilityChange.toJS;
      web.window.addEventListener('pagehide', _jsFlushHandler!);
      web.window.addEventListener('beforeunload', _jsFlushHandler!);
      web.document.addEventListener('visibilitychange', _jsVisibilityHandler!);
    } catch (_) {
      // Ignore DOM listener errors on restricted environments.
    }
  }

  void _detachWebFlushListeners() {
    if (!kIsWeb) {
      return;
    }
    try {
      if (_jsFlushHandler != null) {
        web.window.removeEventListener('pagehide', _jsFlushHandler!);
        web.window.removeEventListener('beforeunload', _jsFlushHandler!);
      }
      if (_jsVisibilityHandler != null) {
        web.document.removeEventListener(
          'visibilitychange',
          _jsVisibilityHandler!,
        );
      }
    } catch (_) {
      // Ignore DOM cleanup errors.
    }
    _jsFlushHandler = null;
    _jsVisibilityHandler = null;
  }

  void _attachAutoSave(
    ChartCanvasRepository chart,
    ColorPaletteRepository palette,
  ) {
    if (!widget.enableAutoPersistence) {
      return;
    }
    widget.storageRepository.loadChart(chart: chart);
    _hasPendingAutoSave = false;
    chart.addListener(_scheduleAutoSave);
    palette.addListener(_scheduleAutoSave);
  }

  void _detachAutoSave(
    ChartCanvasRepository chart,
    ColorPaletteRepository palette,
  ) {
    chart.removeListener(_scheduleAutoSave);
    palette.removeListener(_scheduleAutoSave);
  }

  void _scheduleAutoSave() {
    if (!widget.enableAutoPersistence) {
      return;
    }
    _hasPendingAutoSave = true;
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(milliseconds: 750), _flushAutoSave);
  }

  void _flushAutoSave() {
    if (!widget.enableAutoPersistence) {
      return;
    }
    _autoSaveTimer?.cancel();
    _autoSaveTimer = null;
    if (!_hasPendingAutoSave) {
      return;
    }
    _hasPendingAutoSave = false;
    widget.storageRepository.saveChart(
      chart: widget.chartRepository,
      palette: widget.paletteRepository,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      _flushAutoSave();
    }
  }

  @override
  void didUpdateWidget(covariant StudioPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.chartRepository != oldWidget.chartRepository ||
        widget.paletteRepository != oldWidget.paletteRepository ||
        widget.enableAutoPersistence != oldWidget.enableAutoPersistence) {
      _flushAutoSave();
      _detachAutoSave(oldWidget.chartRepository, oldWidget.paletteRepository);
      _attachAutoSave(widget.chartRepository, widget.paletteRepository);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _detachWebFlushListeners();
    _autoSaveTimer?.cancel();
    _detachAutoSave(widget.chartRepository, widget.paletteRepository);
    if (widget.enableAutoPersistence && _hasPendingAutoSave) {
      widget.storageRepository.saveChart(
        chart: widget.chartRepository,
        palette: widget.paletteRepository,
      );
    }
    _compactInspectorFraction.dispose();
    _inspectorFocusScopeNode.dispose();
    _shortcutFocusNode.dispose();
    super.dispose();
  }

  void _handleViewportSizeChanged(Size size) {
    _canvasViewportSize = size;
  }

  void _fitToViewport() {
    final Size targetSize = _canvasViewportSize ?? const Size(720, 560);
    widget.chartRepository.fitToViewport(targetSize);
  }

  void _returnWorkspaceFocus() {
    if (!mounted || StudioShortcuts.isTextInputFocused()) {
      return;
    }
    if (!_shortcutFocusNode.hasFocus) {
      _shortcutFocusNode.requestFocus();
    }
  }

  void _returnFocusIfPointer() {
    if (FocusManager.instance.highlightMode == FocusHighlightMode.touch) {
      _returnWorkspaceFocus();
    }
  }

  Offset? get _viewportCenter {
    final Size? size = _canvasViewportSize;
    if (size == null) {
      return null;
    }
    return Offset(size.width / 2, size.height / 2);
  }

  void _toggleLeftOrDimensionsFromShortcut() {
    setState(() {
      if (_currentShortLandscape) {
        _toggleShortLandscapeTabState(_InspectorTab.dimensions);
      } else if (_currentBreakpoint.isDesktop) {
        _showDimensionsPanel = !_showDimensionsPanel;
      } else if (_currentBreakpoint.isTablet) {
        if (_showTabletSidebar &&
            _activeInspectorTab == _InspectorTab.dimensions) {
          _showTabletSidebar = false;
        } else {
          _activeInspectorTab = _InspectorTab.dimensions;
          _showTabletSidebar = true;
        }
      } else {
        _hasUserToggledCompactInspector = true;
        if (_showCompactInspector &&
            _activeInspectorTab == _InspectorTab.dimensions) {
          _showCompactInspector = false;
        } else {
          _activeInspectorTab = _InspectorTab.dimensions;
          _showCompactInspector = true;
        }
      }
    });
  }

  void _toggleRightOrColorsFromShortcut() {
    setState(() {
      if (_currentShortLandscape) {
        _toggleShortLandscapeTabState(_InspectorTab.colors);
      } else if (_currentBreakpoint.isDesktop) {
        _showColorPanel = !_showColorPanel;
      } else if (_currentBreakpoint.isTablet) {
        if (_showTabletSidebar && _activeInspectorTab == _InspectorTab.colors) {
          _showTabletSidebar = false;
        } else {
          _activeInspectorTab = _InspectorTab.colors;
          _showTabletSidebar = true;
        }
      } else {
        _hasUserToggledCompactInspector = true;
        if (_showCompactInspector &&
            _activeInspectorTab == _InspectorTab.colors) {
          _showCompactInspector = false;
        } else {
          _activeInspectorTab = _InspectorTab.colors;
          _showCompactInspector = true;
        }
      }
    });
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    return StudioShortcuts.handleKeyEvent(
      event: event,
      chart: widget.chartRepository,
      onFitToViewport: _fitToViewport,
      viewportCenter: _viewportCenter,
      onToggleLeftPanel: _toggleLeftOrDimensionsFromShortcut,
      onToggleRightPanel: _toggleRightOrColorsFromShortcut,
    );
  }

  void _toggleShortLandscapeTabState(_InspectorTab tab) {
    if (_showShortLandscapeSidebar && _activeInspectorTab == tab) {
      _showShortLandscapeSidebar = false;
    } else {
      _activeInspectorTab = tab;
      _showShortLandscapeSidebar = true;
    }
  }

  void _toggleShortLandscapeTab(_InspectorTab tab) {
    setState(() {
      _toggleShortLandscapeTabState(tab);
    });
    _returnFocusIfPointer();
  }

  Widget _buildChartCanvas() {
    return ChartCanvas(
      key: _chartCanvasKey,
      repository: widget.chartRepository,
      onViewportSizeChanged: _handleViewportSizeChanged,
    );
  }

  Widget _buildDimensionsPanel() {
    return DimensionsPanel(
      key: _dimensionsPanelKey,
      repository: widget.chartRepository,
    );
  }

  Widget _buildColorPickerPanel() {
    return ColorPickerPanel(
      key: _colorPickerPanelKey,
      paletteRepository: widget.paletteRepository,
      usageProvider: widget.chartRepository,
    );
  }

  /// Renders both inspector panels inside an [IndexedStack] so text
  /// controllers, focus, scroll positions, and achromatic HSV hue survive
  /// tab switching and collapse transitions.
  Widget _buildTabbedPanelsBody() {
    final bool isDimensions = _activeInspectorTab == _InspectorTab.dimensions;
    return FocusScope(
      node: _inspectorFocusScopeNode,
      child: IndexedStack(
        index: isDimensions ? 0 : 1,
        sizing: StackFit.expand,
        children: <Widget>[
          ExcludeFocus(
            excluding: !isDimensions,
            child: ExcludeSemantics(
              excluding: !isDimensions,
              child: _buildDimensionsPanel(),
            ),
          ),
          ExcludeFocus(
            excluding: isDimensions,
            child: ExcludeSemantics(
              excluding: isDimensions,
              child: _buildColorPickerPanel(),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool isKeyboardOpen = ResponsiveLayout.isKeyboardOpen(context);

    return Focus(
      focusNode: _shortcutFocusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Scaffold(
        backgroundColor: colorScheme.surfaceContainer,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final StudioBreakpoint breakpoint =
                  ResponsiveLayout.classifyWidth(constraints);
              final bool isShortLandscape = ResponsiveLayout.isShortLandscape(
                context,
                constraints: constraints,
              );
              final bool isCompactHeight = ResponsiveLayout.isCompactHeight(
                context,
                constraints: constraints,
              );
              final bool useTouch = ResponsiveLayout.useCompactTouchTargets(
                context,
              );
              _currentBreakpoint = breakpoint;
              _currentShortLandscape = isShortLandscape;

              final double width = constraints.maxWidth.isFinite
                  ? constraints.maxWidth
                  : MediaQuery.sizeOf(context).width;
              final double height = constraints.maxHeight.isFinite
                  ? constraints.maxHeight
                  : MediaQuery.sizeOf(context).height;
              final double textScale = MediaQuery.textScalerOf(context)
                  .scale(1.0);

              final bool isCompactChrome =
                  breakpoint.isMobile || isShortLandscape;
              final bool embedToolbar =
                  breakpoint.isDesktop &&
                  width >= ResponsiveLayout.inlineToolbarMinWidth &&
                  textScale <= 1.15;
              final bool showHeader = height >= 56.0;
              final bool showToolbarRow = !embedToolbar && height >= 120.0;
              final bool showStatsBar =
                  height >= 170.0 && !(isShortLandscape && isKeyboardOpen);

              final Widget toolbar = StudioToolbar(
                key: _studioToolbarKey,
                chartRepository: widget.chartRepository,
                paletteRepository: widget.paletteRepository,
                patternRepository: widget.patternRepository,
                exportRepository: widget.exportRepository,
                fileRepository: widget.fileRepository,
                onFitToViewport: _fitToViewport,
                onReturnFocus: _returnWorkspaceFocus,
                isCompact: isCompactChrome,
                isEmbedded: embedToolbar,
              );

              final List<Widget> headerTrailing;
              if (isShortLandscape) {
                headerTrailing = <Widget>[
                  _HeaderQuickPanelChip(
                    buttonKey: StudioPage.compactTabDimensionsKey,
                    icon: Icons.straighten_rounded,
                    label: 'Grid',
                    selected:
                        _showShortLandscapeSidebar &&
                        _activeInspectorTab == _InspectorTab.dimensions,
                    onTap: () =>
                        _toggleShortLandscapeTab(_InspectorTab.dimensions),
                  ),
                  const SizedBox(width: 6),
                  _HeaderQuickPanelChip(
                    buttonKey: StudioPage.compactTabColorsKey,
                    icon: Icons.palette_outlined,
                    label: 'Colors',
                    selected:
                        _showShortLandscapeSidebar &&
                        _activeInspectorTab == _InspectorTab.colors,
                    onTap: () => _toggleShortLandscapeTab(_InspectorTab.colors),
                  ),
                ];
              } else if (breakpoint.isTablet) {
                headerTrailing = <Widget>[
                  _HeaderQuickPanelChip(
                    icon: _showTabletSidebar
                        ? Icons.view_sidebar_rounded
                        : Icons.view_sidebar_outlined,
                    label: _showTabletSidebar ? 'Hide Panel' : 'Inspector',
                    selected: _showTabletSidebar,
                    onTap: () {
                      setState(() {
                        _showTabletSidebar = !_showTabletSidebar;
                      });
                      _returnFocusIfPointer();
                    },
                  ),
                ];
              } else {
                headerTrailing = const <Widget>[];
              }

              final Widget workspace;
              if (isShortLandscape) {
                final double sidebarWidth = ResponsiveLayout.singleSidebarWidth(
                  width,
                ).clamp(240.0, math.max(240.0, width * 0.44));
                workspace = _buildShortLandscapeLayout(
                  sidebarWidth: sidebarWidth,
                  isOpen: _showShortLandscapeSidebar,
                );
              } else if (breakpoint.isMobile) {
                workspace = _buildCompactLayout(
                  breakpoint: breakpoint,
                  isKeyboardOpen: isKeyboardOpen,
                  isCompactHeight: isCompactHeight,
                );
              } else if (breakpoint.isTablet) {
                workspace = _buildTabletSideLayout(
                  sidebarWidth: ResponsiveLayout.singleSidebarWidth(width),
                  isOpen: _showTabletSidebar,
                  useTouch: useTouch,
                  onToggleOpen: () {
                    setState(() {
                      _showTabletSidebar = !_showTabletSidebar;
                    });
                    _returnFocusIfPointer();
                  },
                );
              } else {
                workspace = _buildDesktopLayout(
                  leftWidth: ResponsiveLayout.leftSidebarWidth(width),
                  rightWidth: ResponsiveLayout.rightSidebarWidth(width),
                  useTouch: useTouch,
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (showHeader)
                    StudioHeader(
                      isDarkMode: widget.isDarkMode,
                      onToggleTheme: widget.onToggleTheme,
                      onReturnFocus: _returnWorkspaceFocus,
                      toolbar: embedToolbar ? toolbar : null,
                      trailingActions: headerTrailing,
                      isCompact: isCompactChrome,
                    ),
                  if (showToolbarRow) toolbar,
                  Expanded(child: workspace),
                  if (showStatsBar)
                    StatsBar(chartRepository: widget.chartRepository),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopLayout({
    required double leftWidth,
    required double rightWidth,
    required bool useTouch,
  }) {
    final bool showLeftShortcutsHint = !ResponsiveLayout.isTouchPlatform();
    return Row(
      key: StudioPage.desktopLayoutKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _AnimatedSidePanel(
          isOpen: _showDimensionsPanel,
          width: leftWidth,
          isLeftSide: true,
          child: _buildDimensionsPanel(),
        ),
        _PanelSlideToggle(
          isOpen: _showDimensionsPanel,
          isLeftSide: true,
          useTouch: useTouch,
          openTooltip: showLeftShortcutsHint
              ? 'Hide Dimensions Panel ([)'
              : 'Hide Dimensions Panel',
          closedTooltip: showLeftShortcutsHint
              ? 'Show Dimensions Panel ([)'
              : 'Show Dimensions Panel',
          onTap: () {
            setState(() {
              _showDimensionsPanel = !_showDimensionsPanel;
            });
            _returnFocusIfPointer();
          },
        ),
        Expanded(child: _buildChartCanvas()),
        _PanelSlideToggle(
          isOpen: _showColorPanel,
          isLeftSide: false,
          useTouch: useTouch,
          openTooltip: showLeftShortcutsHint
              ? 'Hide Color Panel (])'
              : 'Hide Color Panel',
          closedTooltip: showLeftShortcutsHint
              ? 'Show Color Panel (])'
              : 'Show Color Panel',
          onTap: () {
            setState(() {
              _showColorPanel = !_showColorPanel;
            });
            _returnFocusIfPointer();
          },
        ),
        _AnimatedSidePanel(
          isOpen: _showColorPanel,
          width: rightWidth,
          isLeftSide: false,
          child: _buildColorPickerPanel(),
        ),
      ],
    );
  }

  /// Short landscape layout: header chips toggle & switch the single drawer
  /// without duplicating a second tab strip inside the sidebar.
  Widget _buildShortLandscapeLayout({
    required double sidebarWidth,
    required bool isOpen,
  }) {
    return Row(
      key: StudioPage.desktopLayoutKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(child: _buildChartCanvas()),
        _AnimatedSidePanel(
          isOpen: isOpen,
          width: sidebarWidth,
          isLeftSide: false,
          child: _buildTabbedPanelsBody(),
        ),
      ],
    );
  }

  /// Tablet layout (`680-1023px`): single collapsible tabbed inspector paired
  /// with both a clear header toggle and a `>=44px` touch edge toggle.
  Widget _buildTabletSideLayout({
    required double sidebarWidth,
    required bool isOpen,
    required bool useTouch,
    required VoidCallback onToggleOpen,
  }) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Row(
      key: StudioPage.desktopLayoutKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(child: _buildChartCanvas()),
        _PanelSlideToggle(
          isOpen: isOpen,
          useTouch: useTouch,
          openTooltip: 'Hide Studio Inspector',
          closedTooltip: 'Show Studio Inspector',
          onTap: onToggleOpen,
        ),
        _AnimatedSidePanel(
          isOpen: isOpen,
          width: sidebarWidth,
          isLeftSide: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHigh,
                  border: Border(
                    bottom: BorderSide(color: colorScheme.outline),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: _InspectorTabButton(
                        tabKey: StudioPage.compactTabDimensionsKey,
                        icon: Icons.straighten_rounded,
                        label: 'Dimensions',
                        selected:
                            _activeInspectorTab == _InspectorTab.dimensions,
                        onTap: () {
                          setState(() {
                            _activeInspectorTab = _InspectorTab.dimensions;
                          });
                          _returnFocusIfPointer();
                        },
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _InspectorTabButton(
                        tabKey: StudioPage.compactTabColorsKey,
                        icon: Icons.palette_outlined,
                        label: 'Colors',
                        selected: _activeInspectorTab == _InspectorTab.colors,
                        onTap: () {
                          setState(() {
                            _activeInspectorTab = _InspectorTab.colors;
                          });
                          _returnFocusIfPointer();
                        },
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: _buildTabbedPanelsBody()),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCompactLayout({
    required StudioBreakpoint breakpoint,
    required bool isKeyboardOpen,
    required bool isCompactHeight,
  }) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final double toggleExtent = ResponsiveLayout.interactiveTargetSize(context);
    final double textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 1.8);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double workspaceWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 375.0;
        final double workspaceHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : 400.0;

        if (workspaceHeight < 72.0) {
          return Stack(
            key: StudioPage.compactLayoutKey,
            fit: StackFit.expand,
            children: <Widget>[
              _buildChartCanvas(),
              Offstage(
                offstage: true,
                child: ExcludeFocus(
                  excluding: true,
                  child: ExcludeSemantics(
                    excluding: true,
                    child: SizedBox(
                      width: workspaceWidth,
                      height: 220.0,
                      child: _buildTabbedPanelsBody(),
                    ),
                  ),
                ),
              ),
            ],
          );
        }

        final bool useShortTabLabels =
            breakpoint.isCompactMobile ||
            workspaceWidth < 390.0 ||
            textScale > 1.1;
        final bool inspectorTextFocused =
            _inspectorFocusScopeNode.hasFocus &&
            StudioShortcuts.isTextInputFocused();
        final bool hideCanvasForTyping =
            _showCompactInspector &&
            (workspaceHeight < 300.0 ||
                ((isKeyboardOpen || inspectorTextFocused || isCompactHeight) &&
                    workspaceHeight < 460.0));

        final double estimatedHeaderHeight = 54.0 * textScale + 12.0;
        final double availableBody = math.max(
          0.0,
          workspaceHeight - estimatedHeaderHeight,
        );

        Widget buildInspectorHeaderBar() {
          return GestureDetector(
            behavior: HitTestBehavior.translucent,
            onVerticalDragUpdate: _showCompactInspector && availableBody > 240.0
                ? (DragUpdateDetails details) {
                    final double nextFraction =
                        _compactInspectorFraction.value -
                        (details.delta.dy / availableBody);
                    _compactInspectorFraction.value = nextFraction.clamp(
                      0.26,
                      0.65,
                    );
                  }
                : null,
            child: Container(
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHigh,
                border: Border(
                  top: hideCanvasForTyping
                      ? BorderSide.none
                      : BorderSide(color: colorScheme.outline),
                  bottom: BorderSide(color: colorScheme.outline),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (_showCompactInspector && !hideCanvasForTyping)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Container(
                        width: 34,
                        height: 3.5,
                        decoration: BoxDecoration(
                          color: colorScheme.onSurfaceVariant.withValues(
                            alpha: 0.4,
                          ),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _InspectorTabButton(
                          tabKey: StudioPage.compactTabDimensionsKey,
                          icon: Icons.straighten_rounded,
                          label: useShortTabLabels
                              ? 'Dimensions'
                              : 'Dimensions & Grid',
                          selected:
                              _showCompactInspector &&
                              _activeInspectorTab == _InspectorTab.dimensions,
                          onTap: () {
                            setState(() {
                              _hasUserToggledCompactInspector = true;
                              if (_showCompactInspector &&
                                  _activeInspectorTab ==
                                      _InspectorTab.dimensions) {
                                _showCompactInspector = false;
                              } else {
                                _activeInspectorTab = _InspectorTab.dimensions;
                                _showCompactInspector = true;
                              }
                            });
                            _returnFocusIfPointer();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _InspectorTabButton(
                          tabKey: StudioPage.compactTabColorsKey,
                          icon: Icons.palette_outlined,
                          label: useShortTabLabels
                              ? 'Colors'
                              : 'Colors & Palette',
                          selected:
                              _showCompactInspector &&
                              _activeInspectorTab == _InspectorTab.colors,
                          onTap: () {
                            setState(() {
                              _hasUserToggledCompactInspector = true;
                              if (_showCompactInspector &&
                                  _activeInspectorTab == _InspectorTab.colors) {
                                _showCompactInspector = false;
                              } else {
                                _activeInspectorTab = _InspectorTab.colors;
                                _showCompactInspector = true;
                              }
                            });
                            _returnFocusIfPointer();
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        tooltip: _showCompactInspector
                            ? 'Collapse inspector panel'
                            : 'Expand inspector panel',
                        onPressed: () {
                          setState(() {
                            _hasUserToggledCompactInspector = true;
                            _showCompactInspector = !_showCompactInspector;
                          });
                          _returnFocusIfPointer();
                        },
                        icon: Icon(
                          _showCompactInspector
                              ? Icons.keyboard_arrow_down_rounded
                              : Icons.keyboard_arrow_up_rounded,
                          size: 20,
                        ),
                        style: IconButton.styleFrom(
                          foregroundColor: colorScheme.onSurfaceVariant,
                          minimumSize: Size(toggleExtent, toggleExtent),
                          padding: const EdgeInsets.all(6),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }

        final Widget headerBar = buildInspectorHeaderBar();

        if (hideCanvasForTyping) {
          return Column(
            key: StudioPage.compactLayoutKey,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Offstage(
                offstage: true,
                child: ExcludeFocus(
                  excluding: true,
                  child: ExcludeSemantics(
                    excluding: true,
                    child: SizedBox(
                      width: workspaceWidth,
                      height: math.max(160.0, workspaceHeight * 0.5),
                      child: _buildChartCanvas(),
                    ),
                  ),
                ),
              ),
              headerBar,
              Expanded(
                child: Container(
                  color: colorScheme.surface,
                  child: _buildTabbedPanelsBody(),
                ),
              ),
            ],
          );
        }

        if (!_showCompactInspector) {
          return Column(
            key: StudioPage.compactLayoutKey,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(child: _buildChartCanvas()),
              headerBar,
              Offstage(
                offstage: true,
                child: ExcludeFocus(
                  excluding: true,
                  child: ExcludeSemantics(
                    excluding: true,
                    child: SizedBox(
                      width: workspaceWidth,
                      height: 240.0,
                      child: _buildTabbedPanelsBody(),
                    ),
                  ),
                ),
              ),
            ],
          );
        }

        return ValueListenableBuilder<double>(
          valueListenable: _compactInspectorFraction,
          builder:
              (BuildContext context, double fraction, Widget? canvasChild) {
                final double inspectorHeight;
                if (availableBody <= 260.0) {
                  inspectorHeight = math.max(110.0, availableBody * 0.52);
                } else {
                  final double minInspector = math.min(
                    156.0,
                    availableBody * 0.4,
                  );
                  final double maxInspector = math.max(
                    minInspector,
                    availableBody - 132.0,
                  );
                  inspectorHeight = (availableBody * fraction).clamp(
                    minInspector,
                    maxInspector,
                  );
                }

                return Column(
                  key: StudioPage.compactLayoutKey,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(child: canvasChild!),
                    headerBar,
                    SizedBox(
                      height: inspectorHeight,
                      child: Container(
                        color: colorScheme.surface,
                        child: _buildTabbedPanelsBody(),
                      ),
                    ),
                  ],
                );
              },
          child: _buildChartCanvas(),
        );
      },
    );
  }
}

class _AnimatedSidePanel extends StatefulWidget {
  const _AnimatedSidePanel({
    required this.isOpen,
    required this.width,
    required this.isLeftSide,
    required this.child,
  });

  final bool isOpen;
  final double width;
  final bool isLeftSide;
  final Widget child;

  @override
  State<_AnimatedSidePanel> createState() => _AnimatedSidePanelState();
}

class _AnimatedSidePanelState extends State<_AnimatedSidePanel> {
  late bool _isSettledClosed;

  @override
  void initState() {
    super.initState();
    _isSettledClosed = !widget.isOpen;
  }

  @override
  void didUpdateWidget(covariant _AnimatedSidePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOpen) {
      _isSettledClosed = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    final bool offstage = !widget.isOpen && _isSettledClosed;

    return AnimatedContainer(
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
      width: widget.isOpen ? widget.width : 0.0,
      onEnd: () {
        if (!widget.isOpen && mounted && !_isSettledClosed) {
          setState(() {
            _isSettledClosed = true;
          });
        }
      },
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: widget.isOpen
            ? Border(
                left: widget.isLeftSide
                    ? BorderSide.none
                    : BorderSide(color: colorScheme.outline),
                right: widget.isLeftSide
                    ? BorderSide(color: colorScheme.outline)
                    : BorderSide.none,
              )
            : null,
      ),
      child: IgnorePointer(
        ignoring: !widget.isOpen,
        child: ExcludeFocus(
          excluding: !widget.isOpen,
          child: ExcludeSemantics(
            excluding: !widget.isOpen,
            child: ClipRect(
              child: OverflowBox(
                alignment: widget.isLeftSide
                    ? Alignment.topRight
                    : Alignment.topLeft,
                minWidth: widget.width,
                maxWidth: widget.width,
                child: Offstage(offstage: offstage, child: widget.child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderQuickPanelChip extends StatefulWidget {
  const _HeaderQuickPanelChip({
    this.buttonKey,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Key? buttonKey;
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_HeaderQuickPanelChip> createState() => _HeaderQuickPanelChipState();
}

class _HeaderQuickPanelChipState extends State<_HeaderQuickPanelChip> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color fg = widget.selected
        ? colorScheme.onPrimary
        : colorScheme.onSurface;
    final bool isShortHeight = MediaQuery.sizeOf(context).height < 420.0;
    final double rawMinHeight = ResponsiveLayout.interactiveTargetSize(context);
    final double minHeight = isShortHeight
        ? 36.0.clamp(36.0, rawMinHeight)
        : rawMinHeight;

    return Semantics(
      container: true,
      button: true,
      selected: widget.selected,
      label: widget.label,
      onTap: widget.onTap,
      child: Material(
        color: widget.selected
            ? colorScheme.primary
            : colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          key: widget.buttonKey,
          onTap: widget.onTap,
          excludeFromSemantics: true,
          onFocusChange: (bool focused) {
            if (_focused != focused) {
              setState(() => _focused = focused);
            }
          },
          borderRadius: BorderRadius.circular(8),
          child: Container(
            constraints: BoxConstraints(minHeight: minHeight),
            padding: EdgeInsets.symmetric(
              horizontal: isShortHeight ? 8 : 10,
              vertical: isShortHeight ? 5 : 7,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _focused
                    ? (widget.selected
                          ? colorScheme.onPrimary
                          : colorScheme.primary)
                    : (widget.selected
                          ? colorScheme.primary
                          : colorScheme.outline),
                width: _focused ? 1.8 : 1.0,
              ),
            ),
            child: ExcludeSemantics(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(widget.icon, size: 16, color: fg),
                  const SizedBox(width: 5),
                  Text(
                    widget.label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InspectorTabButton extends StatefulWidget {
  const _InspectorTabButton({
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
  State<_InspectorTabButton> createState() => _InspectorTabButtonState();
}

class _InspectorTabButtonState extends State<_InspectorTabButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color fg = widget.selected
        ? colorScheme.onPrimary
        : colorScheme.onSurface;
    final double minHeight = ResponsiveLayout.interactiveTargetSize(context);

    return Semantics(
      container: true,
      button: true,
      selected: widget.selected,
      label: widget.label,
      onTap: widget.onTap,
      child: Material(
        color: widget.selected
            ? colorScheme.primary
            : colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          key: widget.tabKey,
          onTap: widget.onTap,
          excludeFromSemantics: true,
          onFocusChange: (bool focused) {
            if (_focused != focused) {
              setState(() => _focused = focused);
            }
          },
          borderRadius: BorderRadius.circular(8),
          child: Container(
            constraints: BoxConstraints(minHeight: minHeight),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _focused
                    ? (widget.selected
                          ? colorScheme.onPrimary
                          : colorScheme.primary)
                    : (widget.selected
                          ? colorScheme.primary
                          : colorScheme.outline),
                width: _focused ? 1.8 : 1.0,
              ),
            ),
            child: ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(widget.icon, size: 16, color: fg),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      widget.label,
                      style: TextStyle(
                        fontSize: 12.5,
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
        ),
      ),
    );
  }
}

class _PanelSlideToggle extends StatefulWidget {
  const _PanelSlideToggle({
    required this.isOpen,
    required this.openTooltip,
    required this.closedTooltip,
    required this.onTap,
    this.isLeftSide = false,
    this.useTouch = false,
  });

  final bool isOpen;
  final String openTooltip;
  final String closedTooltip;
  final VoidCallback onTap;
  final bool isLeftSide;
  final bool useTouch;

  @override
  State<_PanelSlideToggle> createState() => _PanelSlideToggleState();
}

class _PanelSlideToggleState extends State<_PanelSlideToggle> {
  bool _focused = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final IconData icon = widget.isLeftSide
        ? (widget.isOpen
              ? Icons.chevron_left_rounded
              : Icons.chevron_right_rounded)
        : (widget.isOpen
              ? Icons.chevron_right_rounded
              : Icons.chevron_left_rounded);
    final String tooltip = widget.isOpen
        ? widget.openTooltip
        : widget.closedTooltip;
    final double stripWidth = widget.useTouch ? 28.0 : 20.0;

    return Semantics(
      container: true,
      button: true,
      expanded: widget.isOpen,
      label: tooltip,
      onTap: widget.onTap,
      child: Tooltip(
        message: tooltip,
        excludeFromSemantics: true,
        child: Material(
          color: _hovered
              ? colorScheme.surfaceContainerHighest
              : colorScheme.surfaceContainerHigh,
          child: InkWell(
            onTap: widget.onTap,
            excludeFromSemantics: true,
            onHover: (bool hovered) {
              if (_hovered != hovered) {
                setState(() => _hovered = hovered);
              }
            },
            onFocusChange: (bool focused) {
              if (_focused != focused) {
                setState(() => _focused = focused);
              }
            },
            child: ExcludeSemantics(
              child: Container(
                width: stripWidth,
                decoration: BoxDecoration(
                  border: Border(
                    left: widget.isLeftSide
                        ? (_focused
                              ? BorderSide(color: colorScheme.primary, width: 2)
                              : BorderSide.none)
                        : BorderSide(
                            color: _focused
                                ? colorScheme.primary
                                : colorScheme.outline,
                            width: _focused ? 2 : 1,
                          ),
                    right: widget.isLeftSide
                        ? BorderSide(
                            color: _focused
                                ? colorScheme.primary
                                : colorScheme.outline,
                            width: _focused ? 2 : 1,
                          )
                        : (_focused
                              ? BorderSide(color: colorScheme.primary, width: 2)
                              : BorderSide.none),
                  ),
                ),
                child: Center(
                  child: Container(
                    width: widget.useTouch ? 22.0 : 16.0,
                    height: 52.0,
                    decoration: BoxDecoration(
                      color: _hovered || _focused
                          ? colorScheme.primaryContainer.withValues(alpha: 0.7)
                          : colorScheme.surfaceContainerLowest.withValues(
                              alpha: 0.55,
                            ),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: _hovered || _focused
                            ? colorScheme.primary.withValues(alpha: 0.55)
                            : colorScheme.outlineVariant,
                      ),
                    ),
                    child: Center(
                      child: Icon(
                        icon,
                        size: widget.useTouch ? 18 : 16,
                        color: _hovered || _focused
                            ? colorScheme.primary
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
