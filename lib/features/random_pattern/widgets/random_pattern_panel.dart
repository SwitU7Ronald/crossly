import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/utils/color_utils.dart';
import '../../../core/utils/responsive_layout.dart';
import '../../../core/widgets/adaptive_dialog.dart';
import '../../../core/widgets/adaptive_scrollbar.dart';
import '../../../core/widgets/responsive_segmented_control.dart';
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
  bool? initialTextMode,
}) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) {
      return RandomPatternPanel(
        patternRepository: patternRepository,
        chartRepository: chartRepository,
        paletteRepository: paletteRepository,
        initialTextMode: initialTextMode,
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
    this.initialTextMode,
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
  final bool? initialTextMode;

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
  structure('Structure', 'Motifs', Icons.widgets_rounded),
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

  bool _isApplyingCustomTextEdit = false;

  late List<RandomPatternConfig> _seedHistory;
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
    if (_lastConfig.algorithm != RandomPatternAlgorithm.textPattern) {
      _lastPatternAlgorithm = _lastConfig.algorithm;
    }
    if (widget.initialTextMode == true &&
        _lastConfig.algorithm != RandomPatternAlgorithm.textPattern) {
      widget.patternRepository.updateConfig(
        algorithm: RandomPatternAlgorithm.textPattern,
      );
      _snapshotState();
    } else if (widget.initialTextMode == false &&
        _lastConfig.algorithm == RandomPatternAlgorithm.textPattern) {
      widget.patternRepository.updateConfig(algorithm: _lastPatternAlgorithm);
      _snapshotState();
    }
    _seedHistory = <RandomPatternConfig>[_lastConfig];
    _seedHistoryIndex = 0;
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
      if (_lastConfig.algorithm != RandomPatternAlgorithm.textPattern) {
        _lastPatternAlgorithm = _lastConfig.algorithm;
      }
      _seedHistory = <RandomPatternConfig>[_lastConfig];
      _seedHistoryIndex = 0;
      _syncCustomText(_lastConfig.customText);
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

    if (!_isApplyingCustomTextEdit && customTextChanged) {
      _syncCustomText(nextConfig.customText);
    }

    _snapshotState();
    if (mounted) {
      setState(() {});
    }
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
    _customTextFocusNode.unfocus();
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
    _seedHistoryIndex--;
    widget.patternRepository.setConfig(_seedHistory[_seedHistoryIndex]);
  }

  void _redoPreviewSeed() {
    if (!_canRedoPreviewSeed) return;
    _unfocusInputs();
    _seedHistoryIndex++;
    widget.patternRepository.setConfig(_seedHistory[_seedHistoryIndex]);
  }

  void _pushSeedHistory(RandomPatternConfig config) {
    if (_seedHistoryIndex < _seedHistory.length - 1) {
      _seedHistory = _seedHistory.sublist(0, _seedHistoryIndex + 1);
    }
    _seedHistory.add(config);
    _seedHistoryIndex = _seedHistory.length - 1;
  }

  void _rollNewSeed() {
    _unfocusInputs();
    final RandomPatternRepository pattern = widget.patternRepository;
    if (pattern.config.algorithm == RandomPatternAlgorithm.autoMix) {
      pattern.rotateAutoCraftSeed(randomStep: true);
    } else {
      pattern.randomizeSeed();
    }
    _pushSeedHistory(pattern.config);
  }

  void _selectAlgorithm(RandomPatternAlgorithm algo) {
    _unfocusInputs();
    _lastPatternAlgorithm = algo;
    final RandomPatternRepository pattern = widget.patternRepository;
    final RandomPatternConfig cfg = pattern.config;
    if (algo == RandomPatternAlgorithm.autoMix && !cfg.lockSeed) {
      pattern.rotateAutoCraftSeed();
      _pushSeedHistory(pattern.config);
      return;
    }
    pattern.updateConfig(algorithm: algo, styleVariant: 0);
  }

  void _rollNewColorSeed({bool ensureAutoPalette = false}) {
    _unfocusInputs();
    if (ensureAutoPalette &&
        widget.patternRepository.config.paletteMode !=
            RandomPatternPaletteMode.auto) {
      widget.patternRepository.updateConfig(
        paletteMode: RandomPatternPaletteMode.auto,
      );
    }
    widget.patternRepository.randomizeColorSeed();
    _pushSeedHistory(widget.patternRepository.config);
  }

  void _resetDefaults() {
    _unfocusInputs();
    widget.patternRepository.resetConfig();
    final RandomPatternConfig next = widget.patternRepository.config;
    _syncCustomText(next.customText);
  }

  void _generatePattern() {
    _unfocusInputs();
    widget.patternRepository.generateForChart(widget.chartRepository);
  }

  void _undoLastPattern() {
    _unfocusInputs();
    widget.chartRepository.undo();
  }

  void _redoLastPattern() {
    _unfocusInputs();
    widget.chartRepository.redo();
  }

  void _closePanel() {
    if (widget.onClose != null) {
      widget.onClose!();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  static const int _maxPreviewAxis = 120;
  static const int _maxPreviewCells = 14400;

  ({int rows, int cols}) _computePreviewGridSize(int chartRows, int chartCols) {
    if (chartRows <= 0 || chartCols <= 0) {
      return (rows: 1, cols: 1);
    }
    if (chartRows <= _maxPreviewAxis &&
        chartCols <= _maxPreviewAxis &&
        chartRows * chartCols <= _maxPreviewCells) {
      return (rows: chartRows, cols: chartCols);
    }
    final double axisScale = _maxPreviewAxis / math.max(chartRows, chartCols);
    final double areaScale = math.sqrt(
      _maxPreviewCells / (chartRows * chartCols),
    );
    final double scale = math.min(axisScale, areaScale);
    int pRows = math.max(1, (chartRows * scale).round()).clamp(
      1,
      _maxPreviewAxis,
    );
    int pCols = math.max(1, (chartCols * scale).round()).clamp(
      1,
      _maxPreviewAxis,
    );

    // Preserve rows >= cols vs rows < cols ordering for orientation-sensitive layouts.
    if (chartRows > chartCols && pRows <= pCols) {
      if (pCols > 1) {
        pCols = pRows - 1;
      } else if (pRows < _maxPreviewAxis && (pRows + 1) * pCols <= _maxPreviewCells) {
        pRows = pRows + 1;
      }
    } else if (chartRows < chartCols && pRows >= pCols) {
      if (pRows > 1) {
        pRows = pCols - 1;
      } else if (pCols < _maxPreviewAxis && pRows * (pCols + 1) <= _maxPreviewCells) {
        pCols = pCols + 1;
      }
    }

    // Preserve the 1.55 aspect threshold used by RandomPatternGenerator._resolveAlgorithm.
    final int chartMajor = math.max(chartRows, chartCols);
    final int chartMinor = math.max(1, math.min(chartRows, chartCols));
    final bool chartElongated = chartMajor / chartMinor >= 1.55;
    final bool rowsAreMajor = pRows >= pCols;
    int pMajor = rowsAreMajor ? pRows : pCols;
    int pMinor = rowsAreMajor ? pCols : pRows;

    if (chartElongated) {
      while (pMinor > 1 && pMajor / pMinor < 1.55) {
        pMinor--;
      }
    } else {
      while (pMinor + 1 < pMajor &&
          pMajor / pMinor >= 1.55 &&
          pMajor * (pMinor + 1) <= _maxPreviewCells) {
        pMinor++;
      }
    }

    pRows = rowsAreMajor ? pMajor : pMinor;
    pCols = rowsAreMajor ? pMinor : pMajor;
    return (rows: pRows, cols: pCols);
  }

  RandomPatternConfig _scaleConfigForPreview({
    required RandomPatternConfig config,
    required int chartRows,
    required int chartCols,
    required int previewRows,
    required int previewCols,
  }) {
    if (previewRows == chartRows && previewCols == chartCols) {
      return config;
    }
    final double scaleR = previewRows / math.max(1, chartRows);
    final double scaleC = previewCols / math.max(1, chartCols);
    final double avgScale = (scaleR + scaleC) * 0.5;
    return config.copyWith(
      tileWidth: math.max(
        RandomPatternConfig.minTileSize,
        (config.tileWidth * scaleC).round(),
      ),
      tileHeight: math.max(
        RandomPatternConfig.minTileSize,
        (config.tileHeight * scaleR).round(),
      ),
      borderThickness: math.max(1, (config.borderThickness * avgScale).round()),
      strokeThickness: math.max(1, (config.strokeThickness * avgScale).round()),
      motifSpacing: math.max(0, (config.motifSpacing * avgScale).round()),
      textScale: math.max(1, (config.textScale * avgScale).round()),
      textLetterSpacing: math.max(
        0,
        (config.textLetterSpacing * scaleC).round(),
      ),
      textLineSpacing: math.max(0, (config.textLineSpacing * scaleR).round()),
    );
  }

  List<Color?>? _sampleExistingForPreview({
    required List<Color?> rawCells,
    required int chartRows,
    required int chartCols,
    required int previewRows,
    required int previewCols,
  }) {
    if (previewRows == chartRows && previewCols == chartCols) {
      return rawCells;
    }
    if (rawCells.length != chartRows * chartCols) {
      return null;
    }
    final List<Color?> sampled = List<Color?>.filled(
      previewRows * previewCols,
      null,
    );
    for (int pr = 0; pr < previewRows; pr++) {
      final int sr = ((pr + 0.5) * chartRows / previewRows).floor().clamp(
        0,
        chartRows - 1,
      );
      final int srcRowOffset = sr * chartCols;
      final int dstRowOffset = pr * previewCols;
      for (int pc = 0; pc < previewCols; pc++) {
        final int sc = ((pc + 0.5) * chartCols / previewCols).floor().clamp(
          0,
          chartCols - 1,
        );
        sampled[dstRowOffset + pc] = rawCells[srcRowOffset + sc];
      }
    }
    return sampled;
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

    final RandomPatternConfig effectivePreviewConfig = _scaleConfigForPreview(
      config: config,
      chartRows: chartRows,
      chartCols: chartCols,
      previewRows: previewRows,
      previewCols: previewCols,
    );
    final List<Color?>? previewExisting = config.fillEmptyOnly
        ? _sampleExistingForPreview(
            rawCells: chart.rawCells,
            chartRows: chartRows,
            chartCols: chartCols,
            previewRows: previewRows,
            previewCols: previewCols,
          )
        : null;

    final bool existingCellsMatch = !config.fillEmptyOnly
        ? _cachedExistingCells == null
        : (previewExisting != null &&
              _cachedExistingCells != null &&
              _nullableColorListsEqual(_cachedExistingCells!, previewExisting));

    final bool canReuseCache =
        _cachedPreviewCells != null &&
        _cachedPreviewConfig == effectivePreviewConfig &&
        _cachedPreviewRows == previewRows &&
        _cachedPreviewCols == previewCols &&
        existingCellsMatch &&
        _colorListsEqual(_cachedPreviewPalette, palette);

    if (canReuseCache) {
      return _cachedPreviewCells!;
    }

    final List<Color?> previewCells = RandomPatternGenerator.generate(
      rows: previewRows,
      columns: previewCols,
      config: effectivePreviewConfig,
      palette: palette,
      existingCells: previewExisting,
    );

    _cachedPreviewConfig = effectivePreviewConfig;
    _cachedPreviewRows = previewRows;
    _cachedPreviewCols = previewCols;
    _cachedPreviewPalette = List<Color>.of(palette);
    _cachedExistingCells = previewExisting == null
        ? null
        : List<Color?>.of(previewExisting);
    _cachedPreviewCells = previewCells;

    return previewCells;
  }

  Widget _buildModeSelector(
    RandomPatternConfig config,
    RandomPatternRepository pattern,
  ) {
    if (widget.initialTextMode != null) {
      return const SizedBox.shrink();
    }
    final bool isText = config.algorithm == RandomPatternAlgorithm.textPattern;
    return ResponsiveSegmentedControl<_GeneratorMode>(
      segmentedKey: const Key('random_pattern_mode_selector'),
      value: isText ? _GeneratorMode.text : _GeneratorMode.pattern,
      values: _GeneratorMode.values,
      labelOf: (_GeneratorMode mode) => mode.label,
      iconOf: (_GeneratorMode mode) => mode == _GeneratorMode.text
          ? Icons.text_fields_rounded
          : Icons.auto_awesome_rounded,
      fontSize: 13.0,
      desktopHeight: 38.0,
      onChanged: (_GeneratorMode mode) {
        if (mode == _GeneratorMode.text) {
          if (config.algorithm != RandomPatternAlgorithm.textPattern) {
            _lastPatternAlgorithm = config.algorithm;
          }
          if (_selectedTab == _GeneratorTab.structure) {
            _selectedTab = _GeneratorTab.style;
          }
          pattern.updateConfig(algorithm: RandomPatternAlgorithm.textPattern);
        } else {
          pattern.updateConfig(algorithm: _lastPatternAlgorithm);
        }
      },
    );
  }

  Widget _buildTabSelector({
    required double availableWidth,
    required bool includeStructureTab,
    required _GeneratorTab activeTab,
  }) {
    final List<_GeneratorTab> tabs = includeStructureTab
        ? _GeneratorTab.values
        : const <_GeneratorTab>[
            _GeneratorTab.style,
            _GeneratorTab.layout,
            _GeneratorTab.colors,
          ];
    final double scaledLabelSize = MediaQuery.textScalerOf(context).scale(13.0);
    final bool showIcons =
        availableWidth >= (tabs.length >= 4 ? 500.0 : 430.0) &&
        scaledLabelSize <= 16.0;
    return ResponsiveSegmentedControl<_GeneratorTab>(
      segmentedKey: const Key('generator_tab_selector'),
      value: activeTab,
      values: tabs,
      labelOf: (_GeneratorTab tab) => tab.label,
      compactLabelOf: (_GeneratorTab tab) => tab.shortLabel,
      iconOf: showIcons ? (_GeneratorTab tab) => tab.icon : null,
      fontSize: 12.5,
      desktopHeight: 38.0,
      onChanged: (_GeneratorTab tab) {
        _unfocusInputs();
        setState(() {
          _selectedTab = tab;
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
    final bool isText = config.algorithm == RandomPatternAlgorithm.textPattern;
    final double textScale = MediaQuery.textScalerOf(context).scale(1.0);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool useConciseTextLabel =
            constraints.maxWidth < 300.0 || textScale > 1.25;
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
                onPressed: config.lockSeed
                    ? null
                    : (isText
                          ? () => _rollNewColorSeed(ensureAutoPalette: true)
                          : _rollNewSeed),
                style: OutlinedButton.styleFrom(
                  minimumSize: Size(0, targetHeight),
                  tapTargetSize: useTouch
                      ? MaterialTapTargetSize.padded
                      : MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.casino_rounded, size: 17),
                label: Text(
                  isText
                      ? (useConciseTextLabel
                            ? 'New Colors'
                            : 'Generate New Colors')
                      : 'Generate New',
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
      },
    );
  }

  Widget _buildCustomTextField() {
    return TextField(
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
    );
  }

  List<Widget> _buildTabSections({
    required _GeneratorTab activeTab,
    required bool inlineCustomTextInStyleTab,
    required RandomPatternConfig config,
    required ChartCanvasRepository chart,
    required RandomPatternRepository pattern,
    required List<Color> chartColors,
    required List<Color> resolvedPalette,
  }) {
    final bool isText = config.algorithm == RandomPatternAlgorithm.textPattern;
    final bool useTouch = ResponsiveLayout.useCompactTouchTargets(context);

    return switch (activeTab) {
      _GeneratorTab.structure => <Widget>[
        PatternStructureSection(
          algorithm: config.algorithm,
          activeResolvedAlgorithm: RandomPatternGenerator.resolveActiveAlgorithm(
            cfg: config,
            rows: chart.rows,
            columns: chart.columns,
          ),
          onChanged: _selectAlgorithm,
        ),
      ],
      _GeneratorTab.style => <Widget>[
        if (isText) ...<Widget>[
          if (inlineCustomTextInStyleTab) ...<Widget>[
            _buildCustomTextField(),
            const SizedBox(height: 14),
          ],
          CraftSegmentedSection<PatternTextAlign>(
            title: 'Horizontal Alignment',
            segmentedKey: const Key('random_pattern_text_align_selector'),
            value: config.textAlign,
            values: PatternTextAlign.values,
            labelOf: (PatternTextAlign align) => align.label,
            description: 'Horizontal alignment of each line inside the chart',
            onChanged: (PatternTextAlign align) =>
                pattern.updateConfig(textAlign: align),
          ),
          const SizedBox(height: 14),
          CraftSegmentedSection<PatternTextVerticalAlign>(
            title: 'Vertical Position',
            segmentedKey: const Key('random_pattern_text_valign_selector'),
            value: config.textVerticalAlign,
            values: PatternTextVerticalAlign.values,
            labelOf: (PatternTextVerticalAlign align) => align.label,
            description: 'Vertical placement of the text block in the chart',
            onChanged: (PatternTextVerticalAlign align) =>
                pattern.updateConfig(textVerticalAlign: align),
          ),
          const SizedBox(height: 14),
          CraftSegmentedSection<PatternTextColorMode>(
            title: 'Text Color Style',
            segmentedKey: const Key('random_pattern_text_color_mode_selector'),
            value: config.textColorMode,
            values: PatternTextColorMode.values,
            labelOf: (PatternTextColorMode mode) => mode.label,
            description: config.textColorMode.description,
            onChanged: (PatternTextColorMode mode) =>
                pattern.updateConfig(textColorMode: mode),
          ),
          const SizedBox(height: 14),
          CraftSegmentedSection<PatternTextDecoration>(
            title: 'Text Style',
            segmentedKey: const Key('random_pattern_text_decoration_selector'),
            value: config.textDecoration,
            values: PatternTextDecoration.values,
            labelOf: (PatternTextDecoration deco) => deco.label,
            description: config.textDecoration.description,
            onChanged: (PatternTextDecoration deco) =>
                pattern.updateConfig(textDecoration: deco),
          ),
          const SizedBox(height: 14),
          PatternDesignSlidersSection(
            config: config,
            isTextMode: true,
            onDensityChanged: (double density) =>
                pattern.updateConfig(density: density),
            onStrokeThicknessChanged: (int thickness) =>
                pattern.updateConfig(strokeThickness: thickness),
            onMotifSpacingChanged: (int spacing) =>
                pattern.updateConfig(motifSpacing: spacing),
            onPatternRotationChanged: (int rotation) =>
                pattern.updateConfig(patternRotation: rotation),
            onPatternJitterChanged: (double jitter) =>
                pattern.updateConfig(patternJitter: jitter),
          ),
        ] else ...<Widget>[
          if (config.algorithm.styleVariantLabels.isNotEmpty) ...<Widget>[
            PatternStyleSection(
              algorithm: config.algorithm,
              styleVariant: config.styleVariant,
              onChanged: (int variant) =>
                  pattern.updateConfig(styleVariant: variant),
            ),
            const SizedBox(height: 14),
          ],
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
          if (config.algorithm.supportsSymmetryControl) ...<Widget>[
            const SizedBox(height: 14),
            PatternSymmetrySection(
              symmetry: config.symmetry,
              symmetryDuplicate: config.symmetryDuplicate,
              algorithm: config.algorithm,
              halfDropOffset: config.halfDropOffset,
              onChanged: (PatternSymmetry sym) =>
                  pattern.updateConfig(symmetry: sym),
              onDuplicateChanged: (bool duplicate) =>
                  pattern.updateConfig(symmetryDuplicate: duplicate),
            ),
          ],
          const SizedBox(height: 14),
          PatternDesignSlidersSection(
            config: config,
            onDensityChanged: (double density) =>
                pattern.updateConfig(density: density),
            onStrokeThicknessChanged: (int thickness) =>
                pattern.updateConfig(strokeThickness: thickness),
            onMotifSpacingChanged: (int spacing) =>
                pattern.updateConfig(motifSpacing: spacing),
            onPatternRotationChanged: (int rotation) =>
                pattern.updateConfig(patternRotation: rotation),
            onPatternJitterChanged: (double jitter) =>
                pattern.updateConfig(patternJitter: jitter),
          ),
        ],
      ],
      _GeneratorTab.layout => <Widget>[
        if (isText) ...<Widget>[
          PatternDesignSliderRow(
            sliderKey: const Key('random_pattern_text_scale_slider'),
            label: 'Text Scale',
            valueLabel: '${config.textScale}×',
            valueLabelBuilder: (double v) => '${v.round()}×',
            isInteger: true,
            value: config.textScale.toDouble(),
            min: RandomPatternConfig.minTextScale.toDouble(),
            max: RandomPatternConfig.maxTextScale.toDouble(),
            onChanged: (double v) => pattern.updateConfig(textScale: v.round()),
          ),
          SwitchListTile.adaptive(
            key: const Key('random_pattern_text_fit_switch'),
            contentPadding: EdgeInsets.zero,
            dense: !useTouch,
            title: Text(
              'Auto-Fit to Canvas',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              'Automatically scales down oversized text so lines fit cleanly',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            value: config.textFitToCanvas,
            onChanged: (bool v) => pattern.updateConfig(textFitToCanvas: v),
          ),
          SwitchListTile.adaptive(
            key: const Key('random_pattern_text_repeat_switch'),
            contentPadding: EdgeInsets.zero,
            dense: !useTouch,
            title: Text(
              'Repeat Text as Pattern',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              'Tiles your text across the entire chart',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            value: config.textRepeatTile,
            onChanged: (bool v) => pattern.updateConfig(textRepeatTile: v),
          ),
          if (config.textRepeatTile)
            SwitchListTile.adaptive(
              key: const Key('random_pattern_text_half_drop_switch'),
              contentPadding: EdgeInsets.zero,
              dense: !useTouch,
              title: Text(
                'Half-Drop Offset',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                'Staggers odd repeated text columns vertically',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              value: config.halfDropOffset,
              onChanged: (bool v) => pattern.updateConfig(halfDropOffset: v),
            ),
          const SizedBox(height: 6),
          PatternDesignSliderRow(
            sliderKey: const Key('random_pattern_text_letter_spacing_slider'),
            label: 'Letter Spacing',
            valueLabel:
                '${config.textLetterSpacing} ${config.textLetterSpacing == 1 ? 'box' : 'boxes'}',
            valueLabelBuilder: (double v) {
              final int n = v.round();
              return '$n ${n == 1 ? 'box' : 'boxes'}';
            },
            isInteger: true,
            value: config.textLetterSpacing.toDouble(),
            min: RandomPatternConfig.minTextLetterSpacing.toDouble(),
            max: RandomPatternConfig.maxTextLetterSpacing.toDouble(),
            onChanged: (double v) =>
                pattern.updateConfig(textLetterSpacing: v.round()),
          ),
          const SizedBox(height: 6),
          PatternDesignSliderRow(
            sliderKey: const Key('random_pattern_text_line_spacing_slider'),
            label: 'Line Spacing',
            valueLabel:
                '${config.textLineSpacing} ${config.textLineSpacing == 1 ? 'box' : 'boxes'}',
            valueLabelBuilder: (double v) {
              final int n = v.round();
              return '$n ${n == 1 ? 'box' : 'boxes'}';
            },
            isInteger: true,
            value: config.textLineSpacing.toDouble(),
            min: RandomPatternConfig.minTextLineSpacing.toDouble(),
            max: RandomPatternConfig.maxTextLineSpacing.toDouble(),
            onChanged: (double v) =>
                pattern.updateConfig(textLineSpacing: v.round()),
          ),
          const SizedBox(height: 6),
          PatternDesignSliderRow(
            sliderKey: const Key('random_pattern_text_padding_slider'),
            label: config.textRepeatTile ? 'Tile Gap' : 'Inner Padding',
            valueLabel:
                '${config.motifSpacing} ${config.motifSpacing == 1 ? 'box' : 'boxes'}',
            valueLabelBuilder: (double v) {
              final int n = v.round();
              return '$n ${n == 1 ? 'box' : 'boxes'}';
            },
            isInteger: true,
            value: config.motifSpacing.toDouble(),
            min: RandomPatternConfig.minMotifSpacing.toDouble(),
            max: RandomPatternConfig.maxMotifSpacing.toDouble(),
            onChanged: (double v) =>
                pattern.updateConfig(motifSpacing: v.round()),
          ),
          const SizedBox(height: 14),
        ] else ...<Widget>[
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
        ],
        PatternBorderSection(
          borderStyle: config.borderStyle,
          borderThickness: config.borderThickness,
          chartRows: chart.rows,
          chartColumns: chart.columns,
          algorithm: config.algorithm,
          onStyleChanged: (PatternBorderStyle style) =>
              pattern.updateConfig(borderStyle: style),
          onThicknessChanged: (int thickness) =>
              pattern.updateConfig(borderThickness: thickness),
        ),
        const SizedBox(height: 10),
        SwitchListTile.adaptive(
          key: const Key('random_pattern_fill_empty_only_switch'),
          contentPadding: EdgeInsets.zero,
          dense: !useTouch,
          title: Text(
            'Fill Empty Boxes Only',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            'Keep existing painted stitches and only fill unpainted boxes',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          value: config.fillEmptyOnly,
          onChanged: (bool v) => pattern.updateConfig(fillEmptyOnly: v),
        ),
      ],
      _GeneratorTab.colors => <Widget>[
        PatternPaletteSection(
          config: config,
          chartColors: chartColors,
          colorCounts: chart.colorCounts,
          controllerCustomColors: widget.paletteRepository.customColors,
          resolvedPalette: resolvedPalette,
          onGroundModeChanged: (PatternGroundMode mode) =>
              pattern.updateConfig(groundMode: mode),
          onModeChanged: (RandomPatternPaletteMode mode) =>
              pattern.updateConfig(paletteMode: mode),
          onColorCountChanged: (int count) =>
              pattern.updateConfig(colorCount: count),
          onColorVibrancyChanged: (double vibrancy) =>
              pattern.updateConfig(colorVibrancy: vibrancy),
          onRandomizeColorSeed: () => _rollNewColorSeed(),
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
    final bool isText = config.algorithm == RandomPatternAlgorithm.textPattern;
    final VoidCallback? onTapPreview = config.lockSeed
        ? null
        : (isText
              ? () => _rollNewColorSeed(ensureAutoPalette: true)
              : _rollNewSeed);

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
          final bool isWideSplit =
              hasBoundedHeight &&
              constraints.maxWidth >= 720.0 &&
              constraints.maxHeight >= 220.0;
          final bool isCompactSplit =
              hasBoundedHeight &&
              !isWideSplit &&
              constraints.maxWidth >= 540.0 &&
              constraints.maxHeight >= 220.0;
          final bool isSplit = isWideSplit || isCompactSplit;
          final bool includeStructureTab = !isWideSplit && !isText;
          final _GeneratorTab activeTab =
              (!includeStructureTab && _selectedTab == _GeneratorTab.structure)
              ? _GeneratorTab.style
              : _selectedTab;

          if (isSplit) {
            final double previewPaneWidth = isWideSplit
                ? (constraints.maxWidth * 0.385).clamp(260.0, 350.0)
                : (constraints.maxWidth * 0.43).clamp(218.0, 276.0);
            final double previewHeight = isWideSplit
                ? (constraints.maxHeight * 0.46).clamp(112.0, 260.0)
                : (constraints.maxHeight * 0.46).clamp(84.0, 152.0);
            final double panePadding =
                (!isWideSplit || constraints.maxHeight < 340.0) ? 10.0 : 16.0;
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
                            compactMetadata: !isWideSplit,
                            onTapPreview: onTapPreview,
                            onToggleLockSeed: () =>
                                pattern.updateConfig(lockSeed: !config.lockSeed),
                          ),
                          SizedBox(height: isWideSplit ? 10 : 8),
                          _buildPreviewShuffleControls(config, useTouch),
                          if (isWideSplit) ...<Widget>[
                            if (config.algorithm !=
                                RandomPatternAlgorithm.textPattern) ...<Widget>[
                              const SizedBox(height: 12),
                              PatternStructureSection(
                                algorithm: config.algorithm,
                                activeResolvedAlgorithm:
                                    RandomPatternGenerator.resolveActiveAlgorithm(
                                      cfg: config,
                                      rows: chart.rows,
                                      columns: chart.columns,
                                    ),
                                onChanged: _selectAlgorithm,
                              ),
                            ] else ...<Widget>[
                              const SizedBox(height: 12),
                              _buildCustomTextField(),
                            ],
                          ],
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
                            10,
                            panePadding,
                            0,
                          ),
                          child: _buildModeSelector(config, pattern),
                        ),
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            panePadding,
                            8,
                            panePadding,
                            8,
                          ),
                          child: _buildTabSelector(
                            availableWidth: math.max(
                              0.0,
                              rightPaneWidth - panePadding * 2,
                            ),
                            includeStructureTab: includeStructureTab,
                            activeTab: activeTab,
                          ),
                        ),
                        const Divider(height: 1),
                        Expanded(
                          child: AdaptiveScrollView(
                            key: ValueKey<_GeneratorTab>(activeTab),
                            controller: _tabScrollControllers[activeTab],
                            padding: EdgeInsets.fromLTRB(
                              panePadding,
                              12,
                              panePadding,
                              16,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: _buildTabSections(
                                activeTab: activeTab,
                                inlineCustomTextInStyleTab: !isWideSplit,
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

          final double pad = constraints.maxWidth < 430.0 ? 10.0 : 14.0;
          final double contentWidth = math.max(
            0.0,
            constraints.maxWidth - pad * 2,
          );
          final bool isPinnedPortrait =
              hasBoundedHeight &&
              constraints.maxHeight >= 460.0 &&
              !ResponsiveLayout.isKeyboardOpen(context);

          if (isPinnedPortrait) {
            final double previewHeight = (constraints.maxHeight * 0.21).clamp(
              92.0,
              140.0,
            );
            return SizedBox(
              height: constraints.maxHeight,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Container(
                    padding: EdgeInsets.fromLTRB(pad, 8, pad, 8),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerLow,
                      border: Border(
                        bottom: BorderSide(color: colorScheme.outlineVariant),
                      ),
                    ),
                    child: Column(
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
                          compactMetadata: true,
                          onTapPreview: onTapPreview,
                          onToggleLockSeed: () =>
                              pattern.updateConfig(lockSeed: !config.lockSeed),
                        ),
                        const SizedBox(height: 8),
                        _buildPreviewShuffleControls(config, useTouch),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(pad, 8, pad, 0),
                    child: _buildModeSelector(config, pattern),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(pad, 8, pad, 8),
                    child: _buildTabSelector(
                      availableWidth: contentWidth,
                      includeStructureTab: includeStructureTab,
                      activeTab: activeTab,
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: AdaptiveScrollView(
                      key: ValueKey<_GeneratorTab>(activeTab),
                      controller: _tabScrollControllers[activeTab],
                      padding: EdgeInsets.fromLTRB(pad, 10, pad, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: _buildTabSections(
                          activeTab: activeTab,
                          inlineCustomTextInStyleTab: true,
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
            );
          }

          final double previewHeight = hasBoundedHeight
              ? (constraints.maxHeight * 0.30).clamp(88.0, 140.0)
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
                compactMetadata: true,
                onTapPreview: onTapPreview,
                onToggleLockSeed: () =>
                    pattern.updateConfig(lockSeed: !config.lockSeed),
              ),
              const SizedBox(height: 8),
              _buildPreviewShuffleControls(config, useTouch),
              const SizedBox(height: 10),
              _buildModeSelector(config, pattern),
              const SizedBox(height: 8),
              _buildTabSelector(
                availableWidth: contentWidth,
                includeStructureTab: includeStructureTab,
                activeTab: activeTab,
              ),
              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 10),
              ..._buildTabSections(
                activeTab: activeTab,
                inlineCustomTextInStyleTab: true,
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
            padding: EdgeInsets.fromLTRB(pad, 10, pad, 14),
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
