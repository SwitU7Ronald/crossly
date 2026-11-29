import 'package:material_ui/material_ui.dart';

import '../controllers/chart_controller.dart';
import '../models/chart_models.dart';
import '../theme/app_theme.dart';
import 'import_export_dialogs.dart';
import 'random_pattern_panel.dart';

/// Top studio action bar containing drawing tools, undo/redo, clear grid,
/// and canvas zoom controls.
class StudioToolbar extends StatelessWidget {
  const StudioToolbar({
    super.key,
    required this.controller,
    this.onFitToViewport,
  });

  /// Central chart state controller.
  final ChartController controller;

  /// Callback invoked when the user clicks `Fit` to center the chart in the viewport.
  final VoidCallback? onFitToViewport;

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

  void _showRandomPatternDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        final ColorScheme colorScheme = Theme.of(dialogContext).colorScheme;
        return Dialog(
          backgroundColor: colorScheme.surface,
          clipBehavior: Clip.antiAlias,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 20,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: colorScheme.outline),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480, maxHeight: 760),
            child: RandomPatternPanel(
              controller: controller,
              onClose: () => Navigator.of(dialogContext).pop(),
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleClearPressed(BuildContext context) async {
    final int paintedCount = controller.paintedCount;
    if (paintedCount <= 0) {
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        final String boxWord = paintedCount == 1 ? 'box' : 'boxes';
        return AlertDialog(
          title: const Text('Clear Chart Grid?'),
          content: Text(
            'This will remove $paintedCount painted $boxWord from the grid. '
            'You can still restore them with Undo.',
          ),
          actions: <Widget>[
            TextButton(
              key: clearDialogCancelKey,
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: clearDialogConfirmKey,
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
      controller.clearGrid();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? _) {
        final bool hasPaintedCells = controller.paintedCount > 0;

        final ColorScheme colorScheme = Theme.of(context).colorScheme;
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: colorScheme.surface,
            border: Border(bottom: BorderSide(color: colorScheme.outline)),
          ),
          child: Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: <Widget>[
              // Tool selector group
              _ToolbarGroup(
                children: <Widget>[
                  for (final ChartTool tool in ChartTool.values)
                    _ToolButton(
                      key: toolKey(tool),
                      icon: _iconForTool(tool),
                      label: tool.label,
                      tooltip: '${tool.label} (${tool.shortcut})',
                      selected: controller.activeTool == tool,
                      onPressed: () => controller.setTool(tool),
                    ),
                ],
              ),
              // History & Clear group
              _ToolbarGroup(
                children: <Widget>[
                  _ActionButton(
                    key: undoKey,
                    icon: Icons.undo,
                    label: 'Undo',
                    tooltip: 'Undo (Ctrl/Cmd+Z)',
                    onPressed: controller.canUndo ? controller.undo : null,
                  ),
                  _ActionButton(
                    key: redoKey,
                    icon: Icons.redo,
                    label: 'Redo',
                    tooltip: 'Redo (Ctrl/Cmd+Shift+Z)',
                    onPressed: controller.canRedo ? controller.redo : null,
                  ),
                  const _VerticalRule(),
                  _ActionButton(
                    icon: Icons.auto_awesome_rounded,
                    label: 'Random',
                    tooltip: controller.totalBoxes > 0
                        ? 'Open Random Pattern Generator'
                        : 'Enter valid dimensions first',
                    onPressed: controller.totalBoxes > 0
                        ? () => _showRandomPatternDialog(context)
                        : null,
                  ),
                  _ActionButton(
                    key: clearGridKey,
                    icon: Icons.delete_sweep,
                    label: 'Clear Grid',
                    tooltip: hasPaintedCells
                        ? 'Clear all painted boxes'
                        : 'Grid is already empty',
                    destructive: true,
                    onPressed: hasPaintedCells
                        ? () => _handleClearPressed(context)
                        : null,
                  ),
                ],
              ),
              // File Import & Export group
              _ToolbarGroup(
                children: <Widget>[
                  _ActionButton(
                    icon: Icons.file_upload_outlined,
                    label: 'Import',
                    tooltip: 'Import chart (.sws.json)',
                    onPressed: () => showImportChartDialog(context, controller),
                  ),
                  _ActionButton(
                    icon: Icons.file_download_outlined,
                    label: 'Export',
                    tooltip: 'Export chart',
                    onPressed: () => showExportChartDialog(context, controller),
                  ),
                ],
              ),
              // Zoom controls group
              ListenableBuilder(
                listenable: controller.viewportNotifier,
                builder: (BuildContext context, _) {
                  final int zoomPercent = (controller.zoom * 100).round();
                  final bool canZoomOut =
                      controller.zoom > ChartController.minZoom + 1e-4;
                  final bool canZoomIn =
                      controller.zoom < ChartController.maxZoom - 1e-4;
                  return _ToolbarGroup(
                    children: <Widget>[
                      _IconOnlyButton(
                        key: zoomOutKey,
                        icon: Icons.remove,
                        semanticLabel: 'Zoom Out',
                        tooltip: 'Zoom Out (-)',
                        onPressed: canZoomOut
                            ? () => controller.zoomBy(1 / 1.25)
                            : null,
                      ),
                      Tooltip(
                        message: 'Reset zoom to 100% (centered)',
                        child: Semantics(
                          button: true,
                          label: 'Zoom $zoomPercent percent, reset to 100%',
                          child: InkWell(
                            key: zoomPercentKey,
                            onTap: controller.resetView,
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              constraints: const BoxConstraints(minWidth: 58),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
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
                      _ActionButton(
                        key: zoomFitKey,
                        icon: Icons.fit_screen,
                        label: 'Fit',
                        tooltip: 'Fit chart to viewport (0)',
                        onPressed:
                            onFitToViewport ??
                            () => controller.fitToViewport(
                              controller.viewportSize ?? const Size(720, 560),
                            ),
                      ),
                      _IconOnlyButton(
                        key: zoomInKey,
                        icon: Icons.add,
                        semanticLabel: 'Zoom In',
                        tooltip: 'Zoom In (+)',
                        onPressed: canZoomIn
                            ? () => controller.zoomBy(1.25)
                            : null,
                      ),
                    ],
                  );
                },
              ),
              // View options group
              _ToolbarGroup(
                children: <Widget>[
                  Tooltip(
                    message: 'Configure view options',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _showViewOptionsDialog(context),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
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
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showViewOptionsDialog(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return _ViewOptionsDialog(controller: controller);
      },
    );
  }
}

class _ViewOptionsDialog extends StatelessWidget {
  const _ViewOptionsDialog({required this.controller});

  final ChartController controller;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, _) {
        return AlertDialog(
          title: const Text('View Options'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Grid Numbers & Borders',
                  style: theme.textTheme.labelMedium,
                ),
                const SizedBox(height: 6),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Major Numbers (Every 5)'),
                  value: controller.showMajorNumbers,
                  onChanged: (_) => controller.toggleMajorNumbers(),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Box Numbers (Every 1)'),
                  value: controller.showSingleNumbers,
                  onChanged: (_) => controller.toggleSingleNumbers(),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Box Borders'),
                  value: controller.showGridBorders,
                  onChanged: (_) => controller.toggleGridBorders(),
                ),
                const Divider(height: 24),
                Text(
                  'Major Counting Lines',
                  style: theme.textTheme.labelMedium,
                ),
                const SizedBox(height: 8),
                SegmentedButton<MajorGridInterval>(
                  showSelectedIcon: false,
                  segments: MajorGridInterval.values
                      .map((MajorGridInterval interval) {
                        return ButtonSegment<MajorGridInterval>(
                          value: interval,
                          label: Text(interval.label),
                        );
                      })
                      .toList(growable: false),
                  selected: <MajorGridInterval>{controller.majorGridInterval},
                  onSelectionChanged: (Set<MajorGridInterval> selection) {
                    if (selection.isEmpty) {
                      return;
                    }
                    controller.setMajorGridInterval(selection.first);
                  },
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: controller.resetViewOptions,
              child: const Text('Reset'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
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
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final bool selected;
  final VoidCallback onPressed;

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
        child: Ink(
          decoration: BoxDecoration(
            color: selected ? colorScheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
          ),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(7),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool destructive;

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
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(7),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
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
  });

  final IconData icon;
  final String semanticLabel;
  final String tooltip;
  final VoidCallback? onPressed;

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
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(7),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(icon, size: 17, color: foreground),
          ),
        ),
      ),
    );
  }
}
