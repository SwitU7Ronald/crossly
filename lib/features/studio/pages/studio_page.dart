import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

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
/// desktop web, tablet, mobile portrait, and mobile landscape viewports.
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

class _StudioPageState extends State<StudioPage> {
  final FocusNode _shortcutFocusNode = FocusNode(
    debugLabel: 'studio_shortcuts',
  );
  final GlobalKey _chartCanvasKey = GlobalKey(
    debugLabel: 'studio_chart_canvas',
  );

  Size? _canvasViewportSize;
  Timer? _autoSaveTimer;
  _InspectorTab _activeInspectorTab = _InspectorTab.dimensions;
  bool _showCompactInspector = true;
  double _compactInspectorFraction = 0.42;
  bool _showTabbedSidebar = true;
  bool _showShortLandscapeSidebar = false;
  bool _showDimensionsPanel = true;
  bool _showColorPanel = true;

  @override
  void initState() {
    super.initState();
    _attachAutoSave(widget.chartRepository, widget.paletteRepository);
  }

  void _attachAutoSave(
    ChartCanvasRepository chart,
    ColorPaletteRepository palette,
  ) {
    if (!widget.enableAutoPersistence) {
      return;
    }
    widget.storageRepository.loadChart(chart: chart);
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
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(milliseconds: 400), () {
      widget.storageRepository.saveChart(
        chart: widget.chartRepository,
        palette: widget.paletteRepository,
      );
    });
  }

  @override
  void didUpdateWidget(covariant StudioPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.chartRepository != oldWidget.chartRepository ||
        widget.paletteRepository != oldWidget.paletteRepository ||
        widget.enableAutoPersistence != oldWidget.enableAutoPersistence) {
      _autoSaveTimer?.cancel();
      _detachAutoSave(oldWidget.chartRepository, oldWidget.paletteRepository);
      _attachAutoSave(widget.chartRepository, widget.paletteRepository);
    }
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    _detachAutoSave(widget.chartRepository, widget.paletteRepository);
    if (widget.enableAutoPersistence) {
      widget.storageRepository.saveChart(
        chart: widget.chartRepository,
        palette: widget.paletteRepository,
      );
    }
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

  Offset? get _viewportCenter {
    final Size? size = _canvasViewportSize;
    if (size == null) {
      return null;
    }
    return Offset(size.width / 2, size.height / 2);
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    return StudioShortcuts.handleKeyEvent(
      event: event,
      chart: widget.chartRepository,
      onFitToViewport: _fitToViewport,
      viewportCenter: _viewportCenter,
    );
  }

  void _toggleShortLandscapeTab(_InspectorTab tab) {
    setState(() {
      if (_showShortLandscapeSidebar && _activeInspectorTab == tab) {
        _showShortLandscapeSidebar = false;
      } else {
        _activeInspectorTab = tab;
        _showShortLandscapeSidebar = true;
      }
    });
  }

  Widget _buildChartCanvas() {
    return ChartCanvas(
      key: _chartCanvasKey,
      repository: widget.chartRepository,
      onViewportSizeChanged: _handleViewportSizeChanged,
    );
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
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final StudioViewportClass viewportClass =
                  ResponsiveLayout.classify(constraints);
              final double width = constraints.maxWidth;
              final double height = constraints.maxHeight;
              final bool isCompactBar =
                  viewportClass == StudioViewportClass.compact ||
                  viewportClass == StudioViewportClass.shortLandscape;
              final bool embedToolbar =
                  viewportClass == StudioViewportClass.desktop &&
                  width >= ResponsiveLayout.inlineToolbarMinWidth;
              final bool showToolbarRow = !embedToolbar && height >= 120.0;
              final bool showStatsBar = height >= 170.0;

              final Widget toolbar = StudioToolbar(
                chartRepository: widget.chartRepository,
                paletteRepository: widget.paletteRepository,
                patternRepository: widget.patternRepository,
                exportRepository: widget.exportRepository,
                fileRepository: widget.fileRepository,
                onFitToViewport: _fitToViewport,
                isCompact: isCompactBar,
                isEmbedded: embedToolbar,
              );

              final List<Widget> headerTrailing =
                  viewportClass == StudioViewportClass.shortLandscape
                  ? <Widget>[
                      _HeaderQuickPanelChip(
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
                        icon: Icons.palette_outlined,
                        label: 'Colors',
                        selected:
                            _showShortLandscapeSidebar &&
                            _activeInspectorTab == _InspectorTab.colors,
                        onTap: () =>
                            _toggleShortLandscapeTab(_InspectorTab.colors),
                      ),
                    ]
                  : const <Widget>[];

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (height >= 56.0)
                    StudioHeader(
                      isDarkMode: widget.isDarkMode,
                      onToggleTheme: widget.onToggleTheme,
                      toolbar: embedToolbar ? toolbar : null,
                      trailingActions: headerTrailing,
                      isCompact: isCompactBar,
                    ),
                  if (showToolbarRow) toolbar,
                  Expanded(
                    child: switch (viewportClass) {
                      StudioViewportClass.compact => _buildCompactLayout(),
                      StudioViewportClass.shortLandscape =>
                        _buildTabbedSideLayout(
                          sidebarWidth: math.min(
                            284.0,
                            math.max(220.0, width * 0.42),
                          ),
                          isOpen: _showShortLandscapeSidebar,
                          onToggleOpen: () => setState(() {
                            _showShortLandscapeSidebar =
                                !_showShortLandscapeSidebar;
                          }),
                        ),
                      StudioViewportClass.tablet => _buildTabbedSideLayout(
                        sidebarWidth: width >= 900 ? 304.0 : 276.0,
                        isOpen: _showTabbedSidebar,
                        onToggleOpen: () => setState(() {
                          _showTabbedSidebar = !_showTabbedSidebar;
                        }),
                      ),
                      StudioViewportClass.desktop => _buildDesktopLayout(
                        leftWidth: width >= ResponsiveLayout.wideDesktopMinWidth
                            ? 292.0
                            : 264.0,
                        rightWidth:
                            width >= ResponsiveLayout.wideDesktopMinWidth
                            ? 300.0
                            : 272.0,
                      ),
                    },
                  ),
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
  }) {
    return Row(
      key: StudioPage.desktopLayoutKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _AnimatedSidePanel(
          isOpen: _showDimensionsPanel,
          width: leftWidth,
          isLeftSide: true,
          child: DimensionsPanel(repository: widget.chartRepository),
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
        Expanded(child: _buildChartCanvas()),
        _PanelSlideToggle(
          isOpen: _showColorPanel,
          openTooltip: 'Hide Color Panel',
          closedTooltip: 'Show Color Panel',
          onTap: () => setState(() {
            _showColorPanel = !_showColorPanel;
          }),
        ),
        _AnimatedSidePanel(
          isOpen: _showColorPanel,
          width: rightWidth,
          isLeftSide: false,
          child: ColorPickerPanel(
            paletteRepository: widget.paletteRepository,
            usageProvider: widget.chartRepository,
          ),
        ),
      ],
    );
  }

  Widget _buildTabbedSideLayout({
    required double sidebarWidth,
    required bool isOpen,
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
                        onTap: () => setState(() {
                          _activeInspectorTab = _InspectorTab.dimensions;
                        }),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _InspectorTabButton(
                        tabKey: StudioPage.compactTabColorsKey,
                        icon: Icons.palette_outlined,
                        label: 'Colors',
                        selected: _activeInspectorTab == _InspectorTab.colors,
                        onTap: () => setState(() {
                          _activeInspectorTab = _InspectorTab.colors;
                        }),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _activeInspectorTab == _InspectorTab.dimensions
                    ? DimensionsPanel(repository: widget.chartRepository)
                    : ColorPickerPanel(
                        paletteRepository: widget.paletteRepository,
                        usageProvider: widget.chartRepository,
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCompactLayout() {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 80.0;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double workspaceWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 375.0;
        final double workspaceHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : 400.0;

        if (workspaceHeight < 72.0) {
          return _buildChartCanvas();
        }

        final bool useShortTabLabels = workspaceWidth < 430.0;
        final bool hideCanvasForTyping =
            _showCompactInspector && (keyboardOpen || workspaceHeight < 280.0);
        final double tabHeaderHeight =
            (_showCompactInspector && !hideCanvasForTyping) ? 63.0 : 55.0;
        final double bodySpace = math.max(
          0.0,
          workspaceHeight - tabHeaderHeight,
        );

        double inspectorHeight = 0.0;
        if (_showCompactInspector && !hideCanvasForTyping) {
          if (bodySpace <= 280.0) {
            inspectorHeight = bodySpace * 0.52;
          } else {
            final double minInspector = math.min(150.0, bodySpace * 0.4);
            final double maxInspector = math.max(
              minInspector,
              bodySpace - 140.0,
            );
            inspectorHeight = (bodySpace * _compactInspectorFraction).clamp(
              minInspector,
              maxInspector,
            );
          }
        }

        return Column(
          key: StudioPage.compactLayoutKey,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (hideCanvasForTyping)
              SizedBox.shrink(child: _buildChartCanvas())
            else
              Expanded(child: _buildChartCanvas()),
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              onVerticalDragUpdate: _showCompactInspector && bodySpace > 240.0
                  ? (DragUpdateDetails details) {
                      setState(() {
                        final double nextFraction =
                            _compactInspectorFraction -
                            (details.delta.dy / bodySpace);
                        _compactInspectorFraction = nextFraction.clamp(
                          0.26,
                          0.65,
                        );
                      });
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
                          width: 32,
                          height: 3,
                          decoration: BoxDecoration(
                            color: colorScheme.onSurfaceVariant.withValues(
                              alpha: 0.35,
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
                            onTap: () => setState(() {
                              if (_showCompactInspector &&
                                  _activeInspectorTab ==
                                      _InspectorTab.dimensions) {
                                _showCompactInspector = false;
                              } else {
                                _activeInspectorTab = _InspectorTab.dimensions;
                                _showCompactInspector = true;
                              }
                            }),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _InspectorTabButton(
                            tabKey: StudioPage.compactTabColorsKey,
                            icon: Icons.palette_outlined,
                            label: useShortTabLabels
                                ? 'Colors'
                                : 'Floss & Yarn Colors',
                            selected:
                                _showCompactInspector &&
                                _activeInspectorTab == _InspectorTab.colors,
                            onTap: () => setState(() {
                              if (_showCompactInspector &&
                                  _activeInspectorTab == _InspectorTab.colors) {
                                _showCompactInspector = false;
                              } else {
                                _activeInspectorTab = _InspectorTab.colors;
                                _showCompactInspector = true;
                              }
                            }),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          tooltip: _showCompactInspector
                              ? 'Collapse inspector panel'
                              : 'Expand inspector panel',
                          onPressed: () => setState(() {
                            _showCompactInspector = !_showCompactInspector;
                          }),
                          icon: Icon(
                            _showCompactInspector
                                ? Icons.keyboard_arrow_down_rounded
                                : Icons.keyboard_arrow_up_rounded,
                            size: 20,
                          ),
                          style: IconButton.styleFrom(
                            foregroundColor: colorScheme.onSurfaceVariant,
                            minimumSize: const Size(38, 36),
                            padding: const EdgeInsets.all(4),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (_showCompactInspector)
              if (hideCanvasForTyping)
                Expanded(
                  child: Container(
                    color: colorScheme.surface,
                    child: _activeInspectorTab == _InspectorTab.dimensions
                        ? DimensionsPanel(repository: widget.chartRepository)
                        : ColorPickerPanel(
                            paletteRepository: widget.paletteRepository,
                            usageProvider: widget.chartRepository,
                          ),
                  ),
                )
              else
                SizedBox(
                  height: inspectorHeight,
                  child: Container(
                    color: colorScheme.surface,
                    child: _activeInspectorTab == _InspectorTab.dimensions
                        ? DimensionsPanel(repository: widget.chartRepository)
                        : ColorPickerPanel(
                            paletteRepository: widget.paletteRepository,
                            usageProvider: widget.chartRepository,
                          ),
                  ),
                ),
          ],
        );
      },
    );
  }
}

class _AnimatedSidePanel extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
      width: isOpen ? width : 0.0,
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: isOpen
            ? Border(
                left: isLeftSide
                    ? BorderSide.none
                    : BorderSide(color: colorScheme.outline),
                right: isLeftSide
                    ? BorderSide(color: colorScheme.outline)
                    : BorderSide.none,
              )
            : null,
      ),
      child: IgnorePointer(
        ignoring: !isOpen,
        child: ClipRect(
          child: OverflowBox(
            alignment: isLeftSide ? Alignment.topRight : Alignment.topLeft,
            minWidth: width,
            maxWidth: width,
            child: isOpen ? child : const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}

class _HeaderQuickPanelChip extends StatelessWidget {
  const _HeaderQuickPanelChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color fg = selected ? colorScheme.onPrimary : colorScheme.onSurface;
    return Material(
      color: selected ? colorScheme.primary : colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? colorScheme.primary : colorScheme.outline,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 15, color: fg),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InspectorTabButton extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color fg = selected ? colorScheme.onPrimary : colorScheme.onSurface;
    return Material(
      color: selected
          ? colorScheme.primary
          : colorScheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        key: tabKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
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
      child: Semantics(
        button: true,
        label: isOpen ? openTooltip : closedTooltip,
        child: Material(
          color: colorScheme.surfaceContainerHigh,
          child: InkWell(
            onTap: onTap,
            child: Container(
              width: ResponsiveLayout.useCompactTouchTargets(context)
                  ? 26.0
                  : 22.0,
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
      ),
    );
  }
}
