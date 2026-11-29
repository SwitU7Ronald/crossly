import 'package:material_ui/material_ui.dart';

import '../controllers/chart_controller.dart';
import '../utils/chart_export_service.dart';
import '../utils/chart_file_service.dart';

/// Opens the Export Chart dialog with file name and export settings.
Future<void> showExportChartDialog(
  BuildContext context,
  ChartController controller,
) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) {
      return _ExportChartDialog(controller: controller);
    },
  );
}

/// Opens the Import Chart dialog with file picker, preview, and import settings.
Future<void> showImportChartDialog(
  BuildContext context,
  ChartController controller,
) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) {
      return _ImportChartDialog(controller: controller);
    },
  );
}

class _ExportChartDialog extends StatefulWidget {
  const _ExportChartDialog({required this.controller});

  final ChartController controller;

  @override
  State<_ExportChartDialog> createState() => _ExportChartDialogState();
}

class _ExportChartDialogState extends State<_ExportChartDialog> {
  late final TextEditingController _fileNameController;
  final ExportSettings _settings = const ExportSettings();
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    _fileNameController = TextEditingController(
      text: widget.controller.exportFileName,
    )..addListener(_onFileNameChanged);
  }

  void _onFileNameChanged() {
    widget.controller.setExportFileName(_fileNameController.text);
  }

  @override
  void dispose() {
    _fileNameController
      ..removeListener(_onFileNameChanged)
      ..dispose();
    super.dispose();
  }

  void _resetOptions() {
    widget.controller.resetExportOptions();
    _fileNameController.text = widget.controller.exportFileName;
    setState(() {});
  }

  Future<void> _handleExport() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);

    final ExportSettings effectiveSettings = _settings.copyWith(
      fileName: _fileNameController.text,
    );
    final ExportFormat selectedFormat = widget.controller.exportFormat;

    try {
      await ChartExportService.exportChart(
        controller: widget.controller,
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
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  String? _validateFileName(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'File name cannot be empty';
    }
    if (RegExp(r'[\\/:*?"<>|]').hasMatch(trimmed)) {
      return r'Avoid \ / : * ? " < > |';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return AlertDialog(
      title: const Row(
        children: <Widget>[
          Icon(Icons.file_download_outlined, size: 20),
          SizedBox(width: 8),
          Text('Export Chart'),
        ],
      ),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            TextField(
              controller: _fileNameController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'File name',
                hintText: 'crossly-chart',
                suffixText: widget.controller.exportFormat.extension,
                border: const OutlineInputBorder(),
                isDense: true,
                errorText: _validateFileName(_fileNameController.text),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Format',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ExportFormat.values.map((ExportFormat format) {
                final bool isSelected =
                    format == widget.controller.exportFormat;
                return ChoiceChip(
                  label: Text(format.label),
                  selected: isSelected,
                  onSelected: _isExporting
                      ? null
                      : (_) {
                          widget.controller.setExportFormat(format);
                          setState(() {});
                        },
                );
              }).toList(),
            ),
            const SizedBox(height: 8),
            Text(
              widget.controller.exportFormat.description,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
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
          onPressed:
              !_isExporting && _validateFileName(_fileNameController.text) == null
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

class _ImportChartDialog extends StatefulWidget {
  const _ImportChartDialog({required this.controller});

  final ChartController controller;

  @override
  State<_ImportChartDialog> createState() => _ImportChartDialogState();
}

class _ImportChartDialogState extends State<_ImportChartDialog> {
  String? _selectedFileName;
  ImportedChartData? _parsedData;
  String? _errorMessage;
  bool _isLoading = false;
  ImportSettings _settings = const ImportSettings();

  Future<void> _pickFile() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final ({String name, String content})? file =
          await ChartFileService.pickTextFile();
      if (!mounted) {
        return;
      }
      if (file == null) {
        setState(() {
          _isLoading = false;
        });
        return;
      }

      final ImportedChartData parsed = ChartFileService.parse(file.content);
      setState(() {
        _selectedFileName = file.name;
        _parsedData = parsed;
        _errorMessage = null;
        _isLoading = false;
      });
    } on FormatException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _parsedData = null;
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _parsedData = null;
        _errorMessage = 'Failed to import file: $e';
        _isLoading = false;
      });
    }
  }

  void _handleImport() {
    final ImportedChartData? data = _parsedData;
    if (data == null) {
      return;
    }

    widget.controller.applyImportedChart(data, _settings);
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Imported ${data.cells.length} painted cells from ${_selectedFileName ?? 'file'}.',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final ImportedChartData? data = _parsedData;

    return AlertDialog(
      title: const Row(
        children: <Widget>[
          Icon(Icons.file_upload_outlined, size: 20),
          SizedBox(width: 8),
          Text('Import Chart'),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  FilledButton.tonalIcon(
                    onPressed: _isLoading ? null : _pickFile,
                    icon: const Icon(Icons.folder_open, size: 18),
                    label: Text(
                      _selectedFileName == null ? 'Choose .sws.json File' : 'Change File',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _selectedFileName ?? 'No file selected',
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
              if (_errorMessage != null) ...<Widget>[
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
                    _errorMessage!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.error,
                    ),
                  ),
                ),
              ],
              if (data != null) ...<Widget>[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'File Summary (v${data.version})',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      if (data.dimensions != null)
                        Text(
                          'Grid: ${data.dimensions!.columns}×${data.dimensions!.rows} boxes '
                          '(${data.dimensions!.unit.symbol}, ${data.dimensions!.orientation.shortLabel})',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      Text(
                        'Painted cells: ${data.cells.length}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (data.customColors.isNotEmpty)
                        Text(
                          'Custom swatches: ${data.customColors.length}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Import Settings',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
                if (data.dimensions != null)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Apply dimensions & unit'),
                    subtitle: const Text(
                      'Updates canvas size, grid box size, unit, and orientation',
                    ),
                    value: _settings.applyDimensions,
                    onChanged: (bool? value) {
                      setState(() {
                        _settings = _settings.copyWith(
                          applyDimensions: value ?? true,
                        );
                      });
                    },
                  ),
                if (data.majorGridInterval != null)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Apply major grid lines'),
                    subtitle: Text(
                      'Major counting lines: ${data.majorGridInterval!.label}',
                    ),
                    value: _settings.applyGridSettings,
                    onChanged: (bool? value) {
                      setState(() {
                        _settings = _settings.copyWith(
                          applyGridSettings: value ?? true,
                        );
                      });
                    },
                  ),
                if (data.customColors.isNotEmpty)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Import custom colors'),
                    subtitle: const Text('Adds custom color swatches from the file'),
                    value: _settings.importCustomPalette,
                    onChanged: (bool? value) {
                      setState(() {
                        _settings = _settings.copyWith(
                          importCustomPalette: value ?? true,
                        );
                      });
                    },
                  ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Replace current artwork'),
                  subtitle: const Text(
                    'Uncheck to merge imported boxes onto the current chart',
                  ),
                  value: _settings.replaceExistingCells,
                  onChanged: (bool? value) {
                    setState(() {
                      _settings = _settings.copyWith(
                        replaceExistingCells: value ?? true,
                      );
                    });
                  },
                ),
              ],
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: data == null ? null : _handleImport,
          icon: const Icon(Icons.upload, size: 18),
          label: const Text('Import'),
        ),
      ],
    );
  }
}
