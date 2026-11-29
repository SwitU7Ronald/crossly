import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/chart_controller.dart';
import '../models/chart_models.dart';
import '../models/random_pattern_config.dart';
import '../theme/app_theme.dart';
import '../utils/random_pattern_generator.dart';

/// Interactive craft-parametric Random Pattern Generator panel & dialog content.
///
/// Wires pattern structure, border frame, detail level, ground mode, symmetry,
/// motif repeat scale, density, palette, seed, and placement controls directly to
/// [ChartController.randomPatternConfig], while rendering a live theme-aware preview
/// thumbnail via [RandomPatternGenerator.generate].
class RandomPatternPanel extends StatefulWidget {
  const RandomPatternPanel({
    super.key,
    required this.controller,
    this.onClose,
  });

  /// Central chart state controller.
  final ChartController controller;

  /// Optional close callback when presented inside a modal dialog.
  final VoidCallback? onClose;

  @override
  State<RandomPatternPanel> createState() => _RandomPatternPanelState();
}

class _RandomPatternPanelState extends State<RandomPatternPanel> {
  static const int _maxPreviewAxis = 56;
  static const List<int> _densityPresets = <int>[25, 50, 75, 100];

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

  // Memoized preview output to avoid redundant regeneration across unrelated frames.
  RandomPatternConfig? _cachedPreviewConfig;
  int _cachedPreviewRows = 0;
  int _cachedPreviewCols = 0;
  List<Color> _cachedPreviewPalette = const <Color>[];
  List<Color?>? _cachedPreviewCells;

  @override
  void initState() {
    super.initState();
    _snapshotControllerState();
    _seedController = TextEditingController(text: '${_lastConfig.seed}');
    _seedFocusNode = FocusNode()..addListener(_handleSeedFocusChanged);
    widget.controller.addListener(_handleControllerChanged);
  }

  @override
  void didUpdateWidget(covariant RandomPatternPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller.removeListener(_handleControllerChanged);
      widget.controller.addListener(_handleControllerChanged);
      _snapshotControllerState();
      _syncSeedText(_lastConfig.seed);
      _seedError = null;
      _invalidatePreviewCache();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    _seedFocusNode
      ..removeListener(_handleSeedFocusChanged)
      ..dispose();
    _seedController.dispose();
    super.dispose();
  }

  void _snapshotControllerState() {
    final ChartController c = widget.controller;
    _lastConfig = c.randomPatternConfig;
    _lastRows = c.rows;
    _lastColumns = c.columns;
    _lastPaintedCount = c.paintedCount;
    _lastCanUndo = c.canUndo;
    _lastMajorGridInterval = c.majorGridInterval;
    _lastShowGridBorders = c.showGridBorders;
    _lastChartCustomColors = List<Color>.of(c.customColors);
    _lastColorCounts = Map<Color, int>.of(c.colorCounts);
  }

  void _invalidatePreviewCache() {
    _cachedPreviewConfig = null;
    _cachedPreviewCells = null;
  }

  void _handleControllerChanged() {
    final ChartController c = widget.controller;
    final RandomPatternConfig nextConfig = c.randomPatternConfig;
    final bool seedChanged = nextConfig.seed != _lastConfig.seed;
    final bool relevantChanged =
        nextConfig != _lastConfig ||
        c.rows != _lastRows ||
        c.columns != _lastColumns ||
        c.paintedCount != _lastPaintedCount ||
        c.canUndo != _lastCanUndo ||
        c.majorGridInterval != _lastMajorGridInterval ||
        c.showGridBorders != _lastShowGridBorders ||
        !_colorListsEqual(c.customColors, _lastChartCustomColors) ||
        !_colorMapsEqual(c.colorCounts, _lastColorCounts);

    if (!relevantChanged) {
      return;
    }

    final bool clearExternalSeedError = !_isApplyingSeedEdit && seedChanged;
    if (clearExternalSeedError) {
      _syncSeedText(nextConfig.seed);
    }

    _snapshotControllerState();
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
    // Restore canonical valid seed on blur if input is empty or invalid.
    final int activeSeed = widget.controller.randomPatternConfig.seed;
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
      widget.controller.updateRandomPatternConfig(seed: parsed);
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
      widget.controller.updateRandomPatternConfig(seed: parsed);
    } finally {
      _isApplyingSeedEdit = false;
    }
  }

  void _rollNewSeed() {
    _seedFocusNode.unfocus();
    _clearSeedError();
    final int nextSeed = widget.controller.randomizePatternSeed();
    _syncSeedText(nextSeed);
  }

  void _resetDefaults() {
    _seedFocusNode.unfocus();
    _clearSeedError();
    widget.controller.resetRandomPatternConfig();
    _syncSeedText(widget.controller.randomPatternConfig.seed);
  }

  void _generatePattern() {
    _seedFocusNode.unfocus();
    _syncSeedText(widget.controller.randomPatternConfig.seed);
    _clearSeedError();
    widget.controller.generateRandomPattern();
  }

  void _undoLastPattern() {
    _seedFocusNode.unfocus();
    _clearSeedError();
    widget.controller.undo();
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
    final int maxAxis = math.max(chartRows, chartCols);
    final double scale = maxAxis > _maxPreviewAxis
        ? _maxPreviewAxis / maxAxis
        : 1.0;
    return (
      rows: math.max(1, (chartRows * scale).round()).clamp(1, _maxPreviewAxis),
      cols: math.max(1, (chartCols * scale).round()).clamp(1, _maxPreviewAxis),
    );
  }

  List<Color?>? _sampleExistingCellsForPreview(
    ChartController controller,
    int previewRows,
    int previewCols,
  ) {
    final int chartRows = controller.rows;
    final int chartCols = controller.columns;
    final List<Color?> raw = controller.rawCells;
    if (chartRows <= 0 ||
        chartCols <= 0 ||
        raw.length != chartRows * chartCols) {
      return null;
    }
    if (previewRows == chartRows && previewCols == chartCols) {
      return raw;
    }
    final List<Color?> sampled = List<Color?>.filled(
      previewRows * previewCols,
      null,
    );
    for (int r = 0; r < previewRows; r++) {
      final int srcR = ((r * chartRows) ~/ previewRows).clamp(0, chartRows - 1);
      final int dstOffset = r * previewCols;
      final int srcOffset = srcR * chartCols;
      for (int c = 0; c < previewCols; c++) {
        final int srcC = ((c * chartCols) ~/ previewCols).clamp(
          0,
          chartCols - 1,
        );
        sampled[dstOffset + c] = raw[srcOffset + srcC];
      }
    }
    return sampled;
  }

  List<Color?> _resolvePreviewCells({
    required ChartController controller,
    required RandomPatternConfig config,
    required List<Color> palette,
    required int previewRows,
    required int previewCols,
  }) {
    final bool canReuseCache =
        !config.fillEmptyOnly &&
        _cachedPreviewCells != null &&
        _cachedPreviewConfig == config &&
        _cachedPreviewRows == previewRows &&
        _cachedPreviewCols == previewCols &&
        _colorListsEqual(_cachedPreviewPalette, palette);

    if (canReuseCache) {
      return _cachedPreviewCells!;
    }

    final List<Color?>? existingCells = config.fillEmptyOnly
        ? _sampleExistingCellsForPreview(controller, previewRows, previewCols)
        : null;

    final List<Color?> generated = RandomPatternGenerator.generate(
      rows: previewRows,
      columns: previewCols,
      config: config,
      palette: palette,
      existingCells: existingCells,
    );

    if (!config.fillEmptyOnly) {
      _cachedPreviewConfig = config;
      _cachedPreviewRows = previewRows;
      _cachedPreviewCols = previewCols;
      _cachedPreviewPalette = palette;
      _cachedPreviewCells = generated;
    } else {
      _invalidatePreviewCache();
    }

    return generated;
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final ChartController controller = widget.controller;
    final RandomPatternConfig config = controller.randomPatternConfig;
    final bool canGenerate = controller.totalBoxes > 0;

    final List<Color> chartColors = RandomPatternGenerator.deduplicateOpaque(
      controller.colorCounts.keys,
    );
    final List<Color> resolvedPalette = controller.resolveRandomPatternPalette(
      config,
    );

    final ({int rows, int cols}) previewSize = _computePreviewGridSize(
      controller.rows,
      controller.columns,
    );
    final List<Color?> previewCells = _resolvePreviewCells(
      controller: controller,
      config: config,
      palette: resolvedPalette,
      previewRows: previewSize.rows,
      previewCols: previewSize.cols,
    );

    return Column(
      key: const Key('random_pattern_panel'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _PanelHeader(
          onReset: _resetDefaults,
          onClose: _closePanel,
        ),
        const Divider(),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _PreviewSection(
                  chartRows: controller.rows,
                  chartColumns: controller.columns,
                  previewRows: previewSize.rows,
                  previewColumns: previewSize.cols,
                  previewCells: previewCells,
                  config: config,
                  palette: resolvedPalette,
                  majorInterval: controller.majorGridInterval,
                  showGridBorders: controller.showGridBorders,
                  onTapPreview: config.lockSeed ? null : _rollNewSeed,
                ),
                const SizedBox(height: 16),

                _PatternStructureSection(
                  algorithm: config.algorithm,
                  onChanged: (RandomPatternAlgorithm algo) =>
                      controller.updateRandomPatternConfig(algorithm: algo),
                ),
                const SizedBox(height: 14),

                _BorderSection(
                  borderStyle: config.borderStyle,
                  borderThickness: config.borderThickness,
                  onStyleChanged: (PatternBorderStyle style) =>
                      controller.updateRandomPatternConfig(borderStyle: style),
                  onThicknessChanged: (int thickness) => controller
                      .updateRandomPatternConfig(borderThickness: thickness),
                ),
                const SizedBox(height: 14),

                _CraftSegmentedSection<PatternComplexity>(
                  title: 'Detail Level',
                  segmentedKey: const Key('random_pattern_complexity_selector'),
                  value: config.complexity,
                  values: PatternComplexity.values,
                  labelOf: (PatternComplexity item) => item.label,
                  description: config.complexity.description,
                  onChanged: (PatternComplexity complexity) => controller
                      .updateRandomPatternConfig(complexity: complexity),
                ),
                const SizedBox(height: 14),

                _CraftSegmentedSection<PatternGroundMode>(
                  title: 'Ground',
                  segmentedKey: const Key('random_pattern_ground_selector'),
                  value: config.groundMode,
                  values: PatternGroundMode.values,
                  labelOf: (PatternGroundMode item) => item.label,
                  description: config.groundMode.description,
                  onChanged: (PatternGroundMode mode) =>
                      controller.updateRandomPatternConfig(groundMode: mode),
                ),
                const SizedBox(height: 14),

                _SymmetrySection(
                  symmetry: config.symmetry,
                  onChanged: (PatternSymmetry sym) =>
                      controller.updateRandomPatternConfig(symmetry: sym),
                ),
                const SizedBox(height: 14),

                _ScaleSection(
                  config: config,
                  onToggleLink: (bool linked) => controller
                      .updateRandomPatternConfig(linkTileDimensions: linked),
                  onWidthChanged: (int width) =>
                      controller.updateRandomPatternConfig(tileWidth: width),
                  onHeightChanged: (int height) =>
                      controller.updateRandomPatternConfig(tileHeight: height),
                  onHalfDropChanged: (bool halfDrop) => controller
                      .updateRandomPatternConfig(halfDropOffset: halfDrop),
                ),
                const SizedBox(height: 14),

                _DensitySection(
                  density: config.density,
                  presets: _densityPresets,
                  onChanged: (double density) =>
                      controller.updateRandomPatternConfig(density: density),
                ),
                const SizedBox(height: 14),

                _PaletteSection(
                  config: config,
                  chartColors: chartColors,
                  colorCounts: controller.colorCounts,
                  controllerCustomColors: controller.customColors,
                  resolvedPalette: resolvedPalette,
                  onModeChanged: (RandomPatternPaletteMode mode) =>
                      controller.updateRandomPatternConfig(paletteMode: mode),
                  onColorCountChanged: (int count) =>
                      controller.updateRandomPatternConfig(colorCount: count),
                  onToggleCustomColor: controller.toggleRandomPatternColor,
                  onUseChartColors: () =>
                      controller.setRandomPatternCustomColors(chartColors),
                  onClearCustomColors: controller.clearRandomPatternCustomColors,
                ),
                const SizedBox(height: 14),

                _SeedSection(
                  seedController: _seedController,
                  seedFocusNode: _seedFocusNode,
                  seedError: _seedError,
                  lockSeed: config.lockSeed,
                  onSeedChanged: _onSeedChanged,
                  onSeedSubmitted: _onSeedSubmitted,
                  onNewSeed: _rollNewSeed,
                  onLockSeedChanged: (bool locked) =>
                      controller.updateRandomPatternConfig(lockSeed: locked),
                ),
                const SizedBox(height: 14),

                _PlacementSection(
                  fillEmptyOnly: config.fillEmptyOnly,
                  isChartFull:
                      controller.totalBoxes > 0 &&
                      controller.paintedCount >= controller.totalBoxes,
                  onChanged: (bool fillEmptyOnly) => controller
                      .updateRandomPatternConfig(fillEmptyOnly: fillEmptyOnly),
                ),
              ],
            ),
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
                onPressed: controller.canUndo ? _undoLastPattern : null,
                icon: const Icon(Icons.undo_rounded, size: 17),
                label: const Text('Undo'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  key: const Key('random_pattern_generate_button'),
                  onPressed: canGenerate ? _generatePattern : null,
                  icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: const Text('Generate Pattern'),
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
  const _PanelHeader({
    required this.onReset,
    required this.onClose,
  });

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
              'Random Pattern Generator',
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

class _PreviewSection extends StatelessWidget {
  const _PreviewSection({
    required this.chartRows,
    required this.chartColumns,
    required this.previewRows,
    required this.previewColumns,
    required this.previewCells,
    required this.config,
    required this.palette,
    required this.majorInterval,
    required this.showGridBorders,
    required this.onTapPreview,
  });

  final int chartRows;
  final int chartColumns;
  final int previewRows;
  final int previewColumns;
  final List<Color?> previewCells;
  final RandomPatternConfig config;
  final List<Color> palette;
  final MajorGridInterval majorInterval;
  final bool showGridBorders;
  final VoidCallback? onTapPreview;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final int densityPct = (config.density * 100).round();

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Tooltip(
            message: onTapPreview != null
                ? 'Click preview to roll a new seed'
                : 'Seed is locked — unlock to roll a new preview seed',
            child: Semantics(
              button: onTapPreview != null,
              label:
                  'Live pattern preview, $chartRows by $chartColumns boxes, ${config.algorithm.label}',
              child: InkWell(
                key: const Key('random_pattern_preview'),
                onTap: onTapPreview,
                borderRadius: BorderRadius.circular(8),
                mouseCursor: onTapPreview != null
                    ? SystemMouseCursors.click
                    : SystemMouseCursors.basic,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    height: 164,
                    decoration: BoxDecoration(
                      border: Border.all(color: colorScheme.outline),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        CustomPaint(
                          painter: _PatternPreviewPainter(
                            rows: previewRows,
                            columns: previewColumns,
                            cells: previewCells,
                            majorInterval: majorInterval,
                            showGridBorders: showGridBorders,
                            deskColor: colorScheme.surfaceContainerHighest,
                            unpaintedColor: colorScheme.surfaceContainerLowest,
                            minorLineColor: colorScheme.outline.withValues(
                              alpha: 0.75,
                            ),
                            majorLineColor: colorScheme.onSurface.withValues(
                              alpha: 0.4,
                            ),
                            borderColor: colorScheme.onSurface.withValues(
                              alpha: 0.72,
                            ),
                          ),
                        ),
                        Positioned(
                          right: 6,
                          bottom: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.surface.withValues(alpha: 0.88),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: colorScheme.outline),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  config.lockSeed
                                      ? Icons.lock_outline_rounded
                                      : Icons.casino_outlined,
                                  size: 12,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  config.lockSeed ? 'Locked' : 'Tap to shuffle',
                                  style: AppTheme.tabularStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              _StatsBadge(
                label: '$chartRows×$chartColumns',
                tooltip: 'Target chart dimensions (rows × columns)',
              ),
              _StatsBadge(
                label: config.algorithm.label,
                tooltip: 'Pattern structure',
              ),
              _StatsBadge(
                label: config.symmetry == PatternSymmetry.none
                    ? 'No Symmetry'
                    : config.symmetry.label,
                tooltip: 'Motif symmetry',
              ),
              _StatsBadge(
                label: config.borderStyle == PatternBorderStyle.none
                    ? 'No Border'
                    : '${config.borderStyle.label} (${config.borderThickness})',
                tooltip: config.borderStyle == PatternBorderStyle.none
                    ? 'Border frame: None'
                    : 'Border frame: ${config.borderStyle.label}, ${config.borderThickness} ${config.borderThickness == 1 ? 'box' : 'boxes'} wide',
              ),
              _StatsBadge(
                label: config.groundMode.label,
                tooltip: 'Cloth background treatment',
              ),
              _StatsBadge(
                label: '$densityPct%',
                tooltip: 'Stitch density',
              ),
              _StatsBadge(
                label: '#${config.seed}',
                tooltip: 'Deterministic pattern seed',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Text(
                'Active Palette:',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: palette.map((Color color) {
                    final String hex = ChartPalette.toHex(color);
                    final String? name = ChartPalette.nameFor(color);
                    return Tooltip(
                      message: name != null ? '$name ($hex)' : hex,
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(3),
                          border: Border.all(
                            color: colorScheme.onSurface.withValues(
                              alpha: 0.32,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(growable: false),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatsBadge extends StatelessWidget {
  const _StatsBadge({required this.label, this.tooltip});

  final String label;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Widget badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Text(
        label,
        style: AppTheme.tabularStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurface,
        ),
      ),
    );
    if (tooltip == null) {
      return badge;
    }
    return Tooltip(message: tooltip!, child: badge);
  }
}

class _PatternPreviewPainter extends CustomPainter {
  const _PatternPreviewPainter({
    required this.rows,
    required this.columns,
    required this.cells,
    required this.majorInterval,
    required this.showGridBorders,
    required this.deskColor,
    required this.unpaintedColor,
    required this.minorLineColor,
    required this.majorLineColor,
    required this.borderColor,
  });

  final int rows;
  final int columns;
  final List<Color?> cells;
  final MajorGridInterval majorInterval;
  final bool showGridBorders;
  final Color deskColor;
  final Color unpaintedColor;
  final Color minorLineColor;
  final Color majorLineColor;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint deskPaint = Paint()..color = deskColor;
    canvas.drawRect(Offset.zero & size, deskPaint);

    if (rows <= 0 || columns <= 0 || size.isEmpty) {
      return;
    }

    const double padding = 8.0;
    final double availW = math.max(1.0, size.width - padding * 2);
    final double availH = math.max(1.0, size.height - padding * 2);
    final double cellSize = math.min(availW / columns, availH / rows);
    final double gridW = cellSize * columns;
    final double gridH = cellSize * rows;
    final double left = (size.width - gridW) / 2.0;
    final double top = (size.height - gridH) / 2.0;
    final Rect gridRect = Rect.fromLTWH(left, top, gridW, gridH);

    // Subtle elevation shadow beneath chart sheet.
    canvas.drawRect(
      gridRect.shift(const Offset(1.5, 2.0)),
      Paint()..color = const Color(0x18000000),
    );

    // Unpainted cell surface adapting to active Light/Dark theme.
    canvas.drawRect(gridRect, Paint()..color = unpaintedColor);

    // Solid opaque stitch cells.
    final Paint cellPaint = Paint()
      ..style = PaintingStyle.fill
      ..isAntiAlias = false;
    final int expectedLen = rows * columns;
    final int count = math.min(cells.length, expectedLen);
    for (int i = 0; i < count; i++) {
      final Color? color = cells[i];
      if (color == null) {
        continue;
      }
      final int r = i ~/ columns;
      final int c = i % columns;
      cellPaint.color = color;
      canvas.drawRect(
        Rect.fromLTRB(
          left + c * cellSize,
          top + r * cellSize,
          left + (c + 1) * cellSize,
          top + (r + 1) * cellSize,
        ),
        cellPaint,
      );
    }

    final int majorStep = majorInterval.step;

    // Minor box grid lines.
    if (showGridBorders && cellSize >= 3.2) {
      final Paint minorPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = cellSize < 6.0 ? 0.5 : 0.75
        ..isAntiAlias = false
        ..color = minorLineColor;
      final Path minorPath = Path();

      for (int c = 1; c < columns; c++) {
        if (majorStep > 0 && c % majorStep == 0) {
          continue;
        }
        final double x = left + c * cellSize;
        minorPath.moveTo(x, top);
        minorPath.lineTo(x, top + gridH);
      }
      for (int r = 1; r < rows; r++) {
        if (majorStep > 0 && r % majorStep == 0) {
          continue;
        }
        final double y = top + r * cellSize;
        minorPath.moveTo(left, y);
        minorPath.lineTo(left + gridW, y);
      }
      canvas.drawPath(minorPath, minorPaint);
    }

    // Major counting grid lines.
    if (majorStep > 0 && cellSize >= 2.5) {
      final Paint majorPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = cellSize < 6.0 ? 1.0 : 1.35
        ..isAntiAlias = false
        ..color = majorLineColor;
      final Path majorPath = Path();

      for (int c = majorStep; c < columns; c += majorStep) {
        final double x = left + c * cellSize;
        majorPath.moveTo(x, top);
        majorPath.lineTo(x, top + gridH);
      }
      for (int r = majorStep; r < rows; r += majorStep) {
        final double y = top + r * cellSize;
        majorPath.moveTo(left, y);
        majorPath.lineTo(left + gridW, y);
      }
      canvas.drawPath(majorPath, majorPaint);
    }

    // Crisp outer boundary.
    canvas.drawRect(
      gridRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..isAntiAlias = false
        ..color = borderColor,
    );
  }

  @override
  bool shouldRepaint(covariant _PatternPreviewPainter oldDelegate) {
    if (oldDelegate.rows != rows ||
        oldDelegate.columns != columns ||
        oldDelegate.majorInterval != majorInterval ||
        oldDelegate.showGridBorders != showGridBorders ||
        oldDelegate.deskColor != deskColor ||
        oldDelegate.unpaintedColor != unpaintedColor ||
        oldDelegate.minorLineColor != minorLineColor ||
        oldDelegate.majorLineColor != majorLineColor ||
        oldDelegate.borderColor != borderColor) {
      return true;
    }
    if (identical(oldDelegate.cells, cells)) {
      return false;
    }
    if (oldDelegate.cells.length != cells.length) {
      return true;
    }
    for (int i = 0; i < cells.length; i++) {
      if (oldDelegate.cells[i]?.toARGB32() != cells[i]?.toARGB32()) {
        return true;
      }
    }
    return false;
  }
}

class _PatternStructureSection extends StatelessWidget {
  const _PatternStructureSection({
    required this.algorithm,
    required this.onChanged,
  });

  final RandomPatternAlgorithm algorithm;
  final ValueChanged<RandomPatternAlgorithm> onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const _SectionTitle(label: 'Pattern Structure'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: RandomPatternAlgorithm.values.map((
            RandomPatternAlgorithm algo,
          ) {
            return _StyledChoiceChip(
              label: algo.label,
              selected: algo == algorithm,
              onSelected: () => onChanged(algo),
            );
          }).toList(growable: false),
        ),
        const SizedBox(height: 6),
        Text(
          algorithm.description,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _BorderSection extends StatelessWidget {
  const _BorderSection({
    required this.borderStyle,
    required this.borderThickness,
    required this.onStyleChanged,
    required this.onThicknessChanged,
  });

  final PatternBorderStyle borderStyle;
  final int borderThickness;
  final ValueChanged<PatternBorderStyle> onStyleChanged;
  final ValueChanged<int> onThicknessChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool hasBorder = borderStyle != PatternBorderStyle.none;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _SectionTitle(
          label: 'Border Frame',
          trailingText: hasBorder
              ? '$borderThickness ${borderThickness == 1 ? 'box' : 'boxes'}'
              : 'Off',
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: PatternBorderStyle.values.map((PatternBorderStyle style) {
            return _StyledChoiceChip(
              label: style.label,
              selected: style == borderStyle,
              onSelected: () => onStyleChanged(style),
            );
          }).toList(growable: false),
        ),
        const SizedBox(height: 6),
        Text(
          borderStyle.description,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        if (hasBorder) ...<Widget>[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: colorScheme.outline),
            ),
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  Text(
                    'Border Width',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Wrap(
                    key: const Key('random_pattern_border_width_selector'),
                    spacing: 6,
                    runSpacing: 6,
                    children: List<Widget>.generate(
                      RandomPatternConfig.maxBorderWidth -
                          RandomPatternConfig.minBorderWidth +
                          1,
                      (int index) {
                        final int width =
                            RandomPatternConfig.minBorderWidth + index;
                        return Tooltip(
                          message:
                              '$width ${width == 1 ? 'box' : 'boxes'} wide',
                          child: _StyledChoiceChip(
                            label: '$width',
                            selected: borderThickness == width,
                            useTabular: true,
                            onSelected: () => onThicknessChanged(width),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _CraftSegmentedSection<T> extends StatelessWidget {
  const _CraftSegmentedSection({
    required this.title,
    this.segmentedKey,
    required this.value,
    required this.values,
    required this.labelOf,
    required this.description,
    required this.onChanged,
  });

  final String title;
  final Key? segmentedKey;
  final T value;
  final List<T> values;
  final String Function(T item) labelOf;
  final String description;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _SectionTitle(label: title),
        const SizedBox(height: 6),
        SegmentedButton<T>(
          key: segmentedKey,
          showSelectedIcon: false,
          segments: values.map((T item) {
            return ButtonSegment<T>(
              value: item,
              label: Text(
                labelOf(item),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            );
          }).toList(growable: false),
          selected: <T>{value},
          onSelectionChanged: (Set<T> selection) {
            if (selection.isNotEmpty) {
              onChanged(selection.first);
            }
          },
        ),
        const SizedBox(height: 6),
        Text(
          description,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _SymmetrySection extends StatelessWidget {
  const _SymmetrySection({
    required this.symmetry,
    required this.onChanged,
  });

  final PatternSymmetry symmetry;
  final ValueChanged<PatternSymmetry> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const _SectionTitle(label: 'Symmetry'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: PatternSymmetry.values.map((PatternSymmetry sym) {
            return _StyledChoiceChip(
              label: sym.label,
              selected: sym == symmetry,
              onSelected: () => onChanged(sym),
            );
          }).toList(growable: false),
        ),
      ],
    );
  }
}

class _ScaleSection extends StatelessWidget {
  const _ScaleSection({
    required this.config,
    required this.onToggleLink,
    required this.onWidthChanged,
    required this.onHeightChanged,
    required this.onHalfDropChanged,
  });

  final RandomPatternConfig config;
  final ValueChanged<bool> onToggleLink;
  final ValueChanged<int> onWidthChanged;
  final ValueChanged<int> onHeightChanged;
  final ValueChanged<bool> onHalfDropChanged;

  String get _sectionTitle {
    return switch (config.algorithm) {
      RandomPatternAlgorithm.autoMix => 'Motif Scale',
      RandomPatternAlgorithm.starLattice => 'Star Repeat Size',
      RandomPatternAlgorithm.medallion => 'Medallion Scale',
      RandomPatternAlgorithm.folkRunner => 'Runner Repeat Size',
      RandomPatternAlgorithm.bandedTapestry => 'Band Repeat Size',
      RandomPatternAlgorithm.floralRosette => 'Rosette Repeat Size',
      RandomPatternAlgorithm.weaveDraft => 'Draft Repeat',
    };
  }

  String get _widthLabel {
    if (config.linkTileDimensions) {
      return switch (config.algorithm) {
        RandomPatternAlgorithm.medallion => 'Ring Spacing Scale',
        RandomPatternAlgorithm.folkRunner => 'Runner Step (W × H)',
        RandomPatternAlgorithm.bandedTapestry => 'Band Scale (W × H)',
        RandomPatternAlgorithm.floralRosette => 'Rosette Size (W × H)',
        RandomPatternAlgorithm.weaveDraft => 'Warp & Weft Repeat',
        RandomPatternAlgorithm.starLattice => 'Star Tile Size (W × H)',
        RandomPatternAlgorithm.autoMix => 'Motif Size (W × H)',
      };
    }
    return switch (config.algorithm) {
      RandomPatternAlgorithm.medallion => 'Horizontal Scale (Cols)',
      RandomPatternAlgorithm.folkRunner => 'Horizontal Repeat (Cols)',
      RandomPatternAlgorithm.bandedTapestry => 'Motif Repeat Width (Cols)',
      RandomPatternAlgorithm.floralRosette => 'Rosette Width (Cols)',
      RandomPatternAlgorithm.weaveDraft => 'Warp Repeat (Cols)',
      RandomPatternAlgorithm.starLattice => 'Tile Width (Cols)',
      RandomPatternAlgorithm.autoMix => 'Motif Width (Cols)',
    };
  }

  String get _heightLabel {
    return switch (config.algorithm) {
      RandomPatternAlgorithm.medallion => 'Vertical Scale (Rows)',
      RandomPatternAlgorithm.folkRunner => 'Vertical Repeat (Rows)',
      RandomPatternAlgorithm.bandedTapestry => 'Band Height Scale (Rows)',
      RandomPatternAlgorithm.floralRosette => 'Rosette Height (Rows)',
      RandomPatternAlgorithm.weaveDraft => 'Weft Repeat (Rows)',
      RandomPatternAlgorithm.starLattice => 'Tile Height (Rows)',
      RandomPatternAlgorithm.autoMix => 'Motif Height (Rows)',
    };
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool usesTile = config.algorithm.usesTileDimensions;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: _SectionTitle(
                label: _sectionTitle,
                trailingText: usesTile
                    ? '${RandomPatternConfig.minTileSize}–${RandomPatternConfig.maxTileSize} boxes'
                    : null,
              ),
            ),
            if (usesTile) ...<Widget>[
              const SizedBox(width: 8),
              Tooltip(
                message: config.linkTileDimensions
                    ? 'Unlink width and height'
                    : 'Link width and height',
                child: FilterChip(
                  selected: config.linkTileDimensions,
                  onSelected: onToggleLink,
                  avatar: Icon(
                    config.linkTileDimensions
                        ? Icons.link_rounded
                        : Icons.link_off_rounded,
                    size: 15,
                    color: config.linkTileDimensions
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
                  label: Text(
                    config.linkTileDimensions ? 'Linked' : 'Unlinked',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: config.linkTileDimensions
                          ? colorScheme.onPrimaryContainer
                          : colorScheme.onSurface,
                    ),
                  ),
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  selectedColor: colorScheme.primaryContainer,
                  side: BorderSide(
                    color: config.linkTileDimensions
                        ? colorScheme.primary
                        : colorScheme.outline,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        if (!usesTile)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Text(
              'This pattern structure evaluates stitches without a repeat size.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else ...<Widget>[
          _TileDimensionControl(
            label: _widthLabel,
            value: config.tileWidth,
            displayText: config.linkTileDimensions
                ? '${config.tileWidth} × ${config.tileHeight}'
                : '${config.tileWidth} boxes',
            onChanged: onWidthChanged,
          ),
          if (!config.linkTileDimensions) ...<Widget>[
            const SizedBox(height: 6),
            _TileDimensionControl(
              label: _heightLabel,
              value: config.tileHeight,
              displayText: '${config.tileHeight} boxes',
              onChanged: onHeightChanged,
            ),
          ],
          if (config.algorithm.supportsHalfDrop) ...<Widget>[
            const SizedBox(height: 4),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(
                'Half-Drop Offset',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                'Shifts odd motif columns vertically by half a repeat',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              value: config.halfDropOffset,
              onChanged: onHalfDropChanged,
            ),
          ],
        ],
      ],
    );
  }
}

class _TileDimensionControl extends StatelessWidget {
  const _TileDimensionControl({
    required this.label,
    required this.value,
    required this.displayText,
    required this.onChanged,
  });

  final String label;
  final int value;
  final String displayText;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool canDecrement = value > RandomPatternConfig.minTileSize;
    final bool canIncrement = value < RandomPatternConfig.maxTileSize;

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.remove_rounded, size: 16),
                tooltip: 'Decrease $label',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                padding: EdgeInsets.zero,
                onPressed: canDecrement ? () => onChanged(value - 1) : null,
              ),
              Container(
                constraints: const BoxConstraints(minWidth: 58),
                alignment: Alignment.center,
                child: Text(
                  displayText,
                  style: AppTheme.tabularStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.primary,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add_rounded, size: 16),
                tooltip: 'Increase $label',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                padding: EdgeInsets.zero,
                onPressed: canIncrement ? () => onChanged(value + 1) : null,
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            ),
            child: Slider(
              value: value
                  .clamp(
                    RandomPatternConfig.minTileSize,
                    RandomPatternConfig.maxTileSize,
                  )
                  .toDouble(),
              min: RandomPatternConfig.minTileSize.toDouble(),
              max: RandomPatternConfig.maxTileSize.toDouble(),
              divisions:
                  RandomPatternConfig.maxTileSize -
                  RandomPatternConfig.minTileSize,
              onChanged: (double v) => onChanged(v.round()),
            ),
          ),
        ],
      ),
    );
  }
}

class _DensitySection extends StatelessWidget {
  const _DensitySection({
    required this.density,
    required this.presets,
    required this.onChanged,
  });

  final double density;
  final List<int> presets;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final int minPct = (RandomPatternConfig.minDensity * 100).round();
    final int densityPct = (density * 100).round().clamp(minPct, 100);
    final int divisions =
        ((RandomPatternConfig.maxDensity - RandomPatternConfig.minDensity) *
                100)
            .round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Expanded(child: _SectionTitle(label: 'Stitch Density')),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                '$densityPct%',
                style: AppTheme.tabularStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3.5,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7.5),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 15),
          ),
          child: Slider(
            key: const Key('random_pattern_density_slider'),
            value: density.clamp(
              RandomPatternConfig.minDensity,
              RandomPatternConfig.maxDensity,
            ),
            min: RandomPatternConfig.minDensity,
            max: RandomPatternConfig.maxDensity,
            divisions: divisions > 0 ? divisions : null,
            label: '$densityPct%',
            onChanged: onChanged,
          ),
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: presets.map((int pct) {
            return _StyledChoiceChip(
              label: '$pct%',
              selected: densityPct == pct,
              useTabular: true,
              onSelected: () => onChanged(pct / 100.0),
            );
          }).toList(growable: false),
        ),
      ],
    );
  }
}

class _PaletteSection extends StatelessWidget {
  const _PaletteSection({
    required this.config,
    required this.chartColors,
    required this.colorCounts,
    required this.controllerCustomColors,
    required this.resolvedPalette,
    required this.onModeChanged,
    required this.onColorCountChanged,
    required this.onToggleCustomColor,
    required this.onUseChartColors,
    required this.onClearCustomColors,
  });

  final RandomPatternConfig config;
  final List<Color> chartColors;
  final Map<Color, int> colorCounts;
  final List<Color> controllerCustomColors;
  final List<Color> resolvedPalette;
  final ValueChanged<RandomPatternPaletteMode> onModeChanged;
  final ValueChanged<int> onColorCountChanged;
  final ValueChanged<Color> onToggleCustomColor;
  final VoidCallback onUseChartColors;
  final VoidCallback onClearCustomColors;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const _SectionTitle(label: 'Palette'),
        const SizedBox(height: 6),
        SegmentedButton<RandomPatternPaletteMode>(
          key: const Key('random_pattern_palette_selector'),
          showSelectedIcon: false,
          segments: RandomPatternPaletteMode.values.map((
            RandomPatternPaletteMode mode,
          ) {
            return ButtonSegment<RandomPatternPaletteMode>(
              value: mode,
              label: Text(
                mode.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  height: 1.15,
                ),
              ),
            );
          }).toList(growable: false),
          selected: <RandomPatternPaletteMode>{config.paletteMode},
          onSelectionChanged: (Set<RandomPatternPaletteMode> selection) {
            if (selection.isNotEmpty) {
              onModeChanged(selection.first);
            }
          },
        ),
        const SizedBox(height: 10),
        switch (config.paletteMode) {
          RandomPatternPaletteMode.auto => _AutoPaletteControls(
            colorCount: config.colorCount,
            onChanged: onColorCountChanged,
          ),
          RandomPatternPaletteMode.chart => _ChartPaletteStatus(
            chartColors: chartColors,
            colorCounts: colorCounts,
            fallbackPalette: resolvedPalette,
          ),
          RandomPatternPaletteMode.custom => _CustomPaletteControls(
            selectedColors: config.customColors,
            chartColors: chartColors,
            controllerCustomColors: controllerCustomColors,
            onToggleColor: onToggleCustomColor,
            onUseChart: onUseChartColors,
            onClear: onClearCustomColors,
          ),
        },
        if (config.paletteMode != RandomPatternPaletteMode.custom) ...<Widget>[
          const SizedBox(height: 4),
          Text(
            config.paletteMode == RandomPatternPaletteMode.auto
                ? 'Curated craft palette of ${config.colorCount} ${config.colorCount == 1 ? 'shade' : 'shades'} seeded by #${config.seed}.'
                : chartColors.isNotEmpty
                ? 'Uses the ${chartColors.length} active stitch ${chartColors.length == 1 ? 'color' : 'colors'} currently on your chart.'
                : 'Falls back to Auto Palette until you paint stitches on the chart.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _AutoPaletteControls extends StatelessWidget {
  const _AutoPaletteControls({
    required this.colorCount,
    required this.onChanged,
  });

  final int colorCount;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Color Count',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              '$colorCount ${colorCount == 1 ? 'color' : 'colors'}',
              style: AppTheme.tabularStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colorScheme.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: List<Widget>.generate(
            RandomPatternConfig.maxColorCount -
                RandomPatternConfig.minColorCount +
                1,
            (int index) {
              final int count = RandomPatternConfig.minColorCount + index;
              return _StyledChoiceChip(
                label: '$count',
                selected: colorCount == count,
                useTabular: true,
                onSelected: () => onChanged(count),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ChartPaletteStatus extends StatelessWidget {
  const _ChartPaletteStatus({
    required this.chartColors,
    required this.colorCounts,
    required this.fallbackPalette,
  });

  final List<Color> chartColors;
  final Map<Color, int> colorCounts;
  final List<Color> fallbackPalette;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    if (chartColors.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: colorScheme.outline),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(
              Icons.info_outline_rounded,
              size: 16,
              color: colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Your chart has no painted stitches yet. Using ${fallbackPalette.length} Auto Palette fallback colors until stitches are painted.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: chartColors.map((Color color) {
        final String hex = ChartPalette.toHex(color);
        final String name = ChartPalette.nameFor(color) ?? hex;
        final int count = colorCounts[color] ?? 0;
        return Tooltip(
          message: '$name ($hex) • $count stitches',
          child: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: colorScheme.onSurface.withValues(alpha: 0.35),
              ),
            ),
          ),
        );
      }).toList(growable: false),
    );
  }
}

class _CustomPaletteControls extends StatelessWidget {
  const _CustomPaletteControls({
    required this.selectedColors,
    required this.chartColors,
    required this.controllerCustomColors,
    required this.onToggleColor,
    required this.onUseChart,
    required this.onClear,
  });

  final List<Color> selectedColors;
  final List<Color> chartColors;
  final List<Color> controllerCustomColors;
  final ValueChanged<Color> onToggleColor;
  final VoidCallback onUseChart;
  final VoidCallback onClear;

  List<({Color color, String label})> _buildSwatches() {
    final Set<int> seen = <int>{};
    final List<({Color color, String label})> entries =
        <({Color color, String label})>[];

    for (final NamedCraftColor item in ChartPalette.colors) {
      final Color opaque = ChartPalette.forceOpaque(item.color);
      if (seen.add(opaque.toARGB32())) {
        entries.add((color: opaque, label: item.name));
      }
    }
    for (final Color c in controllerCustomColors) {
      final Color opaque = ChartPalette.forceOpaque(c);
      if (seen.add(opaque.toARGB32())) {
        entries.add((
          color: opaque,
          label: ChartPalette.nameFor(opaque) ?? 'Custom',
        ));
      }
    }
    for (final Color c in selectedColors) {
      final Color opaque = ChartPalette.forceOpaque(c);
      if (seen.add(opaque.toARGB32())) {
        entries.add((
          color: opaque,
          label: ChartPalette.nameFor(opaque) ?? 'Selected',
        ));
      }
    }
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final Set<int> selectedArgs = selectedColors
        .map((Color c) => ChartPalette.forceOpaque(c).toARGB32())
        .toSet();
    final List<({Color color, String label})> swatches = _buildSwatches();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                '${selectedColors.length} selected',
                style: AppTheme.tabularStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            TextButton(
              onPressed: chartColors.isNotEmpty ? onUseChart : null,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 28),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('Use Chart'),
            ),
            TextButton(
              onPressed: selectedColors.isNotEmpty ? onClear : null,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 28),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('Clear'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: swatches.map((({Color color, String label}) entry) {
            final bool isSelected = selectedArgs.contains(
              entry.color.toARGB32(),
            );
            final String hex = ChartPalette.toHex(entry.color);
            final Color checkColor = entry.color.computeLuminance() > 0.55
                ? AppTheme.slateInk
                : Colors.white;

            return Tooltip(
              message: '${entry.label} ($hex)',
              child: Semantics(
                button: true,
                selected: isSelected,
                label: '${entry.label} $hex',
                child: InkWell(
                  onTap: () => onToggleColor(entry.color),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: entry.color,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: isSelected
                            ? colorScheme.primary
                            : colorScheme.onSurface.withValues(alpha: 0.28),
                        width: isSelected ? 2.2 : 1.0,
                      ),
                    ),
                    child: isSelected
                        ? Center(
                            child: Icon(
                              Icons.check_rounded,
                              size: 15,
                              color: checkColor,
                            ),
                          )
                        : null,
                  ),
                ),
              ),
            );
          }).toList(growable: false),
        ),
        if (selectedColors.isEmpty) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            'Select 1 or more swatches above (uses Auto Palette while empty).',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _SeedSection extends StatelessWidget {
  const _SeedSection({
    required this.seedController,
    required this.seedFocusNode,
    required this.seedError,
    required this.lockSeed,
    required this.onSeedChanged,
    required this.onSeedSubmitted,
    required this.onNewSeed,
    required this.onLockSeedChanged,
  });

  final TextEditingController seedController;
  final FocusNode seedFocusNode;
  final String? seedError;
  final bool lockSeed;
  final ValueChanged<String> onSeedChanged;
  final ValueChanged<String> onSeedSubmitted;
  final VoidCallback onNewSeed;
  final ValueChanged<bool> onLockSeedChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const _SectionTitle(label: 'Reproducibility & Seed'),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: TextField(
                key: const Key('random_pattern_seed_input'),
                controller: seedController,
                focusNode: seedFocusNode,
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                style: AppTheme.tabularStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurface,
                ),
                decoration: InputDecoration(
                  labelText:
                      'Seed (${RandomPatternConfig.minSeed}–${RandomPatternConfig.maxSeed})',
                  errorText: seedError,
                  errorMaxLines: 2,
                ),
                onChanged: onSeedChanged,
                onSubmitted: onSeedSubmitted,
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 40,
              child: OutlinedButton.icon(
                key: const Key('random_pattern_new_seed_button'),
                onPressed: onNewSeed,
                icon: const Icon(Icons.casino_outlined, size: 17),
                label: const Text('New Seed'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        SwitchListTile.adaptive(
          key: const Key('random_pattern_lock_seed_switch'),
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(
            'Lock Seed',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            'When locked, Generate keeps this exact seed',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          value: lockSeed,
          onChanged: onLockSeedChanged,
        ),
      ],
    );
  }
}

class _PlacementSection extends StatelessWidget {
  const _PlacementSection({
    required this.fillEmptyOnly,
    required this.isChartFull,
    required this.onChanged,
  });

  final bool fillEmptyOnly;
  final bool isChartFull;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const _SectionTitle(label: 'Placement Target'),
        const SizedBox(height: 6),
        SegmentedButton<bool>(
          key: const Key('random_pattern_placement_selector'),
          showSelectedIcon: false,
          segments: const <ButtonSegment<bool>>[
            ButtonSegment<bool>(
              value: false,
              label: Text(
                'Replace Chart',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ButtonSegment<bool>(
              value: true,
              label: Text(
                'Fill Empty Only',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          selected: <bool>{fillEmptyOnly},
          onSelectionChanged: (Set<bool> selection) {
            if (selection.isNotEmpty) {
              onChanged(selection.first);
            }
          },
        ),
        const SizedBox(height: 6),
        Text(
          fillEmptyOnly
              ? (isChartFull
                    ? 'Keeps existing stitches (chart currently has no empty boxes).'
                    : 'Keeps existing stitches and fills unpainted boxes only.')
              : 'Replaces the current grid pattern (Undo is always supported).',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.label, this.trailingText});

  final String label;
  final String? trailingText;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    return Row(
      children: <Widget>[
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (trailingText != null) ...<Widget>[
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              trailingText!,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.tabularStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _StyledChoiceChip extends StatelessWidget {
  const _StyledChoiceChip({
    required this.label,
    required this.selected,
    required this.onSelected,
    this.useTabular = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;
  final bool useTabular;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color textColor = selected
        ? colorScheme.onPrimaryContainer
        : colorScheme.onSurface;
    final TextStyle labelStyle = useTabular
        ? AppTheme.tabularStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: textColor,
          )
        : TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: textColor,
          );

    return ChoiceChip(
      label: Text(label, style: labelStyle),
      selected: selected,
      onSelected: (_) => onSelected(),
      showCheckmark: false,
      selectedColor: colorScheme.primaryContainer,
      backgroundColor: colorScheme.surfaceContainerLowest,
      side: BorderSide(
        color: selected ? colorScheme.primary : colorScheme.outline,
      ),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
