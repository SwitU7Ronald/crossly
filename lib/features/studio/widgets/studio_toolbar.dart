import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive_layout.dart';
import '../../chart_canvas/models/chart_tool.dart';
import '../../chart_canvas/repositories/chart_canvas_repository.dart';
import '../../color_palette/repositories/color_palette_repository.dart';
import '../../import_export/repositories/chart_export_repository.dart';
import '../../import_export/repositories/chart_file_repository.dart';
import '../../import_export/widgets/export_chart_dialog.dart';
import '../../import_export/widgets/import_chart_dialog.dart';
import '../../random_pattern/repositories/random_pattern_repository.dart';
import '../../random_pattern/widgets/random_pattern_panel.dart';
import 'view_options_dialog.dart';

/// Top studio action bar containing drawing tools, undo/redo, pattern generator,
/// clear grid, import/export, zoom controls, and view options.
class StudioToolbar extends StatefulWidget {
  const StudioToolbar({
    super.key,
    required this.chartRepository,
    required this.paletteRepository,
    required this.patternRepository,
    required this.exportRepository,
    required this.fileRepository,
    this.onFitToViewport,
    this.isCompact = false,
    this.isEmbedded = false,
  });

  final ChartCanvasRepository chartRepository;
  final ColorPaletteRepository paletteRepository;
  final RandomPatternRepository patternRepository;
  final ChartExportRepository exportRepository;
  final ChartFileRepository fileRepository;

  /// Callback invoked when the user clicks `Fit` to center the chart in the viewport.
  final VoidCallback? onFitToViewport;

  /// Whether to render as a single horizontally scrollable row for narrow/short viewports.
  final bool isCompact;

  /// Whether the toolbar is rendered inline inside [StudioHeader] (suppressing
  /// duplicate outer container border & padding).
  final bool isEmbedded;

  static const Key undoKey = Key('toolbar_undo');
  static const Key redoKey = Key('toolbar_redo');
  static const Key clearGridKey = Key('toolbar_clear_grid');
  static const Key clearDialogCancelKey = Key('clear_dialog_cancel');
  static const Key clearDialogConfirmKey = Key('clear_dialog_confirm');
  static const Key zoomOutKey = Key('toolbar_zoom_out');
  static const Key zoomPercentKey = Key('toolbar_zoom_percent');
  static const Key zoomFitKey = Key('toolbar_zoom_fit');
  static const Key zoomInKey = Key('toolbar_zoom_in');

  static Key toolKey(ChartTool tool) => ValueKey<String>('tool_${tool.name}');

  static IconData _iconForTool(ChartTool tool) {
    return switch (tool) {
      ChartTool.paint => Icons.brush,
      ChartTool.erase => Icons.auto_fix_normal,
      ChartTool.fill => Icons.format_color_fill,
      ChartTool.pan => Icons.pan_tool,
    };
  }

  @override
  State<StudioToolbar> createState() => _StudioToolbarState();
}

class _StudioToolbarState extends State<StudioToolbar> {
  late ChartTool _lastTool;
  late bool _lastCanUndo;
  late bool _lastCanRedo;
  late bool _lastHasPaintedCells;
  late bool _lastHasBoxes;

  @override
  void initState() {
    super.initState();
    _snapshotState();
    widget.chartRepository.addListener(_handleChartChanged);
  }

  @override
  void didUpdateWidget(covariant StudioToolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.chartRepository != oldWidget.chartRepository) {
      oldWidget.chartRepository.removeListener(_handleChartChanged);
      widget.chartRepository.addListener(_handleChartChanged);
      _snapshotState();
    }
  }

  @override
  void dispose() {
    widget.chartRepository.removeListener(_handleChartChanged);
    super.dispose();
  }

  void _snapshotState() {
    final ChartCanvasRepository chart = widget.chartRepository;
    _lastTool = chart.activeTool;
    _lastCanUndo = chart.canUndo;
    _lastCanRedo = chart.canRedo;
    _lastHasPaintedCells = chart.paintedCount > 0;
    _lastHasBoxes = chart.totalBoxes > 0;
  }

  void _handleChartChanged() {
    final ChartCanvasRepository chart = widget.chartRepository;
    final bool hasPaintedCells = chart.paintedCount > 0;
    final bool hasBoxes = chart.totalBoxes > 0;
    if (chart.activeTool == _lastTool &&
        chart.canUndo == _lastCanUndo &&
        chart.canRedo == _lastCanRedo &&
        hasPaintedCells == _lastHasPaintedCells &&
        hasBoxes == _lastHasBoxes) {
      return;
    }
    _snapshotState();
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _handleClearPressed(BuildContext context) async {
    final int paintedCount = widget.chartRepository.paintedCount;
    if (paintedCount <= 0) {
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        final String boxWord = paintedCount == 1 ? 'box' : 'boxes';
        return AlertDialog(
          insetPadding: ResponsiveLayout.dialogInsetPadding(context),
          title: const Text('Clear Chart Grid?'),
          content: Text(
            'This will remove $paintedCount painted $boxWord from the grid. '
            'You can still restore them with Undo.',
          ),
          actions: <Widget>[
            TextButton(
              key: StudioToolbar.clearDialogCancelKey,
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: StudioToolbar.clearDialogConfirmKey,
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(dialogContext).colorScheme.error,
                foregroundColor: Theme.of(dialogContext).colorScheme.onError,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Clear'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      widget.chartRepository.clearGrid();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ChartCanvasRepository chartRepository = widget.chartRepository;
    final bool hasPaintedCells = _lastHasPaintedCells;
    final bool isCompact = widget.isCompact;
    final bool isEmbedded = widget.isEmbedded;
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    final List<Widget> groups = <Widget>[
      _ToolbarGroup(
        children: <Widget>[
          for (final ChartTool tool in ChartTool.values)
            _ToolButton(
              key: StudioToolbar.toolKey(tool),
              icon: StudioToolbar._iconForTool(tool),
              label: tool.label,
              tooltip: '${tool.label} (${tool.shortcut})',
              selected: chartRepository.activeTool == tool,
              compact: isCompact,
              onPressed: () => chartRepository.setTool(tool),
            ),
        ],
      ),
      _ToolbarGroup(
        children: <Widget>[
          _ActionButton(
            key: StudioToolbar.undoKey,
            icon: Icons.undo,
            label: 'Undo',
            tooltip: 'Undo (Ctrl/Cmd+Z)',
            compact: isCompact,
            onPressed: chartRepository.canUndo ? chartRepository.undo : null,
          ),
          _ActionButton(
            key: StudioToolbar.redoKey,
            icon: Icons.redo,
            label: 'Redo',
            tooltip: 'Redo (Ctrl/Cmd+Shift+Z)',
            compact: isCompact,
            onPressed: chartRepository.canRedo ? chartRepository.redo : null,
          ),
          const _VerticalRule(),
          _ActionButton(
            icon: Icons.auto_awesome_rounded,
            label: 'Random',
            tooltip: _lastHasBoxes
                ? 'Open Random Pattern Generator'
                : 'Enter valid dimensions first',
            compact: isCompact,
            onPressed: _lastHasBoxes
                ? () => showRandomPatternDialog(
                    context,
                    patternRepository: widget.patternRepository,
                    chartRepository: chartRepository,
                    paletteRepository: widget.paletteRepository,
                  )
                : null,
          ),
          _ActionButton(
            key: StudioToolbar.clearGridKey,
            icon: Icons.delete_sweep,
            label: 'Clear Grid',
            tooltip: hasPaintedCells
                ? 'Clear all painted boxes'
                : 'Grid is already empty',
            destructive: true,
            compact: isCompact,
            onPressed: hasPaintedCells
                ? () => _handleClearPressed(context)
                : null,
          ),
        ],
      ),
      _ToolbarGroup(
        children: <Widget>[
          _ActionButton(
            icon: Icons.file_upload_outlined,
            label: 'Import',
            tooltip: 'Import chart (.sws.json)',
            compact: isCompact,
            onPressed: () => showImportChartDialog(
              context,
              fileRepository: widget.fileRepository,
              chartRepository: chartRepository,
            ),
          ),
          _ActionButton(
            icon: Icons.file_download_outlined,
            label: 'Export',
            tooltip: 'Export chart',
            compact: isCompact,
            onPressed: () => showExportChartDialog(
              context,
              exportRepository: widget.exportRepository,
              chartRepository: chartRepository,
              paletteRepository: widget.paletteRepository,
            ),
          ),
        ],
      ),
      ListenableBuilder(
        listenable: chartRepository.viewportNotifier,
        builder: (BuildContext context, _) {
          final int zoomPercent = (chartRepository.zoom * 100).round();
          final bool canZoomOut =
              chartRepository.zoom > ChartCanvasRepository.minZoom + 1e-4;
          final bool canZoomIn =
              chartRepository.zoom < ChartCanvasRepository.maxZoom - 1e-4;
          return _ToolbarGroup(
            children: <Widget>[
              _IconOnlyButton(
                key: StudioToolbar.zoomOutKey,
                icon: Icons.remove,
                semanticLabel: 'Zoom Out',
                tooltip: 'Zoom Out (-)',
                compact: isCompact,
                onPressed: canZoomOut
                    ? () => chartRepository.zoomBy(1 / 1.25)
                    : null,
              ),
              Tooltip(
                message: 'Reset zoom to 100% (centered)',
                child: Semantics(
                  button: true,
                  label: 'Zoom $zoomPercent percent, reset to 100%',
                  child: ExcludeSemantics(
                    child: InkWell(
                      key: StudioToolbar.zoomPercentKey,
                      onTap: chartRepository.resetView,
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        constraints: BoxConstraints(
                          minWidth: 58,
                          minHeight: isCompact ? 40 : 32,
                        ),
                        padding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: isCompact ? 8 : 6,
                        ),
                        child: Center(
                          widthFactor: 1.0,
                          heightFactor: 1.0,
                          child: Text(
                            '$zoomPercent%',
                            textAlign: TextAlign.center,
                            style: AppTheme.tabularStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              _ActionButton(
                key: StudioToolbar.zoomFitKey,
                icon: Icons.fit_screen,
                label: 'Fit',
                tooltip: 'Fit chart to viewport (0)',
                compact: isCompact,
                onPressed:
                    widget.onFitToViewport ??
                    () => chartRepository.fitToViewport(
                      chartRepository.viewportSize ?? const Size(720, 560),
                    ),
              ),
              _IconOnlyButton(
                key: StudioToolbar.zoomInKey,
                icon: Icons.add,
                semanticLabel: 'Zoom In',
                tooltip: 'Zoom In (+)',
                compact: isCompact,
                onPressed: canZoomIn
                    ? () => chartRepository.zoomBy(1.25)
                    : null,
              ),
            ],
          );
        },
      ),
      _ToolbarGroup(
        children: <Widget>[
          Tooltip(
            message: 'Configure view options',
            child: Semantics(
              button: true,
              label: 'View options',
              child: ExcludeSemantics(
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => showViewOptionsDialog(
                    context,
                    chartRepository: chartRepository,
                  ),
                  child: Container(
                    constraints: BoxConstraints(minHeight: isCompact ? 40 : 32),
                    padding: EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: isCompact ? 8 : 5,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.tune,
                          size: 16,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'View',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ];

    final Widget content = isCompact
        ? ScrollConfiguration(
            behavior: const HorizontalStripScrollBehavior(),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  for (int i = 0; i < groups.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: 8),
                    groups[i],
                  ],
                ],
              ),
            ),
          )
        : Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: isEmbedded ? WrapAlignment.end : WrapAlignment.start,
            children: groups,
          );

    if (isEmbedded) {
      return content;
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 10 : 14,
        vertical: isCompact ? 6 : 7,
      ),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(bottom: BorderSide(color: colorScheme.outline)),
      ),
      child: content,
    );
  }
}

class _ToolbarGroup extends StatelessWidget {
  const _ToolbarGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: colorScheme.outline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Wrap(
          spacing: 2,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: children,
        ),
      ),
    );
  }
}

class _VerticalRule extends StatelessWidget {
  const _VerticalRule();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 20,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      color: Theme.of(context).colorScheme.outline,
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    super.key,
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.selected,
    required this.onPressed,
    this.compact = false,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final bool selected;
  final VoidCallback onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color foreground = selected
        ? colorScheme.onPrimary
        : colorScheme.onSurface;

    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: ExcludeSemantics(
          child: Ink(
            decoration: BoxDecoration(
              color: selected ? colorScheme.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(7),
            ),
            child: InkWell(
              onTap: onPressed,
              borderRadius: BorderRadius.circular(7),
              child: Container(
                constraints: BoxConstraints(minHeight: compact ? 40 : 32),
                padding: EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: compact ? 8 : 6,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(icon, size: 16, color: foreground),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: foreground,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onPressed,
    this.destructive = false,
    this.compact = false,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool destructive;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool enabled = onPressed != null;
    final Color foreground = !enabled
        ? colorScheme.onSurfaceVariant.withValues(alpha: 0.45)
        : (destructive ? colorScheme.error : colorScheme.onSurface);

    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: label,
        child: ExcludeSemantics(
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(7),
            child: Container(
              constraints: BoxConstraints(minHeight: compact ? 40 : 32),
              padding: EdgeInsets.symmetric(
                horizontal: 9,
                vertical: compact ? 8 : 6,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(icon, size: 16, color: foreground),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: foreground,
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

class _IconOnlyButton extends StatelessWidget {
  const _IconOnlyButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.tooltip,
    required this.onPressed,
    this.compact = false,
  });

  final IconData icon;
  final String semanticLabel;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool enabled = onPressed != null;
    final Color foreground = enabled
        ? colorScheme.onSurface
        : colorScheme.onSurfaceVariant.withValues(alpha: 0.45);

    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: semanticLabel,
        child: ExcludeSemantics(
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(7),
            child: Container(
              constraints: BoxConstraints(
                minWidth: compact ? 40 : 32,
                minHeight: compact ? 40 : 32,
              ),
              padding: EdgeInsets.all(compact ? 8 : 6),
              child: Icon(icon, size: 17, color: foreground),
            ),
          ),
        ),
      ),
    );
  }
}
