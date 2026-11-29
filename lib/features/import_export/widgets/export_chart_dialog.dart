import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/input_formatters.dart';
import '../../../core/utils/measurement_utils.dart';
import '../../../core/utils/responsive_layout.dart';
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
  final ExportSettings _settings = const ExportSettings();
  bool _isExporting = false;
  String? _exportError;

  @override
  void initState() {
    super.initState();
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
    _fileNameController
      ..removeListener(_onFileNameChanged)
      ..dispose();
    super.dispose();
  }

  void _resetOptions() {
    widget.exportRepository.resetExportOptions();
    _fileNameController.text = widget.exportRepository.exportFileName;
    setState(() {
      _exportError = null;
    });
  }

  Future<void> _handleExport() async {
    if (_isExporting) return;
    setState(() {
      _isExporting = true;
      _exportError = null;
    });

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

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final ExportFormat activeFormat = widget.exportRepository.exportFormat;
    final String? fileNameError = _validateFileName(_fileNameController.text);

    return AlertDialog(
      insetPadding: ResponsiveLayout.dialogInsetPadding(context),
      title: const Row(
        children: <Widget>[
          Icon(Icons.file_download_outlined, size: 20),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Export Chart',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TextField(
                controller: _fileNameController,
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
                  if (!_isExporting &&
                      _validateFileName(_fileNameController.text) == null) {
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
              Text('Format', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ExportFormat.values.map((ExportFormat format) {
                  final bool isSelected = format == activeFormat;
                  return ChoiceChip(
                    label: Text(format.label),
                    selected: isSelected,
                    onSelected: _isExporting
                        ? null
                        : (_) {
                            widget.exportRepository.setExportFormat(format);
                            setState(() {});
                          },
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              Text(
                activeFormat.description,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: colorScheme.onSurfaceVariant),
              ),
              if (_exportError != null) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colorScheme.error.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: colorScheme.error.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    _exportError!,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colorScheme.error),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _isExporting ? null : _resetOptions,
          child: const Text('Reset'),
        ),
        TextButton(
          onPressed: _isExporting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: !_isExporting && fileNameError == null
              ? _handleExport
              : null,
          icon: _isExporting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.download, size: 18),
          label: Text(_isExporting ? 'Exporting...' : 'Export'),
        ),
      ],
    );
  }
}
