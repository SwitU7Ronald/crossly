import 'dart:async';

import 'package:material_ui/material_ui.dart';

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

enum _CompactInspectorTab { dimensions, colors }

/// Responsive craft-studio workspace integrating dimensions, solid-color
/// palette/picker, interactive grid canvas, toolbar, and stats bar.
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
  static const double _compactBreakpoint = 760.0;
  static const double _wideDesktopBreakpoint = 1120.0;

  final FocusNode _shortcutFocusNode = FocusNode(
    debugLabel: 'studio_shortcuts',
  );

  Size? _canvasViewportSize;
  Timer? _autoSaveTimer;
  _CompactInspectorTab _compactTab = _CompactInspectorTab.dimensions;
  bool _showCompactInspector = true;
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
              final double width = constraints.maxWidth;
              final bool isCompact = width < _compactBreakpoint;
              final bool isWide = width >= _wideDesktopBreakpoint;
              final double leftWidth = isWide ? 288.0 : 246.0;
              final double rightWidth = isWide ? 296.0 : 254.0;
              final Widget toolbar = StudioToolbar(
                chartRepository: widget.chartRepository,
                paletteRepository: widget.paletteRepository,
                patternRepository: widget.patternRepository,
                exportRepository: widget.exportRepository,
                fileRepository: widget.fileRepository,
                onFitToViewport: _fitToViewport,
                isCompact: isCompact,
              );

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  StudioHeader(
                    isDarkMode: widget.isDarkMode,
                    onToggleTheme: widget.onToggleTheme,
                    toolbar: isCompact ? null : toolbar,
                  ),
                  if (isCompact) toolbar,
                  Expanded(
                    child: isCompact
                        ? _buildCompactLayout()
                        : _buildDesktopLayout(
                            leftWidth: leftWidth,
                            rightWidth: rightWidth,
                          ),
                  ),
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
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Row(
      key: StudioPage.desktopLayoutKey,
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
                ? Border(right: BorderSide(color: colorScheme.outline))
                : null,
          ),
          child: _showDimensionsPanel
              ? DimensionsPanel(repository: widget.chartRepository)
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
            repository: widget.chartRepository,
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
                ? Border(left: BorderSide(color: colorScheme.outline))
                : null,
          ),
          child: _showColorPanel
              ? ColorPickerPanel(
                  paletteRepository: widget.paletteRepository,
                  usageProvider: widget.chartRepository,
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _buildCompactLayout() {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Column(
      key: StudioPage.compactLayoutKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          flex: 3,
          child: ChartCanvas(
            repository: widget.chartRepository,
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
                  tabKey: StudioPage.compactTabDimensionsKey,
                  icon: Icons.straighten_rounded,
                  label: 'Dimensions & Grid',
                  selected:
                      _showCompactInspector &&
                      _compactTab == _CompactInspectorTab.dimensions,
                  onTap: () => setState(() {
                    if (_showCompactInspector &&
                        _compactTab == _CompactInspectorTab.dimensions) {
                      _showCompactInspector = false;
                    } else {
                      _compactTab = _CompactInspectorTab.dimensions;
                      _showCompactInspector = true;
                    }
                  }),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _CompactTabButton(
                  tabKey: StudioPage.compactTabColorsKey,
                  icon: Icons.palette_outlined,
                  label: 'Floss & Yarn Colors',
                  selected:
                      _showCompactInspector &&
                      _compactTab == _CompactInspectorTab.colors,
                  onTap: () => setState(() {
                    if (_showCompactInspector &&
                        _compactTab == _CompactInspectorTab.colors) {
                      _showCompactInspector = false;
                    } else {
                      _compactTab = _CompactInspectorTab.colors;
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
                  minimumSize: const Size(34, 34),
                  padding: const EdgeInsets.all(4),
                ),
              ),
            ],
          ),
        ),
        if (_showCompactInspector)
          Expanded(
            flex: 2,
            child: Container(
              color: colorScheme.surface,
              child: _compactTab == _CompactInspectorTab.dimensions
                  ? DimensionsPanel(repository: widget.chartRepository)
                  : ColorPickerPanel(
                      paletteRepository: widget.paletteRepository,
                      usageProvider: widget.chartRepository,
                    ),
            ),
          ),
      ],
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
      color: selected
          ? colorScheme.primary
          : colorScheme.surfaceContainerLowest,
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
