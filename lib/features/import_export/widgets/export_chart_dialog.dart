import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/input_formatters.dart';
import '../../../core/utils/measurement_utils.dart';
import '../../../core/utils/responsive_layout.dart';
import '../../../core/widgets/adaptive_dialog.dart';
import '../../../core/widgets/dialog_error_banner.dart';
import '../../chart_canvas/models/chart_view_settings.dart';
import '../../chart_canvas/repositories/chart_canvas_repository.dart';
import '../../color_palette/repositories/color_palette_repository.dart';
import '../models/export_format.dart';
import '../models/export_settings.dart';
import '../repositories/chart_export_repository.dart';

/// Opens the Export Chart dialog with file name and format selection.
Future<void> showExportChartDialog(
  BuildContext context, {
  required ChartExportRepository exportRepository,
  required ChartCanvasRepository chartRepository,
  required ColorPaletteRepository paletteRepository,
}) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) {
      return _ExportChartDialog(
        exportRepository: exportRepository,
        chartRepository: chartRepository,
        paletteRepository: paletteRepository,
      );
    },
  );
}

class _ExportChartDialog extends StatefulWidget {
  const _ExportChartDialog({
    required this.exportRepository,
    required this.chartRepository,
    required this.paletteRepository,
  });

  final ChartExportRepository exportRepository;
  final ChartCanvasRepository chartRepository;
  final ColorPaletteRepository paletteRepository;

  @override
  State<_ExportChartDialog> createState() => _ExportChartDialogState();
}

class _ExportChartDialogState extends State<_ExportChartDialog> {
  late final TextEditingController _fileNameController;
  late final FocusNode _fileNameFocusNode;
  final ExportSettings _settings = const ExportSettings();
  bool _isExporting = false;
  String? _exportError;

  @override
  void initState() {
    super.initState();
    _fileNameFocusNode = FocusNode();
    _fileNameController = TextEditingController(
      text: widget.exportRepository.exportFileName,
    )..addListener(_onFileNameChanged);
  }

  void _onFileNameChanged() {
    final String text = _fileNameController.text;
    if (_validateFileName(text) == null) {
      widget.exportRepository.setExportFileName(text);
    }
  }

  @override
  void dispose() {
    _fileNameFocusNode.dispose();
    _fileNameController
      ..removeListener(_onFileNameChanged)
      ..dispose();
    super.dispose();
  }

  void _resetOptions() {
    _fileNameFocusNode.unfocus();
    widget.exportRepository.resetExportOptions();
    _fileNameController.text = widget.exportRepository.exportFileName;
    setState(() {
      _exportError = null;
    });
  }

  Future<void> _handleExport() async {
    if (_isExporting) return;
    _fileNameFocusNode.unfocus();
    setState(() {
      _isExporting = true;
      _exportError = null;
    });
    // Allow one frame for the busy spinner to render before export work runs.
    await Future<void>.delayed(const Duration(milliseconds: 16));
    if (!mounted) return;

    final ExportSettings effectiveSettings = _settings.copyWith(
      fileName: _fileNameController.text,
    );
    final ExportFormat selectedFormat = widget.exportRepository.exportFormat;

    try {
      await widget.exportRepository.exportChart(
        chart: widget.chartRepository,
        palette: widget.paletteRepository,
        format: selectedFormat,
        settings: effectiveSettings,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Exported as ${selectedFormat.extension}'),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _exportError = 'Failed to export chart: $e';
      });
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  String? _validateFileName(String raw) {
    return MeasurementUtils.validateFileName(raw);
  }

  Widget _buildViewSettingsSummary(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final CrosslyThemeExtension tokens = AppTheme.tokensOf(context);
    final ChartViewSettings view = widget.chartRepository.viewSettings;

    final List<String> items = <String>[
      'Ruler numbers: ${view.rulerNumbersLabel}',
      'Box borders: ${view.showGridBorders ? 'On' : 'Off'}',
      'Major lines: ${view.majorGridInterval.label}',
      'Run counts: ${view.cellCountMode.label}',
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: tokens.panelCardFill,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tokens.panelCardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.tune_rounded, size: 15, color: colorScheme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Exports with Current View Settings',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            items.join(' • '),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool useTouch = ResponsiveLayout.useCompactTouchTargets(context);
    final double buttonHeight = ResponsiveLayout.interactiveTargetSize(
      context,
      desktopSize: 40.0,
    );
    final ExportFormat activeFormat = widget.exportRepository.exportFormat;
    final String? fileNameError = _validateFileName(_fileNameController.text);
    final bool canExport = !_isExporting && fileNameError == null;

    final Widget exportButton = ExcludeFocus(
      excluding: _isExporting,
      child: IgnorePointer(
        ignoring: _isExporting,
        child: Semantics(
          enabled: canExport,
          child: FilledButton.icon(
            onPressed: _isExporting
                ? () {}
                : (canExport ? _handleExport : null),
            style: FilledButton.styleFrom(
              minimumSize: Size(0, buttonHeight),
              tapTargetSize: useTouch
                  ? MaterialTapTargetSize.padded
                  : MaterialTapTargetSize.shrinkWrap,
            ),
            icon: _isExporting
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colorScheme.onPrimary,
                    ),
                  )
                : const Icon(Icons.download, size: 18),
            label: Text(
              _isExporting ? 'Exporting...' : 'Export',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );

    return AdaptiveDialog(
      title: 'Export Chart',
      leadingIcon: Icons.file_download_outlined,
      leadingIconColor: colorScheme.primary,
      maxWidth: 460.0,
      maxHeight: 680.0,
      onClose: () {
        if (!_isExporting) {
          Navigator.of(context).pop();
        }
      },
      headerTrailing: TextButton(
        onPressed: _isExporting ? null : _resetOptions,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          minimumSize: Size(
            0,
            useTouch ? ResponsiveLayout.minTouchTargetSize : 32.0,
          ),
          tapTargetSize: useTouch
              ? MaterialTapTargetSize.padded
              : MaterialTapTargetSize.shrinkWrap,
        ),
        child: const Text('Reset'),
      ),
      secondaryAction: TextButton(
        onPressed: _isExporting ? null : () => Navigator.of(context).pop(),
        style: TextButton.styleFrom(
          minimumSize: Size(0, buttonHeight),
          tapTargetSize: useTouch
              ? MaterialTapTargetSize.padded
              : MaterialTapTargetSize.shrinkWrap,
        ),
        child: const Text('Cancel'),
      ),
      primaryAction: exportButton,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          TextField(
            controller: _fileNameController,
            focusNode: _fileNameFocusNode,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.done,
            inputFormatters: <TextInputFormatter>[
              AppInputFormatters.fileName(),
            ],
            onChanged: (_) => setState(() {
              _exportError = null;
            }),
            onSubmitted: (_) {
              if (canExport) {
                _handleExport();
              }
            },
            decoration: InputDecoration(
              labelText: 'File name',
              hintText: 'crossly-chart',
              suffixText: activeFormat.extension,
              errorText: fileNameError,
              errorMaxLines: 2,
            ),
          ),
          const SizedBox(height: 16),
          Text('Format', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ExportFormat.values
                .map((ExportFormat format) {
                  final bool isSelected = format == activeFormat;
                  final Widget chip = ChoiceChip(
                    label: Text(
                      format.label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: isSelected
                            ? colorScheme.onPrimaryContainer
                            : colorScheme.onSurface,
                      ),
                    ),
                    selected: isSelected,
                    showCheckmark: false,
                    selectedColor: colorScheme.primaryContainer,
                    backgroundColor: colorScheme.surfaceContainerLowest,
                    side: BorderSide(
                      color: isSelected
                          ? colorScheme.primary
                          : colorScheme.outline,
                    ),
                    visualDensity: useTouch
                        ? VisualDensity.standard
                        : VisualDensity.compact,
                    materialTapTargetSize: useTouch
                        ? MaterialTapTargetSize.padded
                        : MaterialTapTargetSize.shrinkWrap,
                    padding: EdgeInsets.symmetric(
                      horizontal: useTouch ? 12 : 10,
                      vertical: useTouch ? 8 : 6,
                    ),
                    onSelected: _isExporting
                        ? null
                        : (_) {
                            _fileNameFocusNode.unfocus();
                            widget.exportRepository.setExportFormat(format);
                            setState(() {});
                          },
                  );
                  if (!useTouch) {
                    return chip;
                  }
                  return ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: ResponsiveLayout.minTouchTargetSize,
                    ),
                    child: chip,
                  );
                })
                .toList(growable: false),
          ),
          const SizedBox(height: 8),
          Text(
            activeFormat.description,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          _buildViewSettingsSummary(context),
          if (_exportError != null) ...<Widget>[
            const SizedBox(height: 12),
            DialogErrorBanner(message: _exportError!),
          ],
        ],
      ),
    );
  }
}
