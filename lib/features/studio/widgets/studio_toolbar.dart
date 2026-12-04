import 'package:material_ui/material_ui.dart';

import 'dart:typed_data';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive_layout.dart';
import '../../../core/utils/web_file_utils.dart';
import '../../../core/widgets/adaptive_dialog.dart';
import '../../../core/widgets/responsive_segmented_control.dart';
import '../../chart_canvas/models/chart_tool.dart';
import '../../chart_canvas/repositories/chart_canvas_repository.dart';
import '../../color_palette/repositories/color_palette_repository.dart';
import '../../import_export/repositories/chart_export_repository.dart';
import '../../import_export/repositories/chart_file_repository.dart';
import '../../import_export/widgets/export_chart_dialog.dart';
import '../../import_export/widgets/import_chart_dialog.dart';
import '../../random_pattern/repositories/random_pattern_repository.dart';
import '../../random_pattern/utils/image_pattern_converter.dart';
import '../../random_pattern/widgets/random_pattern_panel.dart';
import 'view_options_dialog.dart';

enum _OverflowMenuAction {
  generate,
  generateText,
  generatePhoto,
  clearGrid,
  importChart,
  exportChart,
  zoomOut,
  zoomReset,
  zoomFit,
  zoomIn,
  viewOptions,
}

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
    this.onReturnFocus,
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

  /// Callback invoked after pointer-driven toolbar interactions to restore
  /// workspace keyboard focus so Space-pan does not activate the last button.
  final VoidCallback? onReturnFocus;

  /// Whether to favor compact density on narrow/short viewports.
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
  static const Key viewOptionsKey = Key('toolbar_view_options');
  static const Key moreActionsKey = Key('toolbar_more_actions');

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

  void _restoreFocusIfPointer() {
    if (FocusManager.instance.highlightMode == FocusHighlightMode.touch) {
      widget.onReturnFocus?.call();
    }
  }

  void _fitToViewport() {
    if (widget.onFitToViewport != null) {
      widget.onFitToViewport!();
    } else {
      widget.chartRepository.fitToViewport(
        widget.chartRepository.viewportSize ?? const Size(720, 560),
      );
    }
  }

  String _tooltipWithShortcut(
    BuildContext context,
    String description,
    String shortcut,
  ) {
    if (ResponsiveLayout.isTouchPlatform()) {
      return description;
    }
    return '$description ($shortcut)';
  }

  Future<void> _openDialogAndRestoreFocus(Future<void> Function() open) async {
    final bool restoreTouchFocus =
        FocusManager.instance.highlightMode == FocusHighlightMode.touch;
    if (restoreTouchFocus) {
      widget.onReturnFocus?.call();
    }
    await open();
    if (restoreTouchFocus && mounted) {
      widget.onReturnFocus?.call();
    }
  }

  Future<void> _handleClearPressed(BuildContext context) async {
    final int paintedCount = widget.chartRepository.paintedCount;
    if (paintedCount <= 0) {
      return;
    }

    await _openDialogAndRestoreFocus(() async {
      final bool? confirmed = await showDialog<bool>(
        context: context,
        builder: (BuildContext dialogContext) {
          final ColorScheme dialogColors = Theme.of(dialogContext).colorScheme;
          final String boxWord = paintedCount == 1 ? 'box' : 'boxes';
          return AdaptiveDialog(
            title: 'Clear Chart Grid?',
            leadingIcon: Icons.delete_sweep_rounded,
            leadingIconColor: dialogColors.error,
            maxWidth: 420.0,
            body: Text(
              'This will remove $paintedCount painted $boxWord from the grid. '
              'You can still restore them with Undo.',
            ),
            secondaryAction: TextButton(
              key: StudioToolbar.clearDialogCancelKey,
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            primaryAction: FilledButton(
              key: StudioToolbar.clearDialogConfirmKey,
              style: FilledButton.styleFrom(
                backgroundColor: dialogColors.error,
                foregroundColor: dialogColors.onError,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Clear'),
            ),
          );
        },
      );

      if (confirmed == true) {
        widget.chartRepository.clearGrid();
      }
    });
  }

  void _handleOverflowAction(BuildContext context, _OverflowMenuAction action) {
    final ChartCanvasRepository chart = widget.chartRepository;
    switch (action) {
      case _OverflowMenuAction.generate:
        if (_lastHasBoxes) {
          _openDialogAndRestoreFocus(
            () => showRandomPatternDialog(
              context,
              patternRepository: widget.patternRepository,
              chartRepository: chart,
              paletteRepository: widget.paletteRepository,
              initialTextMode: false,
            ),
          );
        }
      case _OverflowMenuAction.generateText:
        if (_lastHasBoxes) {
          _openDialogAndRestoreFocus(
            () => showRandomPatternDialog(
              context,
              patternRepository: widget.patternRepository,
              chartRepository: chart,
              paletteRepository: widget.paletteRepository,
              initialTextMode: true,
            ),
          );
        }
      case _OverflowMenuAction.generatePhoto:
        if (_lastHasBoxes) {
          _openDialogAndRestoreFocus(() => _importPhotoPattern(chart));
        }
      case _OverflowMenuAction.clearGrid:
        if (_lastHasPaintedCells) {
          _handleClearPressed(context);
        }
      case _OverflowMenuAction.importChart:
        _openDialogAndRestoreFocus(
          () => showImportChartDialog(
            context,
            fileRepository: widget.fileRepository,
            chartRepository: chart,
          ),
        );
      case _OverflowMenuAction.exportChart:
        _openDialogAndRestoreFocus(
          () => showExportChartDialog(
            context,
            exportRepository: widget.exportRepository,
            chartRepository: chart,
            paletteRepository: widget.paletteRepository,
          ),
        );
      case _OverflowMenuAction.zoomOut:
        chart.zoomBy(1 / 1.25);
      case _OverflowMenuAction.zoomReset:
        chart.resetView();
      case _OverflowMenuAction.zoomFit:
        _fitToViewport();
      case _OverflowMenuAction.zoomIn:
        chart.zoomBy(1.25);
      case _OverflowMenuAction.viewOptions:
        _openDialogAndRestoreFocus(
          () => showViewOptionsDialog(context, chartRepository: chart),
        );
    }
    _restoreFocusIfPointer();
  }

  Widget _buildToolsGroup({
    required BuildContext context,
    required bool showLabels,
    required double targetSize,
  }) {
    final ChartCanvasRepository chart = widget.chartRepository;
    return _ToolbarGroup(
      children: <Widget>[
        for (final ChartTool tool in ChartTool.values)
          _ToolbarActionButton(
            key: StudioToolbar.toolKey(tool),
            icon: StudioToolbar._iconForTool(tool),
            label: showLabels ? tool.label : null,
            semanticLabel: tool.label,
            tooltip: _tooltipWithShortcut(context, tool.label, tool.shortcut),
            selected: chart.activeTool == tool,
            targetSize: targetSize,
            onPressed: () {
              chart.setTool(tool);
              _restoreFocusIfPointer();
            },
          ),
      ],
    );
  }

  Widget _buildUndoRedoButtons({
    required BuildContext context,
    required bool showLabels,
    required double targetSize,
  }) {
    final ChartCanvasRepository chart = widget.chartRepository;
    final String mod = ResponsiveLayout.primaryShortcutModifier();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _ToolbarActionButton(
          key: StudioToolbar.undoKey,
          icon: Icons.undo,
          label: showLabels ? 'Undo' : null,
          semanticLabel: 'Undo',
          tooltip: _tooltipWithShortcut(context, 'Undo', '$mod+Z'),
          targetSize: targetSize,
          onPressed: chart.canUndo
              ? () {
                  chart.undo();
                  _restoreFocusIfPointer();
                }
              : null,
        ),
        _ToolbarActionButton(
          key: StudioToolbar.redoKey,
          icon: Icons.redo,
          label: showLabels ? 'Redo' : null,
          semanticLabel: 'Redo',
          tooltip: _tooltipWithShortcut(context, 'Redo', '$mod+Shift+Z'),
          targetSize: targetSize,
          onPressed: chart.canRedo
              ? () {
                  chart.redo();
                  _restoreFocusIfPointer();
                }
              : null,
        ),
      ],
    );
  }

  Widget _buildGenerateButton({
    required BuildContext context,
    required bool showLabels,
    required double targetSize,
  }) {
    final ChartCanvasRepository chart = widget.chartRepository;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _ToolbarActionButton(
          icon: Icons.auto_awesome_rounded,
          label: showLabels ? 'Pattern' : null,
          semanticLabel: 'Generate Pattern',
          tooltip: _lastHasBoxes
              ? 'Generate Pattern'
              : 'Enter valid dimensions first',
          targetSize: targetSize,
          onPressed: _lastHasBoxes
              ? () => _openDialogAndRestoreFocus(
                  () => showRandomPatternDialog(
                    context,
                    patternRepository: widget.patternRepository,
                    chartRepository: chart,
                    paletteRepository: widget.paletteRepository,
                    initialTextMode: false,
                  ),
                )
              : null,
        ),
        const SizedBox(width: 4),
        _ToolbarActionButton(
          icon: Icons.text_fields_rounded,
          label: showLabels ? 'Text' : null,
          semanticLabel: 'Generate Text',
          tooltip: _lastHasBoxes
              ? 'Generate Text'
              : 'Enter valid dimensions first',
          targetSize: targetSize,
          onPressed: _lastHasBoxes
              ? () => _openDialogAndRestoreFocus(
                  () => showRandomPatternDialog(
                    context,
                    patternRepository: widget.patternRepository,
                    chartRepository: chart,
                    paletteRepository: widget.paletteRepository,
                    initialTextMode: true,
                  ),
                )
              : null,
        ),
        const SizedBox(width: 4),
        _ToolbarActionButton(
          icon: Icons.image_rounded,
          label: showLabels ? 'Photo' : null,
          semanticLabel: 'Pattern from Photo',
          tooltip: _lastHasBoxes
              ? 'Generate Pattern from Photo'
              : 'Enter valid dimensions first',
          targetSize: targetSize,
          onPressed: _lastHasBoxes
              ? () =>
                    _openDialogAndRestoreFocus(() => _importPhotoPattern(chart))
              : null,
        ),
      ],
    );
  }

  Future<void> _importPhotoPattern(ChartCanvasRepository chart) async {
    final ({String name, Uint8List bytes})? picked =
        await WebFileUtils.pickBinaryFile();
    if (picked == null || !mounted) return;

    int selectedColors = 2;
    final int? chosenColors = await showDialog<int>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialogState) {
            final bool useTouch = ResponsiveLayout.useCompactTouchTargets(
              context,
            );
            final double buttonHeight = ResponsiveLayout.interactiveTargetSize(
              context,
              desktopSize: 40.0,
            );
            return AdaptiveDialog(
              title: 'Photo Pattern Colors',
              leadingIcon: Icons.image_rounded,
              maxWidth: 420.0,
              body: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'Select maximum colors (2–10) for "${picked.name}":',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <int>[2, 3, 4, 5, 6, 7, 8, 9, 10]
                        .map((int count) {
                          return StyledChoiceChip(
                            label: '$count',
                            useTabular: true,
                            selected: selectedColors == count,
                            onSelected: () {
                              setDialogState(() => selectedColors = count);
                            },
                          );
                        })
                        .toList(growable: false),
                  ),
                ],
              ),
              secondaryAction: TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                style: TextButton.styleFrom(
                  minimumSize: Size(0, buttonHeight),
                  tapTargetSize: useTouch
                      ? MaterialTapTargetSize.padded
                      : MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('Cancel'),
              ),
              primaryAction: FilledButton(
                onPressed: () =>
                    Navigator.of(dialogContext).pop(selectedColors),
                style: FilledButton.styleFrom(
                  minimumSize: Size(0, buttonHeight),
                  tapTargetSize: useTouch
                      ? MaterialTapTargetSize.padded
                      : MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('Generate'),
              ),
            );
          },
        );
      },
    );

    if (chosenColors == null || !mounted) return;
    final List<Color?> cells = await ImagePatternConverter.convertToCells(
      bytes: picked.bytes,
      rows: chart.rows,
      columns: chart.columns,
      maxColors: chosenColors,
    );
    if (!mounted) return;
    chart.applyGeneratedCells(cells);
  }

  Widget _buildClearGridButton({
    required BuildContext context,
    required bool showLabels,
    required double targetSize,
  }) {
    return _ToolbarActionButton(
      key: StudioToolbar.clearGridKey,
      icon: Icons.delete_sweep,
      label: showLabels ? 'Clear Grid' : null,
      semanticLabel: 'Clear Grid',
      tooltip: _lastHasPaintedCells
          ? 'Clear all painted boxes'
          : 'Grid is already empty',
      destructive: true,
      targetSize: targetSize,
      onPressed: _lastHasPaintedCells
          ? () => _handleClearPressed(context)
          : null,
    );
  }

  Widget _buildImportExportGroup({
    required BuildContext context,
    required double targetSize,
  }) {
    final ChartCanvasRepository chart = widget.chartRepository;
    return _ToolbarGroup(
      children: <Widget>[
        _ToolbarActionButton(
          icon: Icons.file_upload_outlined,
          label: 'Import',
          semanticLabel: 'Import chart',
          tooltip: 'Import chart (${AppConstants.chartFileExtension})',
          targetSize: targetSize,
          onPressed: () => _openDialogAndRestoreFocus(
            () => showImportChartDialog(
              context,
              fileRepository: widget.fileRepository,
              chartRepository: chart,
            ),
          ),
        ),
        _ToolbarActionButton(
          icon: Icons.file_download_outlined,
          label: 'Export',
          semanticLabel: 'Export chart',
          tooltip: 'Export chart',
          targetSize: targetSize,
          onPressed: () => _openDialogAndRestoreFocus(
            () => showExportChartDialog(
              context,
              exportRepository: widget.exportRepository,
              chartRepository: chart,
              paletteRepository: widget.paletteRepository,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildZoomGroup({
    required BuildContext context,
    required double targetSize,
    required bool showStepButtons,
    required bool showFitButton,
    bool showFitLabel = true,
  }) {
    final ChartCanvasRepository chart = widget.chartRepository;
    return ListenableBuilder(
      listenable: chart.viewportNotifier,
      builder: (BuildContext context, _) {
        final int zoomPercent = (chart.zoom * 100).round();
        final bool canZoomOut = chart.canZoomOut;
        final bool canZoomIn = chart.canZoomIn;
        return _ToolbarGroup(
          children: <Widget>[
            if (showStepButtons)
              _ToolbarActionButton(
                key: StudioToolbar.zoomOutKey,
                icon: Icons.remove,
                semanticLabel: 'Zoom Out',
                tooltip: _tooltipWithShortcut(context, 'Zoom Out', '-'),
                targetSize: targetSize,
                onPressed: canZoomOut
                    ? () {
                        chart.zoomBy(1 / 1.25);
                        _restoreFocusIfPointer();
                      }
                    : null,
              ),
            _ZoomPercentButton(
              buttonKey: StudioToolbar.zoomPercentKey,
              zoomPercent: zoomPercent,
              targetSize: targetSize,
              onPressed: () {
                chart.resetView();
                _restoreFocusIfPointer();
              },
            ),
            if (showFitButton)
              _ToolbarActionButton(
                key: StudioToolbar.zoomFitKey,
                icon: Icons.fit_screen,
                label: showFitLabel ? 'Fit' : null,
                semanticLabel: 'Fit chart to viewport',
                tooltip: _tooltipWithShortcut(
                  context,
                  'Fit chart to viewport',
                  '0',
                ),
                targetSize: targetSize,
                onPressed: () {
                  _fitToViewport();
                  _restoreFocusIfPointer();
                },
              ),
            if (showStepButtons)
              _ToolbarActionButton(
                key: StudioToolbar.zoomInKey,
                icon: Icons.add,
                semanticLabel: 'Zoom In',
                tooltip: _tooltipWithShortcut(context, 'Zoom In', '+'),
                targetSize: targetSize,
                onPressed: canZoomIn
                    ? () {
                        chart.zoomBy(1.25);
                        _restoreFocusIfPointer();
                      }
                    : null,
              ),
          ],
        );
      },
    );
  }

  Widget _buildViewButton({
    required BuildContext context,
    required double targetSize,
    bool showLabel = true,
  }) {
    return _ToolbarGroup(
      children: <Widget>[
        _ToolbarActionButton(
          key: StudioToolbar.viewOptionsKey,
          icon: Icons.tune,
          label: showLabel ? 'View' : null,
          semanticLabel: 'View options',
          tooltip: 'Configure view options',
          targetSize: targetSize,
          onPressed: () => _openDialogAndRestoreFocus(
            () => showViewOptionsDialog(
              context,
              chartRepository: widget.chartRepository,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOverflowMenuButton({
    required BuildContext context,
    required double targetSize,
    required bool showLabel,
    required bool includeGenerateAndClear,
    required bool includeZoomStepsAndFit,
    required bool includeViewOptions,
  }) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final ChartCanvasRepository chart = widget.chartRepository;

    return _ToolbarGroup(
      children: <Widget>[
        PopupMenuButton<_OverflowMenuAction>(
          key: StudioToolbar.moreActionsKey,
          tooltip: 'More studio actions',
          position: PopupMenuPosition.under,
          onOpened: _restoreFocusIfPointer,
          onCanceled: _restoreFocusIfPointer,
          onSelected: (_OverflowMenuAction action) =>
              _handleOverflowAction(context, action),
          itemBuilder: (BuildContext menuContext) {
            final ThemeData menuTheme = Theme.of(menuContext);
            final ColorScheme menuColors = menuTheme.colorScheme;
            final List<PopupMenuEntry<_OverflowMenuAction>> entries =
                <PopupMenuEntry<_OverflowMenuAction>>[];

            if (includeGenerateAndClear) {
              entries.add(
                PopupMenuItem<_OverflowMenuAction>(
                  value: _OverflowMenuAction.generate,
                  enabled: _lastHasBoxes,
                  child: _OverflowMenuRow(
                    icon: Icons.auto_awesome_rounded,
                    label: 'Generate Pattern',
                    enabled: _lastHasBoxes,
                  ),
                ),
              );
              entries.add(
                PopupMenuItem<_OverflowMenuAction>(
                  value: _OverflowMenuAction.generateText,
                  enabled: _lastHasBoxes,
                  child: _OverflowMenuRow(
                    icon: Icons.text_fields_rounded,
                    label: 'Generate Text',
                    enabled: _lastHasBoxes,
                  ),
                ),
              );
              entries.add(
                PopupMenuItem<_OverflowMenuAction>(
                  value: _OverflowMenuAction.generatePhoto,
                  enabled: _lastHasBoxes,
                  child: _OverflowMenuRow(
                    icon: Icons.image_rounded,
                    label: 'Pattern from Photo',
                    enabled: _lastHasBoxes,
                  ),
                ),
              );
              entries.add(
                PopupMenuItem<_OverflowMenuAction>(
                  key: StudioToolbar.clearGridKey,
                  value: _OverflowMenuAction.clearGrid,
                  enabled: _lastHasPaintedCells,
                  child: _OverflowMenuRow(
                    icon: Icons.delete_sweep,
                    label: 'Clear Grid',
                    enabled: _lastHasPaintedCells,
                    color: _lastHasPaintedCells ? menuColors.error : null,
                  ),
                ),
              );
              entries.add(const PopupMenuDivider());
            }

            entries.add(
              const PopupMenuItem<_OverflowMenuAction>(
                value: _OverflowMenuAction.importChart,
                child: _OverflowMenuRow(
                  icon: Icons.file_upload_outlined,
                  label: 'Import Chart (${AppConstants.chartFileExtension})',
                ),
              ),
            );
            entries.add(
              const PopupMenuItem<_OverflowMenuAction>(
                value: _OverflowMenuAction.exportChart,
                child: _OverflowMenuRow(
                  icon: Icons.file_download_outlined,
                  label: 'Export Chart',
                ),
              ),
            );

            if (includeZoomStepsAndFit) {
              final bool canZoomOut = chart.canZoomOut;
              final bool canZoomIn = chart.canZoomIn;
              entries.add(const PopupMenuDivider());
              entries.add(
                PopupMenuItem<_OverflowMenuAction>(
                  value: _OverflowMenuAction.zoomIn,
                  enabled: canZoomIn,
                  child: _OverflowMenuRow(
                    icon: Icons.add,
                    label: 'Zoom In',
                    enabled: canZoomIn,
                  ),
                ),
              );
              entries.add(
                PopupMenuItem<_OverflowMenuAction>(
                  value: _OverflowMenuAction.zoomOut,
                  enabled: canZoomOut,
                  child: _OverflowMenuRow(
                    icon: Icons.remove,
                    label: 'Zoom Out',
                    enabled: canZoomOut,
                  ),
                ),
              );
              entries.add(
                const PopupMenuItem<_OverflowMenuAction>(
                  value: _OverflowMenuAction.zoomFit,
                  child: _OverflowMenuRow(
                    icon: Icons.fit_screen,
                    label: 'Fit to Viewport',
                  ),
                ),
              );
              entries.add(
                const PopupMenuItem<_OverflowMenuAction>(
                  value: _OverflowMenuAction.zoomReset,
                  child: _OverflowMenuRow(
                    icon: Icons.center_focus_strong_outlined,
                    label: 'Reset Zoom (100%)',
                  ),
                ),
              );
            }

            if (includeViewOptions) {
              entries.add(const PopupMenuDivider());
              entries.add(
                const PopupMenuItem<_OverflowMenuAction>(
                  key: StudioToolbar.viewOptionsKey,
                  value: _OverflowMenuAction.viewOptions,
                  child: _OverflowMenuRow(
                    icon: Icons.tune,
                    label: 'View Options',
                  ),
                ),
              );
            }

            return entries;
          },
          child: Container(
            constraints: BoxConstraints(
              minWidth: targetSize,
              minHeight: targetSize,
            ),
            padding: EdgeInsets.symmetric(horizontal: showLabel ? 10 : 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  Icons.more_horiz_rounded,
                  size: 18,
                  color: colorScheme.onSurface,
                ),
                if (showLabel) ...<Widget>[
                  const SizedBox(width: 5),
                  Text(
                    'More',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isEmbedded = widget.isEmbedded;
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool useTouch = ResponsiveLayout.useCompactTouchTargets(context);
    final double targetSize = ResponsiveLayout.interactiveTargetSize(
      context,
      desktopSize: 34.0,
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double rawWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final double horizontalPad = widget.isCompact ? 10.0 : 14.0;
        final double innerWidth = isEmbedded
            ? rawWidth
            : (rawWidth - horizontalPad * 2).clamp(0.0, rawWidth);
        final double textScale = MediaQuery.textScalerOf(context)
            .scale(1.0)
            .clamp(1.0, 2.0);
        final double effectiveWidth =
            innerWidth / (1.0 + (textScale - 1.0) * 0.65);

        final Widget content;

        final double tierAThreshold = useTouch ? 1410.0 : 1265.0;
        final double tierBThreshold = useTouch ? 950.0 : 880.0;
        final double tierCThreshold = useTouch ? 595.0 : 540.0;
        final double tierDThreshold = useTouch ? 415.0 : 380.0;

        if (effectiveWidth >= tierAThreshold) {
          // Tier A: Desktop / Wide — full single-row grouped toolbar.
          content = Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: isEmbedded ? WrapAlignment.end : WrapAlignment.start,
            children: <Widget>[
              _buildToolsGroup(
                context: context,
                showLabels: true,
                targetSize: targetSize,
              ),
              _ToolbarGroup(
                children: <Widget>[
                  _buildUndoRedoButtons(
                    context: context,
                    showLabels: true,
                    targetSize: targetSize,
                  ),
                  const _VerticalRule(),
                  _buildGenerateButton(
                    context: context,
                    showLabels: true,
                    targetSize: targetSize,
                  ),
                  _buildClearGridButton(
                    context: context,
                    showLabels: true,
                    targetSize: targetSize,
                  ),
                ],
              ),
              _buildImportExportGroup(context: context, targetSize: targetSize),
              _buildZoomGroup(
                context: context,
                targetSize: targetSize,
                showStepButtons: true,
                showFitButton: true,
              ),
              _buildViewButton(context: context, targetSize: targetSize),
            ],
          );
        } else if (effectiveWidth >= tierBThreshold) {
          // Tier B: Compact Desktop (e.g. 1024x768) & Large Tablet — single crisp row
          // without orphan View/More wrapping.
          final bool showToolLabels =
              effectiveWidth >= (useTouch ? 1180.0 : 980.0);
          final bool showClearLabel =
              effectiveWidth >= (useTouch ? 1230.0 : 1120.0);
          final bool showViewAndMoreLabels =
              effectiveWidth >= (useTouch ? 1140.0 : 1070.0);
          content = Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: isEmbedded ? WrapAlignment.end : WrapAlignment.start,
            children: <Widget>[
              _buildToolsGroup(
                context: context,
                showLabels: showToolLabels,
                targetSize: targetSize,
              ),
              _ToolbarGroup(
                children: <Widget>[
                  _buildUndoRedoButtons(
                    context: context,
                    showLabels: false,
                    targetSize: targetSize,
                  ),
                  const _VerticalRule(),
                  _buildGenerateButton(
                    context: context,
                    showLabels: true,
                    targetSize: targetSize,
                  ),
                  _buildClearGridButton(
                    context: context,
                    showLabels: showClearLabel,
                    targetSize: targetSize,
                  ),
                ],
              ),
              _buildZoomGroup(
                context: context,
                targetSize: targetSize,
                showStepButtons: true,
                showFitButton: true,
              ),
              _buildViewButton(
                context: context,
                targetSize: targetSize,
                showLabel: showViewAndMoreLabels,
              ),
              _buildOverflowMenuButton(
                context: context,
                targetSize: targetSize,
                showLabel: showViewAndMoreLabels,
                includeGenerateAndClear: false,
                includeZoomStepsAndFit: false,
                includeViewOptions: false,
              ),
            ],
          );
        } else if (effectiveWidth >= tierCThreshold) {
          // Tier C: Tablet (e.g. 768x1024) & Short Landscape (e.g. 667x375) —
          // 1 clean row with touch targets and More overflow menu.
          final bool showSeparateView =
              effectiveWidth >= (useTouch ? 710.0 : 660.0);
          content = Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.start,
            children: <Widget>[
              _buildToolsGroup(
                context: context,
                showLabels: false,
                targetSize: targetSize,
              ),
              _ToolbarGroup(
                children: <Widget>[
                  _buildUndoRedoButtons(
                    context: context,
                    showLabels: false,
                    targetSize: targetSize,
                  ),
                ],
              ),
              _buildZoomGroup(
                context: context,
                targetSize: targetSize,
                showStepButtons: true,
                showFitButton: true,
              ),
              if (showSeparateView)
                _buildViewButton(context: context, targetSize: targetSize),
              _buildOverflowMenuButton(
                context: context,
                targetSize: targetSize,
                showLabel: effectiveWidth >= (useTouch ? 655.0 : 610.0),
                includeGenerateAndClear: true,
                includeZoomStepsAndFit: false,
                includeViewOptions: !showSeparateView,
              ),
            ],
          );
        } else if (effectiveWidth >= tierDThreshold) {
          // Tier D: Expanded Mobile (e.g. 430x932) — single row with core tools,
          // Undo/Redo, Zoom %, and More menu.
          content = Wrap(
            spacing: 4,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: <Widget>[
              _buildToolsGroup(
                context: context,
                showLabels: false,
                targetSize: targetSize,
              ),
              _ToolbarGroup(
                children: <Widget>[
                  _buildUndoRedoButtons(
                    context: context,
                    showLabels: false,
                    targetSize: targetSize,
                  ),
                ],
              ),
              _buildZoomGroup(
                context: context,
                targetSize: targetSize,
                showStepButtons: false,
                showFitButton: false,
              ),
              _buildOverflowMenuButton(
                context: context,
                targetSize: targetSize,
                showLabel: false,
                includeGenerateAndClear: true,
                includeZoomStepsAndFit: true,
                includeViewOptions: true,
              ),
            ],
          );
        } else {
          // Tier E: Compact Mobile (e.g. 320x568, 390x844) — clean 2-row
          // zero-overflow layout exposing all tools, Undo/Redo, Zoom, and More.
          final bool compactZoomFitLabel =
              innerWidth >= 355.0 && textScale <= 1.2;
          content = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  _buildToolsGroup(
                    context: context,
                    showLabels: false,
                    targetSize: targetSize,
                  ),
                  _ToolbarGroup(
                    children: <Widget>[
                      _buildUndoRedoButtons(
                        context: context,
                        showLabels: false,
                        targetSize: targetSize,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  _buildZoomGroup(
                    context: context,
                    targetSize: targetSize,
                    showStepButtons: true,
                    showFitButton: true,
                    showFitLabel: compactZoomFitLabel,
                  ),
                  _buildOverflowMenuButton(
                    context: context,
                    targetSize: targetSize,
                    showLabel: innerWidth >= 310.0 && textScale <= 1.25,
                    includeGenerateAndClear: true,
                    includeZoomStepsAndFit: false,
                    includeViewOptions: true,
                  ),
                ],
              ),
            ],
          );
        }

        if (isEmbedded) {
          return content;
        }

        return Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPad,
            vertical: widget.isCompact ? 6 : 7,
          ),
          decoration: BoxDecoration(
            color: colorScheme.surface,
            border: Border(bottom: BorderSide(color: colorScheme.outline)),
          ),
          child: content,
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

class _ToolbarActionButton extends StatefulWidget {
  const _ToolbarActionButton({
    super.key,
    required this.icon,
    this.label,
    required this.semanticLabel,
    required this.tooltip,
    required this.onPressed,
    required this.targetSize,
    this.selected = false,
    this.destructive = false,
  });

  final IconData icon;
  final String? label;
  final String semanticLabel;
  final String tooltip;
  final VoidCallback? onPressed;
  final double targetSize;
  final bool selected;
  final bool destructive;

  @override
  State<_ToolbarActionButton> createState() => _ToolbarActionButtonState();
}

class _ToolbarActionButtonState extends State<_ToolbarActionButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool enabled = widget.onPressed != null;
    final bool hasLabel = widget.label != null && widget.label!.isNotEmpty;

    final Color backgroundColor = widget.selected
        ? colorScheme.primary
        : Colors.transparent;
    final Color foregroundColor;
    if (!enabled) {
      foregroundColor = colorScheme.onSurfaceVariant.withValues(alpha: 0.45);
    } else if (widget.selected) {
      foregroundColor = colorScheme.onPrimary;
    } else if (widget.destructive) {
      foregroundColor = colorScheme.error;
    } else {
      foregroundColor = colorScheme.onSurface;
    }

    final BorderSide focusSide = _focused
        ? BorderSide(
            color: widget.selected
                ? colorScheme.onPrimary
                : colorScheme.primary,
            width: 1.8,
          )
        : BorderSide.none;

    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      selected: widget.selected,
      label: widget.semanticLabel,
      onTap: enabled ? widget.onPressed : null,
      child: Tooltip(
        message: widget.tooltip,
        excludeFromSemantics: true,
        child: Material(
          color: backgroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(7),
            side: focusSide,
          ),
          child: InkWell(
            onTap: widget.onPressed,
            excludeFromSemantics: true,
            onFocusChange: (bool focused) {
              if (_focused != focused) {
                setState(() => _focused = focused);
              }
            },
            borderRadius: BorderRadius.circular(7),
            focusColor: colorScheme.primary.withValues(alpha: 0.14),
            hoverColor: widget.selected
                ? colorScheme.onPrimary.withValues(alpha: 0.08)
                : colorScheme.onSurface.withValues(alpha: 0.06),
            child: ExcludeSemantics(
              child: Container(
                constraints: BoxConstraints(
                  minWidth: widget.targetSize,
                  minHeight: widget.targetSize,
                ),
                padding: EdgeInsets.symmetric(
                  horizontal: hasLabel ? 8 : 7,
                  vertical: 4,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(
                      widget.icon,
                      size: hasLabel ? 16 : 18,
                      color: foregroundColor,
                    ),
                    if (hasLabel) ...<Widget>[
                      const SizedBox(width: 5),
                      Text(
                        widget.label!,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: foregroundColor,
                        ),
                      ),
                    ],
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

class _ZoomPercentButton extends StatefulWidget {
  const _ZoomPercentButton({
    required this.buttonKey,
    required this.zoomPercent,
    required this.targetSize,
    required this.onPressed,
  });

  final Key buttonKey;
  final int zoomPercent;
  final double targetSize;
  final VoidCallback onPressed;

  @override
  State<_ZoomPercentButton> createState() => _ZoomPercentButtonState();
}

class _ZoomPercentButtonState extends State<_ZoomPercentButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      button: true,
      enabled: true,
      label: 'Zoom ${widget.zoomPercent} percent, reset to 100%',
      onTap: widget.onPressed,
      child: Tooltip(
        message: 'Reset zoom to 100% (centered)',
        excludeFromSemantics: true,
        child: Material(
          color: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
            side: _focused
                ? BorderSide(color: colorScheme.primary, width: 1.8)
                : BorderSide.none,
          ),
          child: InkWell(
            key: widget.buttonKey,
            onTap: widget.onPressed,
            excludeFromSemantics: true,
            onFocusChange: (bool focused) {
              if (_focused != focused) {
                setState(() => _focused = focused);
              }
            },
            borderRadius: BorderRadius.circular(6),
            focusColor: colorScheme.primary.withValues(alpha: 0.14),
            child: ExcludeSemantics(
              child: Container(
                constraints: BoxConstraints(
                  minWidth: 48,
                  minHeight: widget.targetSize,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                child: Center(
                  widthFactor: 1.0,
                  heightFactor: 1.0,
                  child: Text(
                    '${widget.zoomPercent}%',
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
    );
  }
}

class _OverflowMenuRow extends StatelessWidget {
  const _OverflowMenuRow({
    required this.icon,
    required this.label,
    this.enabled = true,
    this.color,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color fg =
        color ??
        (enabled
            ? colorScheme.onSurface
            : colorScheme.onSurfaceVariant.withValues(alpha: 0.45));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 18, color: fg),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: fg,
            ),
          ),
        ),
      ],
    );
  }
}
