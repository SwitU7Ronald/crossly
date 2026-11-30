import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive_layout.dart';
import '../../../core/widgets/adaptive_dialog.dart';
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
    if (data == null || _isLoading) {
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
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final CrosslyThemeExtension tokens = AppTheme.tokensOf(context);
    final bool useTouch = ResponsiveLayout.useCompactTouchTargets(context);
    final double buttonHeight = ResponsiveLayout.interactiveTargetSize(
      context,
      desktopSize: 40.0,
    );
    final ImportedChartData? data = _parsedData;

    return AdaptiveDialog(
      title: 'Import Chart',
      leadingIcon: Icons.file_upload_outlined,
      leadingIconColor: colorScheme.primary,
      maxWidth: 480.0,
      maxHeight: 720.0,
      onClose: () {
        if (!_isLoading) {
          Navigator.of(context).pop();
        }
      },
      secondaryAction: TextButton(
        onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
        style: TextButton.styleFrom(
          minimumSize: Size(0, buttonHeight),
          tapTargetSize: useTouch
              ? MaterialTapTargetSize.padded
              : MaterialTapTargetSize.shrinkWrap,
        ),
        child: const Text('Cancel'),
      ),
      primaryAction: FilledButton.icon(
        onPressed: data == null || _isLoading ? null : _handleImport,
        style: FilledButton.styleFrom(
          minimumSize: Size(0, buttonHeight),
          tapTargetSize: useTouch
              ? MaterialTapTargetSize.padded
              : MaterialTapTargetSize.shrinkWrap,
        ),
        icon: const Icon(Icons.upload, size: 18),
        label: const Text('Import'),
      ),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double scaledText = MediaQuery.textScalerOf(context)
                  .scale(13.5);
              final bool useCompactLabel =
                  constraints.maxWidth < 245.0 ||
                  (constraints.maxWidth < 305.0 && scaledText > 15.5);
              final String pickerLabel = _isLoading
                  ? 'Loading File...'
                  : (_selectedFileName == null
                        ? (useCompactLabel
                              ? 'Choose File'
                              : 'Choose .sws.json File')
                        : 'Change File');

              return Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  FilledButton.tonal(
                    onPressed: _isLoading ? null : _pickFile,
                    style: FilledButton.styleFrom(
                      minimumSize: Size(0, buttonHeight),
                      tapTargetSize: useTouch
                          ? MaterialTapTargetSize.padded
                          : MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (_isLoading)
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colorScheme.onSecondaryContainer,
                            ),
                          )
                        else
                          const Icon(Icons.folder_open, size: 18),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            pickerLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: constraints.maxWidth),
                    child: Text(
                      _selectedFileName ?? 'No file selected',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              );
            },
          ),
          if (_errorMessage != null) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: colorScheme.error.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.error_outline_rounded,
                    size: 18,
                    color: colorScheme.onErrorContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (data != null) ...<Widget>[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: tokens.panelCardFill,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: tokens.panelCardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'File Summary (v${data.version})',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  if (data.dimensions != null)
                    Text(
                      'Grid: ${data.dimensions!.columns}×${data.dimensions!.rows} boxes '
                      '(${data.dimensions!.unit.symbol}, ${data.dimensions!.orientation.shortLabel})',
                      style: theme.textTheme.bodySmall,
                    ),
                  Text(
                    'Painted cells: ${data.cells.length}',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (data.customColors.isNotEmpty)
                    Text(
                      'Custom swatches: ${data.customColors.length}',
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text('Import Settings', style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            if (data.dimensions != null)
              CheckboxListTile(
                dense: !useTouch,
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
                dense: !useTouch,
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
                dense: !useTouch,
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
              dense: !useTouch,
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
    );
  }
}
