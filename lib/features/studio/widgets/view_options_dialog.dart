import 'package:material_ui/material_ui.dart';

import '../../../core/utils/responsive_layout.dart';
import '../../../core/widgets/adaptive_dialog.dart';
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
    final bool useTouch = ResponsiveLayout.useCompactTouchTargets(context);
    final double targetHeight = ResponsiveLayout.interactiveTargetSize(context);

    return AnimatedBuilder(
      animation: chartRepository,
      builder: (BuildContext context, _) {
        final String majorSubtitle =
            switch (chartRepository.majorGridInterval) {
              MajorGridInterval.every5 => 'Shown every 5 boxes along rulers',
              MajorGridInterval.every10 => 'Shown every 10 boxes along rulers',
              MajorGridInterval.none =>
                'Enable Major Counting Lines below to display',
            };

        return AdaptiveDialog(
          title: 'View Options',
          leadingIcon: Icons.tune_rounded,
          maxWidth: 420.0,
          leadingAction: TextButton(
            onPressed: chartRepository.resetViewOptions,
            child: const Text('Reset'),
          ),
          primaryAction: FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Grid Numbers & Borders',
                style: theme.textTheme.labelMedium,
              ),
              const SizedBox(height: 6),
              SwitchListTile.adaptive(
                contentPadding: const EdgeInsets.symmetric(horizontal: 2),
                visualDensity: useTouch
                    ? VisualDensity.standard
                    : VisualDensity.compact,
                title: const Text('Major Numbers (Every 5 / 10)'),
                subtitle: Text(majorSubtitle, style: theme.textTheme.bodySmall),
                value: chartRepository.showMajorNumbers,
                onChanged: (_) => chartRepository.toggleMajorNumbers(),
              ),
              SwitchListTile.adaptive(
                contentPadding: const EdgeInsets.symmetric(horizontal: 2),
                visualDensity: useTouch
                    ? VisualDensity.standard
                    : VisualDensity.compact,
                title: const Text('Box Numbers (Every 1)'),
                value: chartRepository.showSingleNumbers,
                onChanged: (_) => chartRepository.toggleSingleNumbers(),
              ),
              SwitchListTile.adaptive(
                contentPadding: const EdgeInsets.symmetric(horizontal: 2),
                visualDensity: useTouch
                    ? VisualDensity.standard
                    : VisualDensity.compact,
                title: const Text('Box Borders'),
                value: chartRepository.showGridBorders,
                onChanged: (_) => chartRepository.toggleGridBorders(),
              ),
              const Divider(height: 24),
              Text('Major Counting Lines', style: theme.textTheme.labelMedium),
              const SizedBox(height: 8),
              SegmentedButton<MajorGridInterval>(
                showSelectedIcon: false,
                style: ButtonStyle(
                  minimumSize: WidgetStatePropertyAll<Size>(
                    Size(0, targetHeight),
                  ),
                  padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
                    EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: useTouch ? 10 : 6,
                    ),
                  ),
                  visualDensity: useTouch
                      ? VisualDensity.standard
                      : VisualDensity.compact,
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
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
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
        );
      },
    );
  }
}
