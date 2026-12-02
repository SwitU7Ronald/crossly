import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/utils/color_utils.dart';
import '../../chart_canvas/repositories/chart_canvas_repository.dart';
import '../models/random_pattern_config.dart';
import '../utils/random_pattern_generator.dart';

/// Manages procedural pattern configuration, seed generation, palette resolution,
/// and pattern synthesis onto a [ChartCanvasRepository].
class RandomPatternRepository extends ChangeNotifier {
  RandomPatternRepository({RandomPatternConfig? initialConfig})
    : _config =
          initialConfig ??
          RandomPatternConfig.defaults(seed: _nextRandomSeed());

  static final math.Random _seedRng = math.Random();

  RandomPatternConfig _config;

  /// Active procedural Random Pattern Generator configuration.
  RandomPatternConfig get config => _config;

  static int _nextRandomSeed([int? avoidSeed]) {
    const int span =
        RandomPatternConfig.maxSeed - RandomPatternConfig.minSeed + 1;
    int candidate = RandomPatternConfig.minSeed + _seedRng.nextInt(span);
    if (avoidSeed != null && candidate == avoidSeed && span > 1) {
      candidate =
          RandomPatternConfig.minSeed +
          ((candidate - RandomPatternConfig.minSeed + 1) % span);
    }
    return candidate;
  }

  RandomPatternConfig _normalizeConfig(RandomPatternConfig config) {
    final RandomPatternConfig clamped = config.clamped();
    final List<Color> uniqueCustom = ColorUtils.deduplicateOpaque(
      clamped.customColors,
    );
    return uniqueCustom.length == clamped.customColors.length
        ? clamped
        : clamped.copyWith(customColors: uniqueCustom);
  }

  /// Replaces the active random pattern configuration (clamped to valid bounds).
  void setConfig(RandomPatternConfig config) {
    final RandomPatternConfig next = _normalizeConfig(config);
    if (_config == next) {
      return;
    }
    _config = next;
    notifyListeners();
  }

  /// Updates selected fields of [config] and notifies listeners if changed.
  void updateConfig({
    RandomPatternAlgorithm? algorithm,
    PatternSymmetry? symmetry,
    PatternBorderStyle? borderStyle,
    int? borderThickness,
    PatternComplexity? complexity,
    PatternGroundMode? groundMode,
    int? tileWidth,
    int? tileHeight,
    bool? linkTileDimensions,
    bool? halfDropOffset,
    double? density,
    int? strokeThickness,
    int? motifSpacing,
    double? colorVibrancy,
    double? patternJitter,
    int? patternRotation,
    RandomPatternPaletteMode? paletteMode,
    int? colorCount,
    List<Color>? customColors,
    bool? fillEmptyOnly,
    int? seed,
    int? colorSeed,
    bool? lockSeed,
    String? customText,
    PatternTextAlign? textAlign,
    PatternTextVerticalAlign? textVerticalAlign,
    PatternTextColorMode? textColorMode,
    PatternTextDecoration? textDecoration,
    int? textScale,
    int? textLetterSpacing,
    int? textLineSpacing,
    bool? textFitToCanvas,
    bool? textRepeatTile,
  }) {
    setConfig(
      _config.copyWith(
        algorithm: algorithm,
        symmetry: symmetry,
        borderStyle: borderStyle,
        borderThickness: borderThickness,
        complexity: complexity,
        groundMode: groundMode,
        tileWidth: tileWidth,
        tileHeight: tileHeight,
        linkTileDimensions: linkTileDimensions,
        halfDropOffset: halfDropOffset,
        density: density,
        strokeThickness: strokeThickness,
        motifSpacing: motifSpacing,
        colorVibrancy: colorVibrancy,
        patternJitter: patternJitter,
        patternRotation: patternRotation,
        paletteMode: paletteMode,
        colorCount: colorCount,
        customColors: customColors,
        fillEmptyOnly: fillEmptyOnly,
        seed: seed,
        colorSeed: colorSeed,
        lockSeed: lockSeed,
        customText: customText,
        textAlign: textAlign,
        textVerticalAlign: textVerticalAlign,
        textColorMode: textColorMode,
        textDecoration: textDecoration,
        textScale: textScale,
        textLetterSpacing: textLetterSpacing,
        textLineSpacing: textLineSpacing,
        textFitToCanvas: textFitToCanvas,
        textRepeatTile: textRepeatTile,
      ),
    );
  }

  /// Toggles an opaque solid [color] in custom pattern colors and switches to custom mode.
  void toggleCustomColor(Color color) {
    final Color opaque = ColorUtils.forceOpaque(color);
    final List<Color> next = List<Color>.of(
      ColorUtils.deduplicateOpaque(_config.customColors),
    );
    final int existingIndex = next.indexWhere(
      (Color c) => c.toARGB32() == opaque.toARGB32(),
    );
    if (existingIndex >= 0) {
      next.removeAt(existingIndex);
    } else {
      next.add(opaque);
    }
    setConfig(
      _config.copyWith(
        customColors: next,
        paletteMode: RandomPatternPaletteMode.custom,
      ),
    );
  }

  /// Replaces custom pattern colors with deduplicated opaque [colors] and switches to custom mode.
  void setCustomColors(List<Color> colors) {
    setConfig(
      _config.copyWith(
        customColors: colors,
        paletteMode: RandomPatternPaletteMode.custom,
      ),
    );
  }

  /// Clears all custom pattern colors from [config].
  void clearCustomColors() {
    if (_config.customColors.isEmpty) {
      return;
    }
    setConfig(_config.copyWith(customColors: const <Color>[]));
  }

  /// Generates a fresh random seed in `[0, 999999]`, stores it on [config],
  /// notifies listeners, and returns the new seed.
  int randomizeSeed() {
    final int nextSeed = _nextRandomSeed(_config.seed);
    setConfig(_config.copyWith(seed: nextSeed));
    return nextSeed;
  }

  /// Generates a fresh random Auto Palette color seed in `[0, 999999]`
  /// without changing the pattern geometry [seed].
  int randomizeColorSeed() {
    final int nextColorSeed = _nextRandomSeed(_config.colorSeed);
    setConfig(_config.copyWith(colorSeed: nextColorSeed));
    return nextColorSeed;
  }

  /// Resets [config] back to default parameters while preserving the active
  /// pattern structure ([algorithm]), [customText], [seed], and [colorSeed].
  void resetConfig() {
    setConfig(
      RandomPatternConfig.defaults(seed: _config.seed).copyWith(
        algorithm: _config.algorithm,
        customText: _config.customText,
        colorSeed: _config.colorSeed,
      ),
    );
  }

  /// Resolves the active opaque color palette for [configOverride] (defaults to [config]).
  List<Color> resolvePalette({
    required Iterable<Color> chartColors,
    RandomPatternConfig? configOverride,
  }) {
    final RandomPatternConfig effective = configOverride == null
        ? _config
        : _normalizeConfig(configOverride);
    return RandomPatternGenerator.resolvePalette(
      config: effective,
      chartColors: chartColors,
    );
  }

  /// Generates a deterministic procedural stitch or weave pattern on [chart] (undoable).
  void generateForChart(
    ChartCanvasRepository chart, {
    RandomPatternConfig? configOverride,
  }) {
    if (chart.totalBoxes <= 0) {
      return;
    }

    RandomPatternConfig effective = _normalizeConfig(configOverride ?? _config);

    final List<Color> palette = resolvePalette(
      chartColors: chart.colorCounts.keys,
      configOverride: effective,
    );
    final List<Color?> nextCells = RandomPatternGenerator.generate(
      rows: chart.rows,
      columns: chart.columns,
      config: effective,
      palette: palette,
      existingCells: effective.fillEmptyOnly ? chart.rawCells : null,
    );

    chart.applyGeneratedCells(nextCells);

    final bool configChanged = _config != effective;
    _config = effective;
    if (configChanged) {
      notifyListeners();
    }
  }
}
