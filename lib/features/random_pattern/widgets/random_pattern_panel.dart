import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/utils/color_utils.dart';
import '../../../core/utils/responsive_layout.dart';
import '../../../core/widgets/adaptive_dialog.dart';
import '../../../core/widgets/adaptive_scrollbar.dart';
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
      return RandomPatternPanel(
        patternRepository: patternRepository,
        chartRepository: chartRepository,
        paletteRepository: paletteRepository,
        onClose: () => Navigator.of(dialogContext).pop(),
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

  /// Convenience static presenter delegating to [showRandomPatternDialog].
  static Future<void> show(
    BuildContext context, {
    required RandomPatternRepository patternRepository,
    required ChartCanvasRepository chartRepository,
    required ColorPaletteRepository paletteRepository,
  }) {
    return showRandomPatternDialog(
      context,
      patternRepository: patternRepository,
      chartRepository: chartRepository,
      paletteRepository: paletteRepository,
    );
  }

  final RandomPatternRepository patternRepository;
  final ChartCanvasRepository chartRepository;
  final ColorPaletteRepository paletteRepository;

  /// Optional close callback when presented inside a modal dialog.
  final VoidCallback? onClose;

  @override
  State<RandomPatternPanel> createState() => _RandomPatternPanelState();
}

enum _GeneratorMode {
  pattern('Pattern', 'Create procedural motifs & weaves'),
  text('Text', 'Create multi-line pixel & cross-stitch lettering');

  const _GeneratorMode(this.label, this.description);
  final String label;
  final String description;
}

enum _GeneratorTab {
  style('Design', 'Design', Icons.style_rounded),
  layout('Layout & Border', 'Layout', Icons.grid_view_rounded),
  colors('Colors', 'Colors', Icons.palette_rounded);

  const _GeneratorTab(this.label, this.shortLabel, this.icon);
  final String label;
  final String shortLabel;
  final IconData icon;
}

class _RandomPatternPanelState extends State<RandomPatternPanel> {
  _GeneratorTab _selectedTab = _GeneratorTab.style;
  RandomPatternAlgorithm _lastPatternAlgorithm = RandomPatternAlgorithm.autoMix;

  late final TextEditingController _seedController;
  late final FocusNode _seedFocusNode;
  late final TextEditingController _customTextController;
  late final FocusNode _customTextFocusNode;

  late final ScrollController _narrowScrollController;
  late final ScrollController _previewScrollController;
  late final Map<_GeneratorTab, ScrollController> _tabScrollControllers;

  late RandomPatternConfig _lastConfig;
  late int _lastRows;
  late int _lastColumns;
  late int _lastPaintedCount;
  late bool _lastCanUndo;
  late bool _lastCanRedo;
  late MajorGridInterval _lastMajorGridInterval;
  late bool _lastShowGridBorders;
  late List<Color> _lastChartCustomColors;
  late Map<Color, int> _lastColorCounts;

  String? _seedError;
  final bool _isApplyingSeedEdit = false;
  bool _isApplyingCustomTextEdit = false;

  late List<int> _seedHistory;
  int _seedHistoryIndex = 0;

  RandomPatternConfig? _cachedPreviewConfig;
  int _cachedPreviewRows = 0;
  int _cachedPreviewCols = 0;
  List<Color> _cachedPreviewPalette = const <Color>[];
  List<Color?>? _cachedExistingCells;
  List<Color?>? _cachedPreviewCells;

  @override
  void initState() {
    super.initState();
    _snapshotState();
    _seedHistory = <int>[_lastConfig.seed];
    _seedHistoryIndex = 0;
    _seedController = TextEditingController(text: '${_lastConfig.seed}');
    _seedFocusNode = FocusNode()..addListener(_handleSeedFocusChanged);
    _customTextController = TextEditingController(text: _lastConfig.customText);
    _customTextFocusNode = FocusNode();
    _narrowScrollController = ScrollController();
    _previewScrollController = ScrollController();
    _tabScrollControllers = <_GeneratorTab, ScrollController>{
      for (final _GeneratorTab tab in _GeneratorTab.values)
        tab: ScrollController(),
    };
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
      _syncCustomText(_lastConfig.customText);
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
    _customTextFocusNode.dispose();
    _customTextController.dispose();
    _narrowScrollController.dispose();
    _previewScrollController.dispose();
    for (final ScrollController controller in _tabScrollControllers.values) {
      controller.dispose();
    }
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
    _lastCanRedo = chart.canRedo;
    _lastMajorGridInterval = chart.majorGridInterval;
    _lastShowGridBorders = chart.showGridBorders;
    _lastChartCustomColors = List<Color>.of(
      widget.paletteRepository.customColors,
    );
    _lastColorCounts = Map<Color, int>.of(chart.colorCounts);
  }

  void _invalidatePreviewCache() {
    _cachedPreviewConfig = null;
    _cachedExistingCells = null;
    _cachedPreviewCells = null;
  }

  void _handleSourcesChanged() {
    final ChartCanvasRepository chart = widget.chartRepository;
    final RandomPatternConfig nextConfig = widget.patternRepository.config;
    final bool seedChanged = nextConfig.seed != _lastConfig.seed;
    final bool customTextChanged =
        nextConfig.customText != _lastConfig.customText;
    final bool relevantChanged =
        nextConfig != _lastConfig ||
        chart.rows != _lastRows ||
        chart.columns != _lastColumns ||
        chart.paintedCount != _lastPaintedCount ||
        chart.canUndo != _lastCanUndo ||
        chart.canRedo != _lastCanRedo ||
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
    if (!_isApplyingCustomTextEdit && customTextChanged) {
      _syncCustomText(nextConfig.customText);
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

  void _syncCustomText(String customText) {
    if (_customTextController.text == customText) {
      return;
    }
    _customTextController.value = TextEditingValue(
      text: customText,
      selection: TextSelection.collapsed(offset: customText.length),
    );
  }

  void _unfocusInputs() {
    _seedFocusNode.unfocus();
    _customTextFocusNode.unfocus();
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

  void _onCustomTextChanged(String value) {
    _isApplyingCustomTextEdit = true;
    try {
      widget.patternRepository.updateConfig(customText: value);
    } finally {
      _isApplyingCustomTextEdit = false;
    }
  }

  bool get _canUndoPreviewSeed =>
      !widget.patternRepository.config.lockSeed && _seedHistoryIndex > 0;

  bool get _canRedoPreviewSeed =>
      !widget.patternRepository.config.lockSeed &&
      _seedHistoryIndex < _seedHistory.length - 1;

  void _undoPreviewSeed() {
    if (!_canUndoPreviewSeed) return;
    _unfocusInputs();
    _clearSeedError();
    _seedHistoryIndex--;
    final int targetSeed = _seedHistory[_seedHistoryIndex];
    widget.patternRepository.updateConfig(seed: targetSeed);
    _syncSeedText(targetSeed);
  }

  void _redoPreviewSeed() {
    if (!_canRedoPreviewSeed) return;
    _unfocusInputs();
    _clearSeedError();
    _seedHistoryIndex++;
    final int targetSeed = _seedHistory[_seedHistoryIndex];
    widget.patternRepository.updateConfig(seed: targetSeed);
    _syncSeedText(targetSeed);
  }

  void _rollNewSeed() {
    _unfocusInputs();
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
    _unfocusInputs();
    _clearSeedError();
    widget.patternRepository.resetConfig();
    final RandomPatternConfig next = widget.patternRepository.config;
    _syncSeedText(next.seed);
    _syncCustomText(next.customText);
  }

  void _generatePattern() {
    _unfocusInputs();
    _syncSeedText(widget.patternRepository.config.seed);
    _clearSeedError();
    widget.patternRepository.generateForChart(widget.chartRepository);
  }

  void _undoLastPattern() {
    _unfocusInputs();
    _clearSeedError();
    widget.chartRepository.undo();
  }

  void _redoLastPattern() {
    _unfocusInputs();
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

    final bool existingCellsMatch = !config.fillEmptyOnly
        ? _cachedExistingCells == null
        : (_cachedExistingCells != null &&
              _nullableColorListsEqual(_cachedExistingCells!, chart.rawCells));

    final bool canReuseCache =
        _cachedPreviewCells != null &&
        _cachedPreviewConfig == config &&
        _cachedPreviewRows == chartRows &&
        _cachedPreviewCols == chartCols &&
        existingCellsMatch &&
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

    _cachedPreviewConfig = config;
    _cachedPreviewRows = chartRows;
    _cachedPreviewCols = chartCols;
    _cachedPreviewPalette = List<Color>.of(palette);
    _cachedExistingCells = config.fillEmptyOnly
        ? List<Color?>.of(chart.rawCells)
        : null;
    _cachedPreviewCells = fullResCells;

    return fullResCells;
  }

  Widget _buildModeSelector(
    RandomPatternConfig config,
    RandomPatternRepository pattern,
  ) {
    final bool isText = config.algorithm == RandomPatternAlgorithm.textPattern;
    return SegmentedButton<_GeneratorMode>(
      key: const Key('random_pattern_mode_selector'),
      showSelectedIcon: false,
      segments: _GeneratorMode.values
          .map(
            (_GeneratorMode mode) => ButtonSegment<_GeneratorMode>(
              value: mode,
              label: Text(mode.label),
              icon: Icon(
                mode == _GeneratorMode.text
                    ? Icons.text_fields_rounded
                    : Icons.auto_awesome_rounded,
                size: 16,
              ),
            ),
          )
          .toList(growable: false),
      selected: <_GeneratorMode>{
        isText ? _GeneratorMode.text : _GeneratorMode.pattern,
      },
      onSelectionChanged: (Set<_GeneratorMode> selected) {
        final _GeneratorMode mode = selected.first;
        if (mode == _GeneratorMode.text) {
          if (config.algorithm != RandomPatternAlgorithm.textPattern) {
            _lastPatternAlgorithm = config.algorithm;
          }
          pattern.updateConfig(algorithm: RandomPatternAlgorithm.textPattern);
        } else {
          pattern.updateConfig(algorithm: _lastPatternAlgorithm);
        }
      },
    );
  }

  Widget _buildTabSelector(double availableWidth, bool useTouch) {
    final double scaledLabelSize = MediaQuery.textScalerOf(context).scale(13.0);
    final bool showIcons = availableWidth >= 430.0 && scaledLabelSize <= 16.0;
    final bool useShortColors =
        availableWidth < 400.0 ||
        (availableWidth < 470.0 && scaledLabelSize > 14.5);
    final double targetHeight = useTouch
        ? ResponsiveLayout.minTouchTargetSize
        : 38.0;

    return SegmentedButton<_GeneratorTab>(
      key: const Key('generator_tab_selector'),
      showSelectedIcon: false,
      style: ButtonStyle(
        minimumSize: WidgetStatePropertyAll<Size>(Size(0, targetHeight)),
        padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
          EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        ),
        tapTargetSize: useTouch
            ? MaterialTapTargetSize.padded
            : MaterialTapTargetSize.shrinkWrap,
        visualDensity: useTouch
            ? VisualDensity.standard
            : VisualDensity.compact,
      ),
      segments: _GeneratorTab.values
          .map(
            (_GeneratorTab tab) => ButtonSegment<_GeneratorTab>(
              value: tab,
              icon: showIcons ? Icon(tab.icon, size: 16) : null,
              label: Text(
                useShortColors ? tab.shortLabel : tab.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(growable: false),
      selected: <_GeneratorTab>{_selectedTab},
      onSelectionChanged: (Set<_GeneratorTab> selection) {
        if (selection.isEmpty) return;
        _unfocusInputs();
        setState(() {
          _selectedTab = selection.first;
        });
      },
    );
  }

  Widget _buildPreviewShuffleControls(
    RandomPatternConfig config,
    bool useTouch,
  ) {
    final double targetHeight = ResponsiveLayout.interactiveTargetSize(
      context,
      desktopSize: 38.0,
    );
    return Row(
      children: <Widget>[
        Tooltip(
          message: 'Previous preview',
          child: IconButton.outlined(
            onPressed: _canUndoPreviewSeed ? _undoPreviewSeed : null,
            constraints: BoxConstraints(
              minWidth: targetHeight,
              minHeight: targetHeight,
            ),
            padding: EdgeInsets.zero,
            icon: const Icon(Icons.undo_rounded, size: 18),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: config.lockSeed ? null : _rollNewSeed,
            style: OutlinedButton.styleFrom(
              minimumSize: Size(0, targetHeight),
              tapTargetSize: useTouch
                  ? MaterialTapTargetSize.padded
                  : MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(Icons.casino_rounded, size: 17),
            label: const Text(
              'Generate',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Tooltip(
          message: 'Next preview',
          child: IconButton.outlined(
            onPressed: _canRedoPreviewSeed ? _redoPreviewSeed : null,
            constraints: BoxConstraints(
              minWidth: targetHeight,
              minHeight: targetHeight,
            ),
            padding: EdgeInsets.zero,
            icon: const Icon(Icons.redo_rounded, size: 18),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildTabSections({
    required RandomPatternConfig config,
    required ChartCanvasRepository chart,
    required RandomPatternRepository pattern,
    required List<Color> chartColors,
    required List<Color> resolvedPalette,
  }) {
    return switch (_selectedTab) {
      _GeneratorTab.style => <Widget>[
        if (config.algorithm == RandomPatternAlgorithm.textPattern) ...<Widget>[
          TextField(
            key: const Key('random_pattern_text_input'),
            controller: _customTextController,
            focusNode: _customTextFocusNode,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Pattern Text (Multi-line)',
              hintText: 'Enter text (press Enter for new line)',
              border: OutlineInputBorder(),
              alignLabelWithHint: true,
            ),
            onChanged: _onCustomTextChanged,
          ),
          const SizedBox(height: 14),
          CraftSegmentedSection<PatternTextAlign>(
            title: 'Text Alignment',
            segmentedKey: const Key('random_pattern_text_align_selector'),
            value: config.textAlign,
            values: PatternTextAlign.values,
            labelOf: (PatternTextAlign align) => align.label,
            description: 'Horizontal alignment of each line inside the chart',
            onChanged: (PatternTextAlign align) =>
                pattern.updateConfig(textAlign: align),
          ),
        ] else ...<Widget>[
          PatternStructureSection(
            algorithm: config.algorithm,
            onChanged: (RandomPatternAlgorithm algo) {
              _lastPatternAlgorithm = algo;
              pattern.updateConfig(algorithm: algo);
            },
          ),
          const SizedBox(height: 14),
          CraftSegmentedSection<PatternComplexity>(
            title: 'Detail Level',
            segmentedKey: const Key('random_pattern_complexity_selector'),
            value: config.complexity,
            values: PatternComplexity.values,
            labelOf: (PatternComplexity item) => item.label,
            description: config.complexity.description,
            onChanged: (PatternComplexity complexity) =>
                pattern.updateConfig(complexity: complexity),
          ),
        ],
        if (config.algorithm != RandomPatternAlgorithm.textPattern) ...<Widget>[
          const SizedBox(height: 14),
          PatternSymmetrySection(
            symmetry: config.symmetry,
            onChanged: (PatternSymmetry sym) =>
                pattern.updateConfig(symmetry: sym),
          ),
          const SizedBox(height: 14),
          PatternDesignSlidersSection(
            config: config,
            onScaleChanged: (int size) => pattern.updateConfig(tileWidth: size),
            onHeightChanged: (int height) =>
                pattern.updateConfig(tileHeight: height),
            onDensityChanged: (double density) =>
                pattern.updateConfig(density: density),
            onBorderThicknessChanged: (int thickness) =>
                pattern.updateConfig(borderThickness: thickness),
          ),
        ],
      ],
      _GeneratorTab.layout => <Widget>[
        if (config.algorithm == RandomPatternAlgorithm.textPattern) ...<Widget>[
          _TextIntSliderSection(
            title: 'Text Scale',
            valueLabel: '${config.textScale}×',
            value: config.textScale,
            min: RandomPatternConfig.minTextScale,
            max: RandomPatternConfig.maxTextScale,
            onChanged: (int v) => pattern.updateConfig(textScale: v),
          ),
          const SizedBox(height: 10),
          _TextIntSliderSection(
            title: 'Letter Spacing',
            valueLabel:
                '${config.textLetterSpacing} box${config.textLetterSpacing == 1 ? '' : 'es'}',
            value: config.textLetterSpacing,
            min: RandomPatternConfig.minTextLetterSpacing,
            max: RandomPatternConfig.maxTextLetterSpacing,
            onChanged: (int v) => pattern.updateConfig(textLetterSpacing: v),
          ),
          const SizedBox(height: 10),
          _TextIntSliderSection(
            title: 'Line Spacing',
            valueLabel:
                '${config.textLineSpacing} box${config.textLineSpacing == 1 ? '' : 'es'}',
            value: config.textLineSpacing,
            min: RandomPatternConfig.minTextLineSpacing,
            max: RandomPatternConfig.maxTextLineSpacing,
            onChanged: (int v) => pattern.updateConfig(textLineSpacing: v),
          ),
          const SizedBox(height: 14),
        ],
        PatternBorderSection(
          borderStyle: config.borderStyle,
          borderThickness: config.borderThickness,
          onStyleChanged: (PatternBorderStyle style) =>
              pattern.updateConfig(borderStyle: style),
          onThicknessChanged: (int thickness) =>
              pattern.updateConfig(borderThickness: thickness),
        ),
      ],
      _GeneratorTab.colors => <Widget>[
        PatternPaletteSection(
          config: config,
          chartColors: chartColors,
          colorCounts: chart.colorCounts,
          controllerCustomColors: widget.paletteRepository.customColors,
          resolvedPalette: resolvedPalette,
          onModeChanged: (RandomPatternPaletteMode mode) =>
              pattern.updateConfig(paletteMode: mode),
          onColorCountChanged: (int count) =>
              pattern.updateConfig(colorCount: count),
          onToggleCustomColor: pattern.toggleCustomColor,
          onUseChartColors: () => pattern.setCustomColors(chartColors),
          onClearCustomColors: pattern.clearCustomColors,
        ),
      ],
    };
  }

  Widget _buildFooterBar({
    required ChartCanvasRepository chart,
    required bool canGenerate,
    required bool useTouch,
  }) {
    final double targetHeight = ResponsiveLayout.interactiveTargetSize(
      context,
      desktopSize: 40.0,
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool compactButtons = constraints.maxWidth < 440.0;

        final Widget undoAction = compactButtons
            ? Tooltip(
                message: 'Undo last generated pattern',
                child: IconButton.outlined(
                  onPressed: chart.canUndo ? _undoLastPattern : null,
                  constraints: BoxConstraints(
                    minWidth: targetHeight,
                    minHeight: targetHeight,
                  ),
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.undo_rounded, size: 19),
                ),
              )
            : TextButton.icon(
                onPressed: chart.canUndo ? _undoLastPattern : null,
                style: TextButton.styleFrom(
                  minimumSize: Size(0, targetHeight),
                  tapTargetSize: useTouch
                      ? MaterialTapTargetSize.padded
                      : MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.undo_rounded, size: 17),
                label: const Text('Undo'),
              );

        final Widget redoAction = compactButtons
            ? Tooltip(
                message: 'Redo pattern',
                child: IconButton.outlined(
                  onPressed: chart.canRedo ? _redoLastPattern : null,
                  constraints: BoxConstraints(
                    minWidth: targetHeight,
                    minHeight: targetHeight,
                  ),
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.redo_rounded, size: 19),
                ),
              )
            : TextButton.icon(
                onPressed: chart.canRedo ? _redoLastPattern : null,
                style: TextButton.styleFrom(
                  minimumSize: Size(0, targetHeight),
                  tapTargetSize: useTouch
                      ? MaterialTapTargetSize.padded
                      : MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.redo_rounded, size: 17),
                label: const Text('Redo'),
              );

        return Row(
          children: <Widget>[
            undoAction,
            SizedBox(width: compactButtons ? 6 : 4),
            redoAction,
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                key: const Key('random_pattern_generate_button'),
                onPressed: canGenerate ? _generatePattern : null,
                style: FilledButton.styleFrom(
                  minimumSize: Size(0, targetHeight),
                  padding: EdgeInsets.symmetric(
                    horizontal: compactButtons ? 12 : 16,
                  ),
                  tapTargetSize: useTouch
                      ? MaterialTapTargetSize.padded
                      : MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                label: const Text(
                  'Apply to Canvas',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool useTouch = ResponsiveLayout.useCompactTouchTargets(context);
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
    const VoidCallback? onTapPreview = null;

    return AdaptiveDialog(
      key: const Key('random_pattern_panel'),
      title: 'Pattern Generator',
      leadingIcon: Icons.auto_awesome_rounded,
      leadingIconColor: colorScheme.primary,
      maxWidth: 880.0,
      maxHeight: 760.0,
      scrollable: false,
      bodyPadding: EdgeInsets.zero,
      closeButtonKey: const Key('random_pattern_close_button'),
      onClose: _closePanel,
      headerTrailing: TextButton(
        key: const Key('random_pattern_reset_button'),
        onPressed: _resetDefaults,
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
      footer: _buildFooterBar(
        chart: chart,
        canGenerate: canGenerate,
        useTouch: useTouch,
      ),
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool hasBoundedHeight = constraints.maxHeight.isFinite;
          final bool isSplit =
              hasBoundedHeight &&
              constraints.maxWidth >= 720.0 &&
              constraints.maxHeight >= 220.0;

          if (isSplit) {
            final double previewPaneWidth = (constraints.maxWidth * 0.385)
                .clamp(260.0, 350.0);
            final double previewHeight = (constraints.maxHeight * 0.46).clamp(
              112.0,
              260.0,
            );
            final double panePadding = constraints.maxHeight < 340.0
                ? 12.0
                : 16.0;
            final double rightPaneWidth = math.max(
              0.0,
              constraints.maxWidth - previewPaneWidth - 1.0,
            );

            return SizedBox(
              height: constraints.maxHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SizedBox(
                    width: previewPaneWidth,
                    child: AdaptiveScrollView(
                      controller: _previewScrollController,
                      padding: EdgeInsets.all(panePadding),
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
                            previewHeight: previewHeight,
                            onTapPreview: onTapPreview,
                          ),
                          const SizedBox(height: 10),
                          _buildPreviewShuffleControls(config, useTouch),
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
                          padding: EdgeInsets.fromLTRB(
                            panePadding,
                            12,
                            panePadding,
                            0,
                          ),
                          child: _buildModeSelector(config, pattern),
                        ),
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            panePadding,
                            10,
                            panePadding,
                            10,
                          ),
                          child: _buildTabSelector(
                            math.max(0.0, rightPaneWidth - panePadding * 2),
                            useTouch,
                          ),
                        ),
                        const Divider(height: 1),
                        Expanded(
                          child: AdaptiveScrollView(
                            key: ValueKey<_GeneratorTab>(_selectedTab),
                            controller: _tabScrollControllers[_selectedTab],
                            padding: EdgeInsets.fromLTRB(
                              panePadding,
                              14,
                              panePadding,
                              16,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: _buildTabSections(
                                config: config,
                                chart: chart,
                                pattern: pattern,
                                chartColors: chartColors,
                                resolvedPalette: resolvedPalette,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }

          final double pad = constraints.maxWidth < 430.0 ? 12.0 : 16.0;
          final double contentWidth = math.max(
            0.0,
            constraints.maxWidth - pad * 2,
          );
          final double previewHeight = hasBoundedHeight
              ? (constraints.maxHeight * 0.34).clamp(108.0, 164.0)
              : 108.0;

          final Widget singleColumnContent = Column(
            mainAxisSize: MainAxisSize.min,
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
                previewHeight: previewHeight,
                onTapPreview: onTapPreview,
              ),
              const SizedBox(height: 10),
              _buildPreviewShuffleControls(config, useTouch),
              const SizedBox(height: 12),
              _buildModeSelector(config, pattern),
              const SizedBox(height: 10),
              _buildTabSelector(contentWidth, useTouch),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),
              ..._buildTabSections(
                config: config,
                chart: chart,
                pattern: pattern,
                chartColors: chartColors,
                resolvedPalette: resolvedPalette,
              ),
            ],
          );

          if (!hasBoundedHeight) {
            return Padding(
              padding: EdgeInsets.all(pad),
              child: singleColumnContent,
            );
          }

          return AdaptiveScrollView(
            controller: _narrowScrollController,
            padding: EdgeInsets.fromLTRB(pad, 12, pad, 16),
            child: singleColumnContent,
          );
        },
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

bool _nullableColorListsEqual(List<Color?> a, List<Color?> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i]?.toARGB32() != b[i]?.toARGB32()) {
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

class _TextIntSliderSection extends StatefulWidget {
  const _TextIntSliderSection({
    required this.title,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String title;
  final String valueLabel;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  State<_TextIntSliderSection> createState() => _TextIntSliderSectionState();
}

class _TextIntSliderSectionState extends State<_TextIntSliderSection> {
  double? _dragValue;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final double sliderValue = (_dragValue ?? widget.value.toDouble()).clamp(
      widget.min.toDouble(),
      widget.max.toDouble(),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Expanded(child: PatternSectionTitle(label: widget.title)),
            const SizedBox(width: 8),
            Text(
              widget.valueLabel,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        Slider(
          value: sliderValue,
          min: widget.min.toDouble(),
          max: widget.max.toDouble(),
          onChanged: (double v) {
            setState(() {
              _dragValue = v;
            });
            final int rounded = v.round();
            if (rounded != widget.value) {
              widget.onChanged(rounded);
            }
          },
          onChangeEnd: (double v) {
            setState(() {
              _dragValue = null;
            });
            widget.onChanged(v.round());
          },
        ),
      ],
    );
  }
}
