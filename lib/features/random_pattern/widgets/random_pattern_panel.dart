import 'package:material_ui/material_ui.dart';

import '../../../core/utils/color_utils.dart';
import '../../../core/utils/responsive_layout.dart';
import '../../chart_canvas/models/major_grid_interval.dart';
import '../../chart_canvas/repositories/chart_canvas_repository.dart';
import '../../color_palette/repositories/color_palette_repository.dart';
import '../models/random_pattern_config.dart';
import '../repositories/random_pattern_repository.dart';
import '../utils/random_pattern_generator.dart';
import 'pattern_preview_section.dart';
import 'pattern_sections.dart';

/// Opens the Random Pattern Generator modal dialog.
Future<void> showRandomPatternDialog(
  BuildContext context, {
  required RandomPatternRepository patternRepository,
  required ChartCanvasRepository chartRepository,
  required ColorPaletteRepository paletteRepository,
}) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) {
      final ColorScheme colorScheme = Theme.of(dialogContext).colorScheme;
      final double maxHeight = ResponsiveLayout.dialogMaxHeight(dialogContext);
      return Dialog(
        backgroundColor: colorScheme.surface,
        clipBehavior: Clip.antiAlias,
        insetPadding: ResponsiveLayout.dialogInsetPadding(dialogContext),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colorScheme.outline),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 880, maxHeight: maxHeight),
          child: RandomPatternPanel(
            patternRepository: patternRepository,
            chartRepository: chartRepository,
            paletteRepository: paletteRepository,
            onClose: () => Navigator.of(dialogContext).pop(),
          ),
        ),
      );
    },
  );
}

/// Interactive craft-parametric Random Pattern Generator panel & dialog content.
class RandomPatternPanel extends StatefulWidget {
  const RandomPatternPanel({
    super.key,
    required this.patternRepository,
    required this.chartRepository,
    required this.paletteRepository,
    this.onClose,
  });

  final RandomPatternRepository patternRepository;
  final ChartCanvasRepository chartRepository;
  final ColorPaletteRepository paletteRepository;

  /// Optional close callback when presented inside a modal dialog.
  final VoidCallback? onClose;

  @override
  State<RandomPatternPanel> createState() => _RandomPatternPanelState();
}

enum _GeneratorTab {
  style('Style', Icons.style_rounded),
  layout('Layout', Icons.grid_view_rounded),
  colors('Colors & Seed', Icons.palette_rounded);

  const _GeneratorTab(this.label, this.icon);
  final String label;
  final IconData icon;
}

class _RandomPatternPanelState extends State<RandomPatternPanel> {
  static const List<int> _densityPresets = <int>[25, 50, 75, 100];

  _GeneratorTab _selectedTab = _GeneratorTab.style;

  late final TextEditingController _seedController;
  late final FocusNode _seedFocusNode;

  late RandomPatternConfig _lastConfig;
  late int _lastRows;
  late int _lastColumns;
  late int _lastPaintedCount;
  late bool _lastCanUndo;
  late MajorGridInterval _lastMajorGridInterval;
  late bool _lastShowGridBorders;
  late List<Color> _lastChartCustomColors;
  late Map<Color, int> _lastColorCounts;

  String? _seedError;
  bool _isApplyingSeedEdit = false;

  late List<int> _seedHistory;
  int _seedHistoryIndex = 0;

  RandomPatternConfig? _cachedPreviewConfig;
  int _cachedPreviewRows = 0;
  int _cachedPreviewCols = 0;
  List<Color> _cachedPreviewPalette = const <Color>[];
  List<Color?>? _cachedPreviewCells;

  @override
  void initState() {
    super.initState();
    _snapshotState();
    _seedHistory = <int>[_lastConfig.seed];
    _seedHistoryIndex = 0;
    _seedController = TextEditingController(text: '${_lastConfig.seed}');
    _seedFocusNode = FocusNode()..addListener(_handleSeedFocusChanged);
    _attachListeners(
      widget.patternRepository,
      widget.chartRepository,
      widget.paletteRepository,
    );
  }

  @override
  void didUpdateWidget(covariant RandomPatternPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.patternRepository != oldWidget.patternRepository ||
        widget.chartRepository != oldWidget.chartRepository ||
        widget.paletteRepository != oldWidget.paletteRepository) {
      _detachListeners(
        oldWidget.patternRepository,
        oldWidget.chartRepository,
        oldWidget.paletteRepository,
      );
      _attachListeners(
        widget.patternRepository,
        widget.chartRepository,
        widget.paletteRepository,
      );
      _snapshotState();
    _seedHistory = <int>[_lastConfig.seed];
    _seedHistoryIndex = 0;
      _syncSeedText(_lastConfig.seed);
      _seedError = null;
      _invalidatePreviewCache();
    }
  }

  @override
  void dispose() {
    _detachListeners(
      widget.patternRepository,
      widget.chartRepository,
      widget.paletteRepository,
    );
    _seedFocusNode
      ..removeListener(_handleSeedFocusChanged)
      ..dispose();
    _seedController.dispose();
    super.dispose();
  }

  void _attachListeners(
    RandomPatternRepository pattern,
    ChartCanvasRepository chart,
    ColorPaletteRepository palette,
  ) {
    pattern.addListener(_handleSourcesChanged);
    chart.addListener(_handleSourcesChanged);
    palette.addListener(_handleSourcesChanged);
  }

  void _detachListeners(
    RandomPatternRepository pattern,
    ChartCanvasRepository chart,
    ColorPaletteRepository palette,
  ) {
    pattern.removeListener(_handleSourcesChanged);
    chart.removeListener(_handleSourcesChanged);
    palette.removeListener(_handleSourcesChanged);
  }

  void _snapshotState() {
    final ChartCanvasRepository chart = widget.chartRepository;
    _lastConfig = widget.patternRepository.config;
    _lastRows = chart.rows;
    _lastColumns = chart.columns;
    _lastPaintedCount = chart.paintedCount;
    _lastCanUndo = chart.canUndo;
    _lastMajorGridInterval = chart.majorGridInterval;
    _lastShowGridBorders = chart.showGridBorders;
    _lastChartCustomColors = List<Color>.of(
      widget.paletteRepository.customColors,
    );
    _lastColorCounts = Map<Color, int>.of(chart.colorCounts);
  }

  void _invalidatePreviewCache() {
    _cachedPreviewConfig = null;
    _cachedPreviewCells = null;
  }

  void _handleSourcesChanged() {
    final ChartCanvasRepository chart = widget.chartRepository;
    final RandomPatternConfig nextConfig = widget.patternRepository.config;
    final bool seedChanged = nextConfig.seed != _lastConfig.seed;
    final bool relevantChanged =
        nextConfig != _lastConfig ||
        chart.rows != _lastRows ||
        chart.columns != _lastColumns ||
        chart.paintedCount != _lastPaintedCount ||
        chart.canUndo != _lastCanUndo ||
        chart.majorGridInterval != _lastMajorGridInterval ||
        chart.showGridBorders != _lastShowGridBorders ||
        !_colorListsEqual(
          widget.paletteRepository.customColors,
          _lastChartCustomColors,
        ) ||
        !_colorMapsEqual(chart.colorCounts, _lastColorCounts);

    if (!relevantChanged) {
      return;
    }

    final bool clearExternalSeedError = !_isApplyingSeedEdit && seedChanged;
    if (clearExternalSeedError) {
      _syncSeedText(nextConfig.seed);
    }

    _snapshotState();
    if (mounted) {
      setState(() {
        if (clearExternalSeedError) {
          _seedError = null;
        }
      });
    }
  }

  void _syncSeedText(int seed) {
    final String nextText = '$seed';
    if (_seedController.text == nextText) {
      return;
    }
    _seedController.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: nextText.length),
    );
  }

  void _clearSeedError() {
    if (_seedError != null && mounted) {
      setState(() => _seedError = null);
    }
  }

  void _handleSeedFocusChanged() {
    if (!mounted || _seedFocusNode.hasFocus) {
      return;
    }
    final int activeSeed = widget.patternRepository.config.seed;
    _syncSeedText(activeSeed);
    _clearSeedError();
  }

  void _onSeedChanged(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _seedError =
            'Enter ${RandomPatternConfig.minSeed}–${RandomPatternConfig.maxSeed}';
      });
      return;
    }
    final int? parsed = int.tryParse(trimmed);
    if (parsed == null ||
        parsed < RandomPatternConfig.minSeed ||
        parsed > RandomPatternConfig.maxSeed) {
      setState(() {
        _seedError =
            'Must be ${RandomPatternConfig.minSeed}–${RandomPatternConfig.maxSeed}';
      });
      return;
    }

    _clearSeedError();
    _isApplyingSeedEdit = true;
    try {
      widget.patternRepository.updateConfig(seed: parsed);
    } finally {
      _isApplyingSeedEdit = false;
    }
  }

  void _onSeedSubmitted(String raw) {
    final int? parsed = int.tryParse(raw.trim());
    if (parsed == null ||
        parsed < RandomPatternConfig.minSeed ||
        parsed > RandomPatternConfig.maxSeed) {
      setState(() {
        _seedError =
            'Must be ${RandomPatternConfig.minSeed}–${RandomPatternConfig.maxSeed}';
      });
      return;
    }
    _syncSeedText(parsed);
    _clearSeedError();
    _isApplyingSeedEdit = true;
    try {
      widget.patternRepository.updateConfig(seed: parsed);
    } finally {
      _isApplyingSeedEdit = false;
    }
  }

  bool get _canUndoPreviewSeed =>
      !widget.patternRepository.config.lockSeed && _seedHistoryIndex > 0;

  bool get _canRedoPreviewSeed =>
      !widget.patternRepository.config.lockSeed &&
      _seedHistoryIndex < _seedHistory.length - 1;

  void _undoPreviewSeed() {
    if (!_canUndoPreviewSeed) return;
    _seedFocusNode.unfocus();
    _clearSeedError();
    _seedHistoryIndex--;
    final int targetSeed = _seedHistory[_seedHistoryIndex];
    widget.patternRepository.updateConfig(seed: targetSeed);
    _syncSeedText(targetSeed);
  }

  void _redoPreviewSeed() {
    if (!_canRedoPreviewSeed) return;
    _seedFocusNode.unfocus();
    _clearSeedError();
    _seedHistoryIndex++;
    final int targetSeed = _seedHistory[_seedHistoryIndex];
    widget.patternRepository.updateConfig(seed: targetSeed);
    _syncSeedText(targetSeed);
  }

  void _rollNewSeed() {
    _seedFocusNode.unfocus();
    _clearSeedError();
    final int nextSeed = widget.patternRepository.randomizeSeed();
    if (_seedHistoryIndex < _seedHistory.length - 1) {
      _seedHistory = _seedHistory.sublist(0, _seedHistoryIndex + 1);
    }
    _seedHistory.add(nextSeed);
    _seedHistoryIndex = _seedHistory.length - 1;
    _syncSeedText(nextSeed);
  }

  void _resetDefaults() {
    _seedFocusNode.unfocus();
    _clearSeedError();
    widget.patternRepository.resetConfig();
    _syncSeedText(widget.patternRepository.config.seed);
  }

  void _generatePattern() {
    _seedFocusNode.unfocus();
    _syncSeedText(widget.patternRepository.config.seed);
    _clearSeedError();
    widget.patternRepository.generateForChart(widget.chartRepository);
  }

  void _undoLastPattern() {
    _seedFocusNode.unfocus();
    _clearSeedError();
    widget.chartRepository.undo();
  }

  void _redoLastPattern() {
    _seedFocusNode.unfocus();
    _clearSeedError();
    widget.chartRepository.redo();
  }

  void _closePanel() {
    if (widget.onClose != null) {
      widget.onClose!();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  ({int rows, int cols}) _computePreviewGridSize(int chartRows, int chartCols) {
    if (chartRows <= 0 || chartCols <= 0) {
      return (rows: 1, cols: 1);
    }
    return (rows: chartRows, cols: chartCols);
  }

  List<Color?> _resolvePreviewCells({
    required ChartCanvasRepository chart,
    required RandomPatternConfig config,
    required List<Color> palette,
    required int previewRows,
    required int previewCols,
  }) {
    final int chartRows = chart.rows;
    final int chartCols = chart.columns;
    if (chartRows <= 0 || chartCols <= 0) {
      return List<Color?>.filled(previewRows * previewCols, null);
    }

    final bool canReuseCache =
        !config.fillEmptyOnly &&
        _cachedPreviewCells != null &&
        _cachedPreviewConfig == config &&
        _cachedPreviewRows == chartRows &&
        _cachedPreviewCols == chartCols &&
        _colorListsEqual(_cachedPreviewPalette, palette);

    if (canReuseCache) {
      return _cachedPreviewCells!;
    }

    final List<Color?> fullResCells = RandomPatternGenerator.generate(
      rows: chartRows,
      columns: chartCols,
      config: config,
      palette: palette,
      existingCells: config.fillEmptyOnly ? chart.rawCells : null,
    );

    if (!config.fillEmptyOnly) {
      _cachedPreviewConfig = config;
      _cachedPreviewRows = chartRows;
      _cachedPreviewCols = chartCols;
      _cachedPreviewPalette = palette;
      _cachedPreviewCells = fullResCells;
    } else {
      _invalidatePreviewCache();
    }

    return fullResCells;
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final ChartCanvasRepository chart = widget.chartRepository;
    final RandomPatternRepository pattern = widget.patternRepository;
    final RandomPatternConfig config = pattern.config;
    final bool canGenerate = chart.totalBoxes > 0;

    final List<Color> chartColors = ColorUtils.deduplicateOpaque(
      chart.colorCounts.keys,
    );
    final List<Color> resolvedPalette = pattern.resolvePalette(
      chartColors: chart.colorCounts.keys,
      configOverride: config,
    );

    final ({int rows, int cols}) previewSize = _computePreviewGridSize(
      chart.rows,
      chart.columns,
    );
    final List<Color?> previewCells = _resolvePreviewCells(
      chart: chart,
      config: config,
      palette: resolvedPalette,
      previewRows: previewSize.rows,
      previewCols: previewSize.cols,
    );

    Widget buildTabSelector() {
      return SegmentedButton<_GeneratorTab>(
        key: const Key('generator_tab_selector'),
        showSelectedIcon: false,
        segments: _GeneratorTab.values
            .map(
              (_GeneratorTab tab) => ButtonSegment<_GeneratorTab>(
                value: tab,
                icon: Icon(tab.icon, size: 16),
                label: Text(
                  tab.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            )
            .toList(growable: false),
        selected: <_GeneratorTab>{_selectedTab},
        onSelectionChanged: (Set<_GeneratorTab> selection) {
          if (selection.isEmpty) return;
          setState(() {
            _selectedTab = selection.first;
          });
        },
      );
    }

    Widget buildConfigBody() {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: switch (_selectedTab) {
            _GeneratorTab.style => <Widget>[
              PatternStructureSection(
                algorithm: config.algorithm,
                onChanged: (RandomPatternAlgorithm algo) =>
                    pattern.updateConfig(algorithm: algo),
              ),
              if (config.algorithm == RandomPatternAlgorithm.textPattern) ...<Widget>[
                const SizedBox(height: 14),
                TextFormField(
                  key: const Key('random_pattern_text_input'),
                  initialValue: config.customText,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Pattern Text (Multi-line)',
                    hintText: 'Enter text (press Enter for new line)',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                  onChanged: (String value) =>
                      pattern.updateConfig(customText: value),
                ),
              ],
              const SizedBox(height: 14),
              CraftSegmentedSection<PatternComplexity>(
                title: 'Detail Level',
                segmentedKey: const Key(
                  'random_pattern_complexity_selector',
                ),
                value: config.complexity,
                values: PatternComplexity.values,
                labelOf: (PatternComplexity item) => item.label,
                description: config.complexity.description,
                onChanged: (PatternComplexity complexity) =>
                    pattern.updateConfig(complexity: complexity),
              ),
              const SizedBox(height: 14),
              CraftSegmentedSection<PatternGroundMode>(
                title: 'Ground',
                segmentedKey: const Key('random_pattern_ground_selector'),
                value: config.groundMode,
                values: PatternGroundMode.values,
                labelOf: (PatternGroundMode item) => item.label,
                description: config.groundMode.description,
                onChanged: (PatternGroundMode mode) =>
                    pattern.updateConfig(groundMode: mode),
              ),
              const SizedBox(height: 14),
              PatternSymmetrySection(
                symmetry: config.symmetry,
                onChanged: (PatternSymmetry sym) =>
                    pattern.updateConfig(symmetry: sym),
              ),
            ],
            _GeneratorTab.layout => <Widget>[
              PatternScaleSection(
                config: config,
                onToggleLink: (bool linked) =>
                    pattern.updateConfig(linkTileDimensions: linked),
                onWidthChanged: (int width) =>
                    pattern.updateConfig(tileWidth: width),
                onHeightChanged: (int height) =>
                    pattern.updateConfig(tileHeight: height),
                onHalfDropChanged: (bool halfDrop) =>
                    pattern.updateConfig(halfDropOffset: halfDrop),
              ),
              const SizedBox(height: 14),
              PatternBorderSection(
                borderStyle: config.borderStyle,
                borderThickness: config.borderThickness,
                onStyleChanged: (PatternBorderStyle style) =>
                    pattern.updateConfig(borderStyle: style),
                onThicknessChanged: (int thickness) =>
                    pattern.updateConfig(borderThickness: thickness),
              ),
              const SizedBox(height: 14),
              PatternDensitySection(
                density: config.density,
                presets: _densityPresets,
                onChanged: (double density) =>
                    pattern.updateConfig(density: density),
              ),
              const SizedBox(height: 14),
              PatternPlacementSection(
                fillEmptyOnly: config.fillEmptyOnly,
                isChartFull:
                    chart.totalBoxes > 0 &&
                    chart.paintedCount >= chart.totalBoxes,
                onChanged: (bool fillEmptyOnly) =>
                    pattern.updateConfig(fillEmptyOnly: fillEmptyOnly),
              ),
            ],
            _GeneratorTab.colors => <Widget>[
              PatternPaletteSection(
                config: config,
                chartColors: chartColors,
                colorCounts: chart.colorCounts,
                controllerCustomColors:
                    widget.paletteRepository.customColors,
                resolvedPalette: resolvedPalette,
                onModeChanged: (RandomPatternPaletteMode mode) =>
                    pattern.updateConfig(paletteMode: mode),
                onColorCountChanged: (int count) =>
                    pattern.updateConfig(colorCount: count),
                onToggleCustomColor: pattern.toggleCustomColor,
                onUseChartColors: () =>
                    pattern.setCustomColors(chartColors),
                onClearCustomColors: pattern.clearCustomColors,
              ),
              const SizedBox(height: 14),
              PatternSeedSection(
                seedController: _seedController,
                seedFocusNode: _seedFocusNode,
                seedError: _seedError,
                lockSeed: config.lockSeed,
                onSeedChanged: _onSeedChanged,
                onSeedSubmitted: _onSeedSubmitted,
                onNewSeed: _rollNewSeed,
                onLockSeedChanged: (bool locked) =>
                    pattern.updateConfig(lockSeed: locked),
              ),
            ],
          },
        ),
      );
    }

    return Column(
      key: const Key('random_pattern_panel'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _PanelHeader(onReset: _resetDefaults, onClose: _closePanel),
        const Divider(height: 1),
        Flexible(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final bool isWide = constraints.maxWidth >= 720;
              if (isWide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    SizedBox(
                      width: 340,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            PatternPreviewSection(
                              chartRows: chart.rows,
                              chartColumns: chart.columns,
                              previewRows: previewSize.rows,
                              previewColumns: previewSize.cols,
                              previewCells: previewCells,
                              config: config,
                              palette: resolvedPalette,
                              majorInterval: chart.majorGridInterval,
                              showGridBorders: chart.showGridBorders,
                              previewHeight: 260,
                              onTapPreview: null,
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: <Widget>[
                                Tooltip(
                                  message: 'Previous preview',
                                  child: IconButton.outlined(
                                    onPressed: _canUndoPreviewSeed
                                        ? _undoPreviewSeed
                                        : null,
                                    icon: const Icon(
                                      Icons.undo_rounded,
                                      size: 18,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: config.lockSeed
                                        ? null
                                        : _rollNewSeed,
                                    icon: const Icon(
                                      Icons.casino_rounded,
                                      size: 17,
                                    ),
                                    label: const Text('Shuffle'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Tooltip(
                                  message: 'Next preview',
                                  child: IconButton.outlined(
                                    onPressed: _canRedoPreviewSeed
                                        ? _redoPreviewSeed
                                        : null,
                                    icon: const Icon(
                                      Icons.redo_rounded,
                                      size: 18,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                            child: buildTabSelector(),
                          ),
                          const Divider(height: 1),
                          Expanded(child: buildConfigBody()),
                        ],
                      ),
                    ),
                  ],
                );
              }
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        PatternPreviewSection(
                          chartRows: chart.rows,
                          chartColumns: chart.columns,
                          previewRows: previewSize.rows,
                          previewColumns: previewSize.cols,
                          previewCells: previewCells,
                          config: config,
                          palette: resolvedPalette,
                          majorInterval: chart.majorGridInterval,
                          showGridBorders: chart.showGridBorders,
                          onTapPreview: null,
                        ),
                        const SizedBox(height: 12),
                        buildTabSelector(),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Flexible(child: buildConfigBody()),
                ],
              );
            },
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLow,
            border: Border(top: BorderSide(color: colorScheme.outline)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: <Widget>[
              TextButton.icon(
                onPressed: chart.canUndo ? _undoLastPattern : null,
                icon: const Icon(Icons.undo_rounded, size: 17),
                label: const Text('Undo'),
              ),
              const SizedBox(width: 4),
              TextButton.icon(
                onPressed: chart.canRedo ? _redoLastPattern : null,
                icon: const Icon(Icons.redo_rounded, size: 17),
                label: const Text('Redo'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  key: const Key('random_pattern_generate_button'),
                  onPressed: canGenerate ? _generatePattern : null,
                  icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: const Text(
                    'Generate Pattern',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PanelHeader extends StatelessWidget {
  const _PanelHeader({required this.onReset, required this.onClose});

  final VoidCallback onReset;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: Row(
        children: <Widget>[
          Icon(
            Icons.auto_awesome_rounded,
            size: 19,
            color: colorScheme.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Pattern Generator',
              style: theme.textTheme.titleMedium,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          TextButton(
            key: const Key('random_pattern_reset_button'),
            onPressed: onReset,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('Reset'),
          ),
          IconButton(
            key: const Key('random_pattern_close_button'),
            icon: const Icon(Icons.close_rounded, size: 19),
            tooltip: 'Close',
            onPressed: onClose,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

bool _colorListsEqual(List<Color> a, List<Color> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i].toARGB32() != b[i].toARGB32()) {
      return false;
    }
  }
  return true;
}

bool _colorMapsEqual(Map<Color, int> a, Map<Color, int> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final MapEntry<Color, int> entry in a.entries) {
    if (b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}
