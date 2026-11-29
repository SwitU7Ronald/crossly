import 'package:material_ui/material_ui.dart';

import '../../../core/utils/responsive_layout.dart';
import '../../chart_canvas/repositories/chart_canvas_repository.dart';
import '../models/import_settings.dart';
import '../models/imported_chart_data.dart';
import '../repositories/chart_file_repository.dart';

/// Opens the Import Chart dialog with file picker, preview, and import settings.
Future<void> showImportChartDialog(
  BuildContext context, {
  required ChartFileRepository fileRepository,
  required ChartCanvasRepository chartRepository,
}) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) {
      return _ImportChartDialog(
        fileRepository: fileRepository,
        chartRepository: chartRepository,
      );
    },
  );
}

class _ImportChartDialog extends StatefulWidget {
  const _ImportChartDialog({
    required this.fileRepository,
    required this.chartRepository,
  });

  final ChartFileRepository fileRepository;
  final ChartCanvasRepository chartRepository;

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
      final ({String name, String content})? file = await widget.fileRepository
          .pickProjectFile();
      if (!mounted) {
        return;
      }
      if (file == null) {
        setState(() {
          _isLoading = false;
        });
        return;
      }

      final ImportedChartData parsed = widget.fileRepository.parse(
        file.content,
      );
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

    widget.fileRepository.applyImport(
      chart: widget.chartRepository,
      data: data,
      settings: _settings,
    );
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
      insetPadding: ResponsiveLayout.dialogInsetPadding(context),
      title: const Row(
        children: <Widget>[
          Icon(Icons.file_upload_outlined, size: 20),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Import Chart',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    FilledButton.tonalIcon(
                      onPressed: _isLoading ? null : _pickFile,
                      icon: const Icon(Icons.folder_open, size: 18),
                      label: Text(
                        _selectedFileName == null
                            ? 'Choose .sws.json File'
                            : 'Change File',
                      ),
                    ),
                    Text(
                      _selectedFileName ?? 'No file selected',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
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
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colorScheme.error),
                  ),
                ),
              ],
              if (data != null) ...<Widget>[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.45,
                    ),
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
                    subtitle: const Text(
                      'Adds custom color swatches from the file',
                    ),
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
