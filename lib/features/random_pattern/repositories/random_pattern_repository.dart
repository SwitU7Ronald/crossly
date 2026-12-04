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
  bool _hasGeneratedPattern = false;

  /// Whether a pattern has been generated onto a chart in this session.
  bool get hasGeneratedPattern => _hasGeneratedPattern;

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
    int? styleVariant,
    PatternSymmetry? symmetry,
    bool? symmetryDuplicate,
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
        styleVariant: styleVariant,
        symmetry: symmetry,
        symmetryDuplicate: symmetryDuplicate,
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

  /// Advances `Auto Craft` (`autoMix`) to a fresh seed that rotates cleanly to
  /// the next pattern structure in [RandomPatternGenerator.autoCraftStructures]
  /// and chooses structure-aware parameters so symmetry, rotation, spacing,
  /// and tiling stay crisp and visually coherent.
  int rotateAutoCraftSeed({
    bool randomizeParams = true,
    bool randomStep = false,
  }) {
    final int nextSeed = RandomPatternGenerator.nextAutoCraftSeed(
      currentSeed: _config.seed,
      rng: _seedRng,
      randomStep: randomStep,
    );
    if (!randomizeParams) {
      setConfig(
        _config.copyWith(
          algorithm: RandomPatternAlgorithm.autoMix,
          styleVariant: 0,
          seed: nextSeed,
        ),
      );
      return nextSeed;
    }

    final int nextColorSeed = _nextRandomSeed(
      _config.colorSeed == 0 ? null : _config.colorSeed,
    );
    final RandomPatternConfig probeCfg = _config.copyWith(
      algorithm: RandomPatternAlgorithm.autoMix,
      styleVariant: 0,
      seed: nextSeed,
      symmetryDuplicate: false,
    );
    const int refSize = 60;
    final RandomPatternAlgorithm activeAlg =
        RandomPatternGenerator.resolveActiveAlgorithm(
          cfg: probeCfg,
          rows: refSize,
          columns: refSize,
        );
    final bool willBeComposite = RandomPatternGenerator.isAutoCraftComposite(
      probeCfg,
      rows: refSize,
      columns: refSize,
    );

    const Set<RandomPatternAlgorithm> uprightMotifs = <RandomPatternAlgorithm>{
      RandomPatternAlgorithm.sacredCross,
      RandomPatternAlgorithm.stainedGlass,
      RandomPatternAlgorithm.templeMandala,
      RandomPatternAlgorithm.mosqueGirih,
      RandomPatternAlgorithm.paperGarland,
      RandomPatternAlgorithm.paperRosette,
      RandomPatternAlgorithm.ribbonCanopy,
      RandomPatternAlgorithm.heartSampler,
      RandomPatternAlgorithm.christmasTree,
    };
    const Set<RandomPatternAlgorithm> runnerWeaves = <RandomPatternAlgorithm>{
      RandomPatternAlgorithm.tribalKilim,
      RandomPatternAlgorithm.chevronZigzag,
      RandomPatternAlgorithm.ginghamPlaid,
      RandomPatternAlgorithm.basketWeave,
    };
    const Set<RandomPatternAlgorithm> radialCapable = <RandomPatternAlgorithm>{
      RandomPatternAlgorithm.nordicStar,
      RandomPatternAlgorithm.floralBotanical,
      RandomPatternAlgorithm.rangoliKolam,
      RandomPatternAlgorithm.diamondLattice,
      RandomPatternAlgorithm.mosaicTile,
    };
    const Set<RandomPatternAlgorithm> connectedWeaves =
        <RandomPatternAlgorithm>{
          RandomPatternAlgorithm.paperGarland,
          RandomPatternAlgorithm.ribbonCanopy,
          RandomPatternAlgorithm.celticKnotwork,
          RandomPatternAlgorithm.ginghamPlaid,
          RandomPatternAlgorithm.basketWeave,
          RandomPatternAlgorithm.tribalKilim,
          RandomPatternAlgorithm.chevronZigzag,
        };
    const Set<RandomPatternAlgorithm> rotationCapable =
        <RandomPatternAlgorithm>{
          RandomPatternAlgorithm.diamondLattice,
          RandomPatternAlgorithm.mosaicTile,
          RandomPatternAlgorithm.polkaScatter,
          RandomPatternAlgorithm.nordicStar,
          RandomPatternAlgorithm.ginghamPlaid,
          RandomPatternAlgorithm.basketWeave,
        };
    const Set<RandomPatternAlgorithm> staggerFriendly =
        <RandomPatternAlgorithm>{
          RandomPatternAlgorithm.polkaScatter,
          RandomPatternAlgorithm.diamondLattice,
          RandomPatternAlgorithm.heartSampler,
          RandomPatternAlgorithm.christmasTree,
          RandomPatternAlgorithm.floralBotanical,
          RandomPatternAlgorithm.paperRosette,
          RandomPatternAlgorithm.mosaicTile,
        };
    const Set<RandomPatternAlgorithm> dupCapable = <RandomPatternAlgorithm>{
      RandomPatternAlgorithm.nordicStar,
      RandomPatternAlgorithm.floralBotanical,
      RandomPatternAlgorithm.mosaicTile,
      RandomPatternAlgorithm.diamondLattice,
    };
    const Set<RandomPatternAlgorithm> aspectFriendly = <RandomPatternAlgorithm>{
      RandomPatternAlgorithm.ginghamPlaid,
      RandomPatternAlgorithm.basketWeave,
      RandomPatternAlgorithm.tribalKilim,
      RandomPatternAlgorithm.chevronZigzag,
      RandomPatternAlgorithm.paperGarland,
      RandomPatternAlgorithm.ribbonCanopy,
      RandomPatternAlgorithm.diamondLattice,
    };

    final bool linked =
        willBeComposite ||
        !aspectFriendly.contains(activeAlg) ||
        _seedRng.nextInt(3) != 0;
    final int minTile = willBeComposite ? 12 : 10;
    final int nextW = linked
        ? (minTile + _seedRng.nextInt(23 - minTile))
        : (10 + _seedRng.nextInt(11));
    int nextH = nextW;
    if (!linked) {
      final int loH = (nextW / 1.4).ceil().clamp(10, 18);
      final int hiH = (nextW * 1.4).floor().clamp(loH, 18);
      nextH = loH + _seedRng.nextInt(hiH - loH + 1);
    }

    final List<PatternSymmetry> symChoices;
    if (uprightMotifs.contains(activeAlg)) {
      symChoices = const <PatternSymmetry>[
        PatternSymmetry.auto,
        PatternSymmetry.auto,
        PatternSymmetry.horizontal,
      ];
    } else if (runnerWeaves.contains(activeAlg)) {
      symChoices = const <PatternSymmetry>[
        PatternSymmetry.auto,
        PatternSymmetry.auto,
        PatternSymmetry.fourWay,
      ];
    } else if (radialCapable.contains(activeAlg) &&
        linked &&
        !willBeComposite) {
      symChoices = const <PatternSymmetry>[
        PatternSymmetry.auto,
        PatternSymmetry.auto,
        PatternSymmetry.fourWay,
        PatternSymmetry.fourWay,
        PatternSymmetry.radial,
      ];
    } else {
      symChoices = const <PatternSymmetry>[
        PatternSymmetry.auto,
        PatternSymmetry.auto,
        PatternSymmetry.fourWay,
      ];
    }
    final PatternSymmetry nextSym =
        symChoices[_seedRng.nextInt(symChoices.length)];

    final bool nextHalfDrop =
        !willBeComposite &&
        staggerFriendly.contains(activeAlg) &&
        (nextSym == PatternSymmetry.auto || nextSym == PatternSymmetry.none) &&
        _seedRng.nextInt(4) == 0;

    final bool nextDup =
        !willBeComposite &&
        !nextHalfDrop &&
        nextSym == PatternSymmetry.fourWay &&
        dupCapable.contains(activeAlg) &&
        _seedRng.nextInt(5) == 0;

    final int minDim = nextW < nextH ? nextW : nextH;
    final List<int> strokePool = minDim >= 16
        ? const <int>[1, 1, 1, 2, 2, 3]
        : const <int>[1, 1, 1, 2];
    final int nextStroke = strokePool[_seedRng.nextInt(strokePool.length)];

    int nextSpacing = 0;
    if (!willBeComposite &&
        !connectedWeaves.contains(activeAlg) &&
        minDim >= 12) {
      const List<int> spacingPool = <int>[0, 0, 0, 1, 2];
      nextSpacing = spacingPool[_seedRng.nextInt(spacingPool.length)];
    }

    int nextRotation = 0;
    if (!willBeComposite &&
        !nextHalfDrop &&
        rotationCapable.contains(activeAlg)) {
      const List<int> rotPool = <int>[0, 0, 0, 45, 90];
      nextRotation = rotPool[_seedRng.nextInt(rotPool.length)];
    }

    final PatternComplexity nextComplexity = _seedRng.nextInt(3) == 0
        ? PatternComplexity.balanced
        : PatternComplexity.intricate;

    const List<PatternBorderStyle> borderChoices = <PatternBorderStyle>[
      PatternBorderStyle.none,
      PatternBorderStyle.none,
      PatternBorderStyle.none,
      PatternBorderStyle.stripe,
      PatternBorderStyle.checkered,
      PatternBorderStyle.zigzag,
      PatternBorderStyle.festoon,
      PatternBorderStyle.festoon,
    ];
    final PatternBorderStyle nextBorder =
        borderChoices[_seedRng.nextInt(borderChoices.length)];
    final int nextBorderW = nextBorder == PatternBorderStyle.none
        ? _config.borderThickness
        : (1 + _seedRng.nextInt(2));

    final PatternGroundMode nextGround = _seedRng.nextInt(10) < 3
        ? PatternGroundMode.unpainted
        : PatternGroundMode.solidGround;
    final int nextColorCount = 3 + _seedRng.nextInt(4); // 3..6 colors
    final double nextVibrancy = 0.65 + _seedRng.nextDouble() * 0.35;

    setConfig(
      _config.copyWith(
        algorithm: RandomPatternAlgorithm.autoMix,
        styleVariant: 0,
        seed: nextSeed,
        colorSeed: nextColorSeed,
        symmetry: nextSym,
        symmetryDuplicate: nextDup,
        linkTileDimensions: linked,
        tileWidth: nextW,
        tileHeight: nextH,
        halfDropOffset: nextHalfDrop,
        strokeThickness: nextStroke,
        motifSpacing: nextSpacing,
        patternRotation: nextRotation,
        complexity: nextComplexity,
        borderStyle: nextBorder,
        borderThickness: nextBorderW,
        groundMode: nextGround,
        colorCount: nextColorCount,
        colorVibrancy: nextVibrancy,
      ),
    );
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
    _hasGeneratedPattern = true;

    final bool configChanged = _config != effective;
    _config = effective;
    if (configChanged) {
      notifyListeners();
    }
  }
}
