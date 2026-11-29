import 'package:material_ui/material_ui.dart';

import '../../../core/utils/color_utils.dart';
import '../../dimensions/models/chart_orientation.dart';

/// Procedural craft pattern grammars for cross-stitch and pixel weaving charts.
enum RandomPatternAlgorithm {
  autoMix(
    'Auto Craft',
    'Composes a procedural craft design from your settings',
  ),
  starLattice(
    'Star & Lattice',
    'Crisp 8-point Nordic stars and interlocking diamond trellises',
  ),
  medallion(
    'Framed Medallion',
    'Concentric stepped diamond medallion with corner anchors',
  ),
  folkRunner(
    'Folk Runner',
    'Orientation-aware sash of hooked diamonds, chevrons, and stars',
  ),
  bandedTapestry(
    'Banded Tapestry',
    'Horizontal chevron, checker, and stepped diamond bands',
  ),
  floralRosette(
    'Floral & Scroll',
    'Symmetrical petal rosettes, leaves, and scrolled folk hooks',
  ),
  weaveDraft(
    'Warp & Weft',
    'Procedural woven draft from warp, weft, and tie-up rules',
  ),
  textPattern(
    'Text',
    'Multi-line pixel & cross-stitch lettering',
  );

  const RandomPatternAlgorithm(this.label, this.description);

  /// Short user-facing algorithm name.
  final String label;

  /// Concise explanation of the procedural craft structure.
  final String description;

  /// Whether this algorithm responds to `tileWidth` / `tileHeight` scale & spacing controls.
  bool get usesTileDimensions => true;

  /// Whether this algorithm supports brick/half-drop column shifting.
  bool get supportsHalfDrop =>
      this == RandomPatternAlgorithm.starLattice ||
      this == RandomPatternAlgorithm.floralRosette ||
      this == RandomPatternAlgorithm.autoMix;
}

/// Mirror and rotational symmetry modes applied across the inner motif field.
enum PatternSymmetry {
  none('None'),
  horizontal('Horizontal'),
  vertical('Vertical'),
  fourWay('4-Way'),
  radial('8-Way Radial');

  const PatternSymmetry(this.label);

  /// User-facing symmetry option label.
  final String label;
}

/// Decorative perimeter border style framing the generated chart.
enum PatternBorderStyle {
  none('None', 'Open edge with no perimeter border'),
  stripe('Edge Stripe', 'Clean parallel border rails with mitered corners'),
  checkered('Checkered', 'Alternating kilim blocks with corner anchors'),
  zigzag('Zigzag Trim', 'Crisp stepped wave trim with accent jewel dots');

  const PatternBorderStyle(this.label, this.description);

  /// User-facing border style label.
  final String label;

  /// Concise border style description.
  final String description;
}

/// Detail richness controlling filigree, hatching, and companion micro-motifs.
enum PatternComplexity {
  simple('Simple', 'Bold primary silhouettes with generous open space'),
  balanced('Balanced', 'Classic sampler balance of core motifs and accents'),
  intricate('Intricate', 'Heirloom detail with trellises, curls, and hatching');

  const PatternComplexity(this.label, this.description);

  /// User-facing complexity label.
  final String label;

  /// Concise complexity description.
  final String description;
}

/// Background treatment for unpainted cloth vs. solid woven ground stitches.
enum PatternGroundMode {
  unpainted(
    'Open Cloth',
    'Leaves background boxes unpainted for airy stitch work',
  ),
  solidGround(
    'Woven Ground',
    'Fills background boxes with a contrasting cloth tone',
  );

  const PatternGroundMode(this.label, this.description);

  /// User-facing ground mode label.
  final String label;

  /// Concise ground mode description.
  final String description;
}

/// Source strategy used to resolve the active palette for pattern generation.
enum RandomPatternPaletteMode {
  auto('Auto Palette'),
  chart('Chart Colors'),
  custom('Custom');

  const RandomPatternPaletteMode(this.label);

  /// User-facing palette mode label.
  final String label;
}

/// Immutable configuration for the deterministic craft-parametric `RandomPatternGenerator`.
@immutable
class RandomPatternConfig {
  const RandomPatternConfig({
    this.algorithm = RandomPatternAlgorithm.autoMix,
    this.symmetry = PatternSymmetry.fourWay,
    this.borderStyle = PatternBorderStyle.zigzag,
    this.borderThickness = defaultBorderWidth,
    this.complexity = PatternComplexity.balanced,
    this.groundMode = PatternGroundMode.unpainted,
    this.tileWidth = defaultTileSize,
    this.tileHeight = defaultTileSize,
    this.linkTileDimensions = true,
    this.halfDropOffset = false,
    this.density = defaultDensity,
    this.paletteMode = RandomPatternPaletteMode.auto,
    this.colorCount = defaultColorCount,
    List<Color> customColors = const <Color>[],
    this.fillEmptyOnly = false,
    this.seed = defaultSeed,
    this.lockSeed = false,
    this.customText = 'CROSSLY',
  }) : // Named parameters cannot start with '_' (`this._customColors`), while the
       // `customColors` getter enforces unmodifiable opaque invariants on const instances.
       // ignore: prefer_initializing_formals
       _customColors = customColors;

  /// Default craft-parametric pattern configuration with an optional [seed].
  const RandomPatternConfig.defaults({int seed = defaultSeed})
    : this(seed: seed);

  static const int minTileSize = 2;
  static const int maxTileSize = 32;
  static const int defaultTileSize = 12;

  static const int minBorderWidth = 1;
  static const int maxBorderWidth = 4;
  static const int defaultBorderWidth = 2;

  static const double minDensity = 0.10;
  static const double maxDensity = 1.0;
  static const double defaultDensity = 1.0;

  static const int minColorCount = 2;
  static const int maxColorCount = 8;
  static const int defaultColorCount = 3;

  static const int minSeed = 0;
  static const int maxSeed = 999999;
  static const int defaultSeed = 104729;

  /// Selected procedural craft pattern grammar.
  final RandomPatternAlgorithm algorithm;

  /// Symmetry transformation mirrored across the inner motif field.
  final PatternSymmetry symmetry;

  /// Decorative perimeter border style (`none`, `stripe`, `checkered`, `zigzag`).
  final PatternBorderStyle borderStyle;

  /// Border width in grid boxes (`1..4`) when [borderStyle] is not `none`.
  final int borderThickness;

  /// Detail density & filigree richness (`simple`, `balanced`, `intricate`).
  final PatternComplexity complexity;

  /// Cloth background handling (`unpainted` open cloth vs `solidGround` woven ground).
  final PatternGroundMode groundMode;

  /// Motif tile width, ring step scale, or warp repeat length in boxes (`2..32`).
  final int tileWidth;

  /// Motif tile height, ring step scale, or weft repeat length in boxes (`2..32`).
  final int tileHeight;

  /// Whether [tileWidth] and [tileHeight] stay synchronized.
  final bool linkTileDimensions;

  /// Whether odd motif columns shift vertically by half a tile height.
  final bool halfDropOffset;

  /// Target stitch retention proportion (`0.10..1.0`).
  final double density;

  /// Source palette selection mode (`auto`, `chart`, or `custom`).
  final RandomPatternPaletteMode paletteMode;

  /// Number of colors selected automatically when [paletteMode] is `auto` (`1..8`).
  final int colorCount;

  final List<Color> _customColors;

  /// Custom solid opaque stitch colors used when [paletteMode] is `custom`.
  List<Color> get customColors {
    if (_customColors.isEmpty) {
      return const <Color>[];
    }
    return List<Color>.unmodifiable(_customColors.map(ColorUtils.forceOpaque));
  }

  /// Whether existing painted boxes on the chart are preserved unchanged.
  final bool fillEmptyOnly;

  /// Deterministic PRNG seed (`0..999999`).
  final int seed;

  /// Whether generating preserves [seed] instead of rolling a fresh one.
  final bool lockSeed;

  /// Multi-line text rendered when [algorithm] is [RandomPatternAlgorithm.textPattern].
  final String customText;

  /// Returns a copy with specified fields updated, syncing linked tile dimensions
  /// and normalizing [customColors] as unmodifiable opaque colors.
  RandomPatternConfig copyWith({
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
    RandomPatternPaletteMode? paletteMode,
    int? colorCount,
    List<Color>? customColors,
    bool? fillEmptyOnly,
    int? seed,
    bool? lockSeed,
    String? customText,
  }) {
    final bool nextLinked = linkTileDimensions ?? this.linkTileDimensions;
    int nextWidth = tileWidth ?? this.tileWidth;
    int nextHeight = tileHeight ?? this.tileHeight;

    if (nextLinked) {
      if (tileHeight != null && tileWidth == null) {
        nextWidth = nextHeight;
      } else {
        nextHeight = nextWidth;
      }
    }

    final List<Color> nextColors = customColors != null
        ? _normalizeOpaqueList(customColors)
        : _normalizeOpaqueList(_customColors);

    return RandomPatternConfig(
      algorithm: algorithm ?? this.algorithm,
      symmetry: symmetry ?? this.symmetry,
      borderStyle: borderStyle ?? this.borderStyle,
      borderThickness: borderThickness ?? this.borderThickness,
      complexity: complexity ?? this.complexity,
      groundMode: groundMode ?? this.groundMode,
      tileWidth: nextWidth,
      tileHeight: nextHeight,
      linkTileDimensions: nextLinked,
      halfDropOffset: halfDropOffset ?? this.halfDropOffset,
      density: density ?? this.density,
      paletteMode: paletteMode ?? this.paletteMode,
      colorCount: colorCount ?? this.colorCount,
      customColors: nextColors,
      fillEmptyOnly: fillEmptyOnly ?? this.fillEmptyOnly,
      seed: seed ?? this.seed,
      lockSeed: lockSeed ?? this.lockSeed,
      customText: customText ?? this.customText,
    );
  }

  /// Returns a copy with all numeric bounds clamped and [customColors] normalized
  /// as unmodifiable solid opaque colors.
  RandomPatternConfig clamped() {
    final int clampedWidth = tileWidth.clamp(minTileSize, maxTileSize);
    final int clampedHeight = linkTileDimensions
        ? clampedWidth
        : tileHeight.clamp(minTileSize, maxTileSize);
    final double clampedDensity = density.isFinite
        ? density.clamp(minDensity, maxDensity).toDouble()
        : defaultDensity;

    return RandomPatternConfig(
      algorithm: algorithm,
      symmetry: symmetry,
      borderStyle: borderStyle,
      borderThickness: borderThickness.clamp(minBorderWidth, maxBorderWidth),
      complexity: complexity,
      groundMode: groundMode,
      tileWidth: clampedWidth,
      tileHeight: clampedHeight,
      linkTileDimensions: linkTileDimensions,
      halfDropOffset: halfDropOffset,
      density: clampedDensity,
      paletteMode: paletteMode,
      colorCount: colorCount.clamp(minColorCount, maxColorCount),
      customColors: _normalizeOpaqueList(_customColors),
      fillEmptyOnly: fillEmptyOnly,
      seed: seed.clamp(minSeed, maxSeed),
      lockSeed: lockSeed,
    );
  }

  /// Resolves the physical width/height context hint for algorithms that adapt to
  /// chart orientation (such as [RandomPatternAlgorithm.folkRunner]).
  static ChartOrientation inferOrientation(int rows, int columns) {
    return columns > rows
        ? ChartOrientation.landscape
        : ChartOrientation.portrait;
  }

  static List<Color> _normalizeOpaqueList(Iterable<Color> colors) {
    final List<Color> normalized = colors
        .map(ColorUtils.forceOpaque)
        .toList(growable: false);
    if (normalized.isEmpty) {
      return const <Color>[];
    }
    return List<Color>.unmodifiable(normalized);
  }

  static bool _colorsEqual(List<Color> a, List<Color> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (ColorUtils.forceOpaque(a[i]).toARGB32() !=
          ColorUtils.forceOpaque(b[i]).toARGB32()) {
        return false;
      }
    }
    return true;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! RandomPatternConfig) return false;
    return other.algorithm == algorithm &&
        other.symmetry == symmetry &&
        other.borderStyle == borderStyle &&
        other.borderThickness == borderThickness &&
        other.complexity == complexity &&
        other.groundMode == groundMode &&
        other.tileWidth == tileWidth &&
        other.tileHeight == tileHeight &&
        other.linkTileDimensions == linkTileDimensions &&
        other.halfDropOffset == halfDropOffset &&
        other.density == density &&
        other.paletteMode == paletteMode &&
        other.colorCount == colorCount &&
        _colorsEqual(_customColors, other._customColors) &&
        other.fillEmptyOnly == fillEmptyOnly &&
        other.seed == seed &&
        other.lockSeed == lockSeed &&
        other.customText == customText;
  }

  @override
  int get hashCode => Object.hash(
    algorithm,
    symmetry,
    borderStyle,
    borderThickness,
    complexity,
    groundMode,
    tileWidth,
    tileHeight,
    linkTileDimensions,
    halfDropOffset,
    density,
    paletteMode,
    colorCount,
    Object.hashAll(
      _customColors.map((Color c) => ColorUtils.forceOpaque(c).toARGB32()),
    ),
    fillEmptyOnly,
    seed,
    lockSeed,
    customText,
  );

  @override
  String toString() {
    return 'RandomPatternConfig('
        'algorithm: ${algorithm.name}, '
        'symmetry: ${symmetry.name}, '
        'border: ${borderStyle.name}@$borderThickness, '
        'complexity: ${complexity.name}, '
        'ground: ${groundMode.name}, '
        'tile: ${tileWidth}x$tileHeight, '
        'linkTileDimensions: $linkTileDimensions, '
        'halfDropOffset: $halfDropOffset, '
        'density: ${density.toStringAsFixed(2)}, '
        'paletteMode: ${paletteMode.name}, '
        'colorCount: $colorCount, '
        'customColors: ${_customColors.length}, '
        'fillEmptyOnly: $fillEmptyOnly, '
        'seed: $seed, '
        'lockSeed: $lockSeed)';
  }
}
