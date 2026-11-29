import 'package:material_ui/material_ui.dart';

import '../../../core/utils/responsive_layout.dart';
import '../../chart_canvas/models/major_grid_interval.dart';
import '../../chart_canvas/repositories/chart_canvas_repository.dart';

/// Opens the dialog to configure grid numbers, box borders, and major counting lines.
Future<void> showViewOptionsDialog(
  BuildContext context, {
  required ChartCanvasRepository chartRepository,
}) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) {
      return _ViewOptionsDialog(chartRepository: chartRepository);
    },
  );
}

class _ViewOptionsDialog extends StatelessWidget {
  const _ViewOptionsDialog({required this.chartRepository});

  final ChartCanvasRepository chartRepository;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AnimatedBuilder(
      animation: chartRepository,
      builder: (BuildContext context, _) {
        return AlertDialog(
          insetPadding: ResponsiveLayout.dialogInsetPadding(context),
          title: const Text('View Options'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: SingleChildScrollView(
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
                    value: chartRepository.showMajorNumbers,
                    onChanged: (_) => chartRepository.toggleMajorNumbers(),
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Box Numbers (Every 1)'),
                    value: chartRepository.showSingleNumbers,
                    onChanged: (_) => chartRepository.toggleSingleNumbers(),
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Box Borders'),
                    value: chartRepository.showGridBorders,
                    onChanged: (_) => chartRepository.toggleGridBorders(),
                  ),
                  const Divider(height: 24),
                  Text(
                    'Major Counting Lines',
                    style: theme.textTheme.labelMedium,
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<MajorGridInterval>(
                    showSelectedIcon: false,
                    style: const ButtonStyle(
                      padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
                        EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    segments: MajorGridInterval.values
                        .map((MajorGridInterval interval) {
                          return ButtonSegment<MajorGridInterval>(
                            value: interval,
                            label: Text(
                              interval.label,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          );
                        })
                        .toList(growable: false),
                    selected: <MajorGridInterval>{
                      chartRepository.majorGridInterval,
                    },
                    onSelectionChanged: (Set<MajorGridInterval> selection) {
                      if (selection.isEmpty) {
                        return;
                      }
                      chartRepository.setMajorGridInterval(selection.first);
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: chartRepository.resetViewOptions,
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
