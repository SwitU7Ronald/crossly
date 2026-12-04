import 'package:material_ui/material_ui.dart';

import '../../../core/utils/color_utils.dart';
import '../../dimensions/models/chart_orientation.dart';

/// Procedural craft pattern grammars for cross-stitch and pixel weaving charts.
enum RandomPatternAlgorithm {
  autoMix(
    'Auto Craft',
    'Composes a procedural craft design from your settings',
  ),
  diamondLattice(
    'Diamond Lattice',
    'Classic interlocking diamonds and crisp geometric trellis',
  ),
  chevronZigzag(
    'Chevron & Zigzag',
    'Bold directional chevrons and herringbone weave bands',
  ),
  mandalaMedallion(
    'Mandala Medallion',
    'Centered radial medallion with concentric stepped rings',
  ),
  floralBotanical(
    'Floral & Leaves',
    'Symmetrical botanical petals, vines, and folk blossoms',
  ),
  nordicStar(
    'Nordic Star',
    'Traditional 8-point Scandinavian stars and winter motifs',
  ),
  ginghamPlaid(
    'Gingham & Plaid',
    'Crisp intersecting tartan checks and woven stripes',
  ),
  basketWeave(
    'Basketweave',
    'Over-under woven blocks with textured warp and weft',
  ),
  mosaicTile(
    'Mosaic Tile',
    'Repeating stepped tile medallions with crisp framing',
  ),
  tribalKilim(
    'Kilim & Folk',
    'Hooked kilim diamonds, stepped triangles, and runner bands',
  ),
  polkaScatter(
    'Polka & Confetti',
    'Playful scattered micro-motifs and rhythmic dot repeats',
  ),
  heartSampler(
    'Hearts & Sampler',
    'Classic cross-stitch hearts and heirloom sampler motifs',
  ),
  christmasTree(
    'Christmas Tree',
    'Evergreen pine trees with star toppers and ornaments',
  ),
  sacredCross(
    'Cathedral Cross',
    'Traditional Celtic, flory, Byzantine, and gothic sanctuary crosses',
  ),
  stainedGlass(
    'Church Stained Glass',
    'Cathedral rose windows, gothic lancet arches, and leaded glasswork',
  ),
  templeMandala(
    'Temple & Yantra',
    'Traditional temple lotus mandalas, shikhar spires, Sri Yantra, and jaali',
  ),
  mosqueGirih(
    'Mosque & Girih',
    'Islamic geometric stars, girih rosettes, mihrab arches, and lattices',
  ),
  paperGarland(
    'Paper Festoons',
    'Draped church paper-strip swags, crisscross ribbons, and pleated bunting',
  ),
  paperRosette(
    'Paper Stars & Fans',
    'Pleated paper-strip fans, 3D folded stars, quilled scrolls, and lanterns',
  ),
  ribbonCanopy(
    'Church Canopy',
    'Radiating paper-strip ceiling canopies, cut-paper lace, and altar curtains',
  ),
  celticKnotwork(
    'Celtic & Lace Knot',
    'Interlaced woven ribbon knots, braided chains, and cathedral medallions',
  ),
  rangoliKolam(
    'Rangoli & Kolam',
    'Traditional looping kambi curves, festival lotus rangoli, and dot-grid knots',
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
  bool get usesTileDimensions => this != RandomPatternAlgorithm.textPattern;

  /// Whether this algorithm supports brick/half-drop column shifting.
  bool get supportsHalfDrop =>
      this == RandomPatternAlgorithm.diamondLattice ||
      this == RandomPatternAlgorithm.nordicStar ||
      this == RandomPatternAlgorithm.floralBotanical ||
      this == RandomPatternAlgorithm.mosaicTile ||
      this == RandomPatternAlgorithm.polkaScatter ||
      this == RandomPatternAlgorithm.heartSampler ||
      this == RandomPatternAlgorithm.christmasTree ||
      this == RandomPatternAlgorithm.sacredCross ||
      this == RandomPatternAlgorithm.stainedGlass ||
      this == RandomPatternAlgorithm.templeMandala ||
      this == RandomPatternAlgorithm.mosqueGirih ||
      this == RandomPatternAlgorithm.paperGarland ||
      this == RandomPatternAlgorithm.paperRosette ||
      this == RandomPatternAlgorithm.ribbonCanopy ||
      this == RandomPatternAlgorithm.celticKnotwork ||
      this == RandomPatternAlgorithm.rangoliKolam ||
      this == RandomPatternAlgorithm.autoMix;

  /// Whether this algorithm responds to manual 2-way, 4-way, and 8-way symmetry controls.
  bool get supportsSymmetryControl =>
      this != RandomPatternAlgorithm.textPattern;

  /// Whether this algorithm renders paper-strip / decorative ribbon craft geometry.
  bool get isPaperStripDecor =>
      this == RandomPatternAlgorithm.paperGarland ||
      this == RandomPatternAlgorithm.paperRosette ||
      this == RandomPatternAlgorithm.ribbonCanopy;

  /// Named procedural sub-styles selectable via [RandomPatternConfig.styleVariant]
  /// (`0 = Auto`, `1..N = specific style`).
  List<String> get styleVariantLabels {
    return switch (this) {
      RandomPatternAlgorithm.autoMix => const <String>[],
      RandomPatternAlgorithm.textPattern => const <String>[],
      RandomPatternAlgorithm.paperGarland => const <String>[
        'Scalloped Swags',
        'Ribbon Canopy',
        'Pleated Bunting',
        'Twisted Streamers',
      ],
      RandomPatternAlgorithm.paperRosette => const <String>[
        'Pleated Fan',
        '3D Paper Star',
        'Quilled Scroll',
        'Paper Lanterns',
      ],
      RandomPatternAlgorithm.ribbonCanopy => const <String>[
        'Ceiling Canopy',
        'Cut-Paper Lace',
        'Ribbon Braid',
        'Altar Curtain',
      ],
      RandomPatternAlgorithm.celticKnotwork => const <String>[
        'Woven Plait',
        'Triquetra Ring',
        'Shield Knot',
        'Cathedral Loop',
      ],
      RandomPatternAlgorithm.rangoliKolam => const <String>[
        'Lotus Rangoli',
        'Sikku Loop',
        'Diya Star',
        'Kolam Lattice',
      ],
      RandomPatternAlgorithm.stainedGlass => const <String>[
        'Rose Window',
        'Gothic Lancet',
        'Quatrefoil',
        'Diamond Quarry',
      ],
      RandomPatternAlgorithm.sacredCross => const <String>[
        'Celtic High Cross',
        'Cross Flory',
        'Byzantine Cross',
        'Sanctuary Arch',
      ],
      RandomPatternAlgorithm.templeMandala => const <String>[
        'Padma Lotus',
        'Shikhar & Toran',
        'Sri Yantra',
        'Carved Jaali',
      ],
      RandomPatternAlgorithm.mosqueGirih => const <String>[
        'Khatam 8-Star',
        '12-Point Girih',
        'Mihrab Arch',
        'Mashrabiya',
      ],
      RandomPatternAlgorithm.diamondLattice => const <String>[
        'Nested Diamond',
        'Double Trellis',
        'Beaded Ogee',
        'Harlequin',
      ],
      RandomPatternAlgorithm.chevronZigzag => const <String>[
        'Chevron Frieze',
        'Herringbone',
        'Diamond Frieze',
        'Nested Wave',
      ],
      RandomPatternAlgorithm.mandalaMedallion => const <String>[
        'Stepped Rings',
        'Serrated Star',
        'Concentric Halo',
        'Radiant Cross',
      ],
      RandomPatternAlgorithm.floralBotanical => const <String>[
        'Rose Medallion',
        'Stem & Leaves',
        'Corner Blossom',
      ],
      RandomPatternAlgorithm.nordicStar => const <String>[
        'Selbu Rose',
        'Spruce Sprig',
        'Dotted Trellis',
        'Eight-Point Star',
      ],
      RandomPatternAlgorithm.ginghamPlaid => const <String>[
        'Classic Gingham',
        'Tartan Plaid',
        'Windowpane',
        'Twill Tartan',
      ],
      RandomPatternAlgorithm.basketWeave => const <String>[
        'Twill Draft',
        'Block Check',
        'Diamond Draft',
        'Handloom Weave',
      ],
      RandomPatternAlgorithm.mosaicTile => const <String>[
        'Medallion Tile',
        'Moroccan Star',
        'Stepped Square',
        'Pinwheel',
      ],
      RandomPatternAlgorithm.tribalKilim => const <String>[
        'Hooked Diamond',
        'Chevron Feather',
        'Hatched Trellis',
        'Kilim Star',
      ],
      RandomPatternAlgorithm.polkaScatter => const <String>[
        'Polka Dots',
        'Diamond Confetti',
        'Micro Stars',
        'Ring Scatter',
      ],
      RandomPatternAlgorithm.heartSampler => const <String>[
        'Classic Heart',
        'Outlined Heart',
        'Nested Heart',
        'Split Quilt',
      ],
      RandomPatternAlgorithm.christmasTree => const <String>[
        'Classic Pine',
        'Garland Tree',
        'Festive Wreath',
        'Holiday Bell',
        'Ribbon Gift',
      ],
    };
  }

  /// Natural craft symmetry for this structure when [PatternSymmetry.auto] is active.
  PatternSymmetry get naturalSymmetry {
    return switch (this) {
      RandomPatternAlgorithm.nordicStar ||
      RandomPatternAlgorithm.floralBotanical ||
      RandomPatternAlgorithm.rangoliKolam => PatternSymmetry.radial,
      RandomPatternAlgorithm.mandalaMedallion ||
      RandomPatternAlgorithm.tribalKilim ||
      RandomPatternAlgorithm.celticKnotwork => PatternSymmetry.fourWay,
      RandomPatternAlgorithm.ribbonCanopy ||
      RandomPatternAlgorithm.chevronZigzag ||
      RandomPatternAlgorithm.sacredCross ||
      RandomPatternAlgorithm.stainedGlass ||
      RandomPatternAlgorithm.templeMandala ||
      RandomPatternAlgorithm.mosqueGirih ||
      RandomPatternAlgorithm.paperGarland ||
      RandomPatternAlgorithm.paperRosette => PatternSymmetry.horizontal,
      RandomPatternAlgorithm.diamondLattice ||
      RandomPatternAlgorithm.mosaicTile ||
      RandomPatternAlgorithm.heartSampler ||
      RandomPatternAlgorithm.christmasTree ||
      RandomPatternAlgorithm.ginghamPlaid ||
      RandomPatternAlgorithm.basketWeave ||
      RandomPatternAlgorithm.polkaScatter ||
      RandomPatternAlgorithm.textPattern ||
      RandomPatternAlgorithm.autoMix => PatternSymmetry.none,
    };
  }
}

/// Mirror and rotational symmetry modes applied across the inner motif field.
enum PatternSymmetry {
  auto('Auto'),
  none('None'),
  horizontal('2-Way (L/R)'),
  vertical('2-Way (T/B)'),
  fourWay('4-Way'),
  radial('8-Way');

  const PatternSymmetry(this.label);

  /// User-facing symmetry option label.
  final String label;

  /// Resolves [PatternSymmetry.auto] to the appropriate concrete symmetry for
  /// [activeAlgorithm] while preserving brick/half-drop offsets when enabled.
  PatternSymmetry resolveEffective(
    RandomPatternAlgorithm activeAlgorithm, {
    bool halfDropOffset = false,
  }) {
    if (this != PatternSymmetry.auto) {
      return this;
    }
    if (halfDropOffset &&
        activeAlgorithm.supportsHalfDrop &&
        activeAlgorithm != RandomPatternAlgorithm.autoMix &&
        activeAlgorithm != RandomPatternAlgorithm.diamondLattice) {
      return PatternSymmetry.none;
    }
    if (halfDropOffset &&
        activeAlgorithm == RandomPatternAlgorithm.diamondLattice) {
      return PatternSymmetry.none;
    }
    return activeAlgorithm.naturalSymmetry;
  }
}

/// Decorative perimeter border style framing the generated chart.
enum PatternBorderStyle {
  none('None', 'Open edge with no perimeter border'),
  stripe('Edge Stripe', 'Clean parallel border rails with mitered corners'),
  checkered('Checkered', 'Alternating kilim blocks with corner anchors'),
  zigzag('Zigzag Trim', 'Crisp stepped wave trim with accent jewel dots'),
  festoon('Festoon Lace', 'Scalloped paper-strip bunting and hanging tassels');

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

/// Background treatment for unpainted empty boxes vs. solid background fill.
enum PatternGroundMode {
  unpainted(
    'Empty (Unpainted)',
    'Leaves background boxes empty so only pattern stitches are painted',
  ),
  solidGround(
    'Solid Color',
    'Fills all remaining background boxes with a solid background color',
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
  custom('Custom');

  const RandomPatternPaletteMode(this.label);

  /// User-facing palette mode label.
  final String label;
}

/// Horizontal alignment for multi-line text patterns.
enum PatternTextAlign {
  left('Left'),
  center('Center'),
  right('Right');

  const PatternTextAlign(this.label);

  /// User-facing alignment label.
  final String label;
}

/// Vertical placement for text blocks inside the inner chart area.
enum PatternTextVerticalAlign {
  top('Top'),
  middle('Middle'),
  bottom('Bottom');

  const PatternTextVerticalAlign(this.label);

  /// User-facing vertical alignment label.
  final String label;
}

/// Palette color assignment mode for lettering in [RandomPatternAlgorithm.textPattern].
enum PatternTextColorMode {
  solid('Solid', 'Uses the primary shade across all lettering'),
  perLine('Per Line', 'Cycles through your palette for each line of text'),
  perWord('Per Word', 'Cycles through your palette for each word'),
  perLetter('Per Letter', 'Cycles through your palette on every character');

  const PatternTextColorMode(this.label, this.description);

  /// User-facing color mode label.
  final String label;

  /// Concise explanation of how palette colors are applied to text.
  final String description;
}

/// Stitch decoration style applied to rendered glyphs in text patterns.
enum PatternTextDecoration {
  plain('Clean', 'Crisp single-layer pixel & cross-stitch lettering'),
  outline('Outlined', 'Adds a contrasting stitched outline around every letter'),
  shadow('Shadow', 'Adds an offset drop shadow behind each letter'),
  twoTone('Two-Tone', 'Splits upper and lower halves of glyphs across two shades');

  const PatternTextDecoration(this.label, this.description);

  /// User-facing decoration label.
  final String label;

  /// Concise explanation of the stitch decoration.
  final String description;
}

/// Immutable configuration for the deterministic craft-parametric `RandomPatternGenerator`.
@immutable
class RandomPatternConfig {
  const RandomPatternConfig({
    this.algorithm = RandomPatternAlgorithm.autoMix,
    this.styleVariant = defaultStyleVariant,
    this.symmetry = PatternSymmetry.auto,
    this.symmetryDuplicate = false,
    this.borderStyle = PatternBorderStyle.none,
    this.borderThickness = defaultBorderWidth,
    this.complexity = PatternComplexity.intricate,
    this.groundMode = PatternGroundMode.solidGround,
    this.tileWidth = defaultTileSize,
    this.tileHeight = defaultTileSize,
    this.linkTileDimensions = true,
    this.halfDropOffset = false,
    this.density = defaultDensity,
    this.strokeThickness = defaultStrokeThickness,
    this.motifSpacing = defaultMotifSpacing,
    this.colorVibrancy = defaultColorVibrancy,
    this.patternJitter = defaultPatternJitter,
    this.patternRotation = defaultPatternRotation,
    this.paletteMode = RandomPatternPaletteMode.auto,
    this.colorCount = defaultColorCount,
    List<Color> customColors = const <Color>[],
    this.fillEmptyOnly = false,
    this.seed = defaultSeed,
    this.colorSeed = defaultColorSeed,
    this.lockSeed = false,
    this.customText = 'CROSSLY',
    this.textAlign = PatternTextAlign.center,
    this.textVerticalAlign = PatternTextVerticalAlign.middle,
    this.textColorMode = PatternTextColorMode.solid,
    this.textDecoration = PatternTextDecoration.plain,
    this.textScale = defaultTextScale,
    this.textLetterSpacing = defaultTextLetterSpacing,
    this.textLineSpacing = defaultTextLineSpacing,
    this.textFitToCanvas = true,
    this.textRepeatTile = false,
  }) : // Named parameters cannot start with '_' (`this._customColors`), while the
       // `customColors` getter enforces unmodifiable opaque invariants on const instances.
       // ignore: prefer_initializing_formals
       _customColors = customColors;

  /// Default craft-parametric pattern configuration with an optional [seed].
  const RandomPatternConfig.defaults({int seed = defaultSeed})
    : this(seed: seed);

  static const int minTileSize = 2;
  static const int maxTileSize = 64;
  static const int defaultTileSize = 12;

  static const int minBorderWidth = 1;
  static const int maxBorderWidth = 8;
  static const int defaultBorderWidth = 1;

  static const int minTextScale = 1;
  static const int maxTextScale = 12;
  static const int defaultTextScale = 1;

  static const int minTextLetterSpacing = 0;
  static const int maxTextLetterSpacing = 16;
  static const int defaultTextLetterSpacing = 1;

  static const int minTextLineSpacing = 0;
  static const int maxTextLineSpacing = 20;
  static const int defaultTextLineSpacing = 2;

  static const double minDensity = 0.05;
  static const double maxDensity = 1.0;
  static const double defaultDensity = 1.0;
  static const int minStrokeThickness = 1;
  static const int maxStrokeThickness = 12;
  static const int defaultStrokeThickness = 1;
  static const int minMotifSpacing = 0;
  static const int maxMotifSpacing = 16;
  static const int defaultMotifSpacing = 0;
  static const double minColorVibrancy = 0.0;
  static const double maxColorVibrancy = 1.0;
  static const double defaultColorVibrancy = 0.75;
  static const double minPatternJitter = 0.0;
  static const double maxPatternJitter = 1.0;
  static const double defaultPatternJitter = 0.0;
  static const int minPatternRotation = 0;
  static const int maxPatternRotation = 360;
  static const int defaultPatternRotation = 0;

  static const int minColorCount = 2;
  static const int maxColorCount = 10;
  static const int defaultColorCount = 4;

  static const int minStyleVariant = 0;
  static const int maxStyleVariant = 5;
  static const int defaultStyleVariant = 0;

  static const int minSeed = 0;
  static const int maxSeed = 999999;
  static const int defaultSeed = 104729;
  static const int defaultColorSeed = 0;

  /// Selected procedural craft pattern grammar.
  final RandomPatternAlgorithm algorithm;

  /// Explicit sub-style selector (`0 = Auto`, `1..5` selects a specific style).
  final int styleVariant;

  /// Symmetry transformation mirrored across the inner motif field.
  final PatternSymmetry symmetry;

  /// Whether to duplicate the complete motif into each side/quadrant/octant
  /// (2-way, 4-way, or 8-way) rather than folding across the center.
  final bool symmetryDuplicate;

  /// Decorative perimeter border style (`none`, `stripe`, `checkered`, `zigzag`).
  final PatternBorderStyle borderStyle;

  /// Border width in grid boxes (`1..8`) when [borderStyle] is not `none`.
  final int borderThickness;

  /// Detail density & filigree richness (`simple`, `balanced`, `intricate`).
  final PatternComplexity complexity;

  /// Cloth background handling (`unpainted` open cloth vs `solidGround` woven ground).
  final PatternGroundMode groundMode;

  /// Motif tile width, ring step scale, or warp repeat length in boxes (`2..64`).
  final int tileWidth;

  /// Motif tile height, ring step scale, or weft repeat length in boxes (`2..64`).
  final int tileHeight;

  /// Whether [tileWidth] and [tileHeight] stay synchronized.
  final bool linkTileDimensions;

  /// Whether odd motif columns shift vertically by half a tile height.
  final bool halfDropOffset;

  /// Target stitch retention proportion (`0.05..1.0`).
  final double density;

  /// Stroke/line thickness (`1..12` boxes) for motif lines and outlines.
  final int strokeThickness;

  /// Extra spacing/gutter (`0..16` boxes) around motifs and borders.
  final int motifSpacing;

  /// Color vibrancy (`0.0..1.0`) for Auto Palette saturation/contrast.
  final double colorVibrancy;

  /// Hand-woven organic variation/jitter (`0.0..1.0`) applied to inner stitches.
  final double patternJitter;

  /// Inner motif rotation in degrees (`0..360`).
  final int patternRotation;

  /// Source palette selection mode (`auto` or `custom`).
  final RandomPatternPaletteMode paletteMode;

  /// Number of colors selected automatically when [paletteMode] is `auto` (`2..10`).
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

  /// Independent PRNG seed offset for Auto Palette color selection.
  final int colorSeed;

  /// Whether generating preserves [seed] instead of rolling a fresh one.
  final bool lockSeed;

  /// Multi-line text rendered when [algorithm] is [RandomPatternAlgorithm.textPattern].
  final String customText;

  /// Horizontal alignment for multi-line text patterns.
  final PatternTextAlign textAlign;

  /// Vertical placement for text blocks inside the chart.
  final PatternTextVerticalAlign textVerticalAlign;

  /// Color distribution strategy for lettering in text patterns.
  final PatternTextColorMode textColorMode;

  /// Decorative glyph treatment (clean, outlined, shadow, two-tone).
  final PatternTextDecoration textDecoration;

  /// Pixel scale multiplier (`1..12`) for text glyphs.
  final int textScale;

  /// Horizontal gap in boxes between characters (`0..16`).
  final int textLetterSpacing;

  /// Vertical gap in boxes between lines of text (`0..20`).
  final int textLineSpacing;

  /// Whether oversized text automatically shrinks to fit inside the canvas.
  final bool textFitToCanvas;

  /// Whether the text block repeats across the chart as a tiled sampler.
  final bool textRepeatTile;

  /// Returns a copy with specified fields updated, syncing linked tile dimensions
  /// and normalizing [customColors] as unmodifiable opaque colors.
  RandomPatternConfig copyWith({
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
      styleVariant: styleVariant ?? this.styleVariant,
      symmetry: symmetry ?? this.symmetry,
      symmetryDuplicate: symmetryDuplicate ?? this.symmetryDuplicate,
      borderStyle: borderStyle ?? this.borderStyle,
      borderThickness: borderThickness ?? this.borderThickness,
      complexity: complexity ?? this.complexity,
      groundMode: groundMode ?? this.groundMode,
      tileWidth: nextWidth,
      tileHeight: nextHeight,
      linkTileDimensions: nextLinked,
      halfDropOffset: halfDropOffset ?? this.halfDropOffset,
      density: density ?? this.density,
      strokeThickness: strokeThickness ?? this.strokeThickness,
      motifSpacing: motifSpacing ?? this.motifSpacing,
      colorVibrancy: colorVibrancy ?? this.colorVibrancy,
      patternJitter: patternJitter ?? this.patternJitter,
      patternRotation: patternRotation ?? this.patternRotation,
      paletteMode: paletteMode ?? this.paletteMode,
      colorCount: colorCount ?? this.colorCount,
      customColors: nextColors,
      fillEmptyOnly: fillEmptyOnly ?? this.fillEmptyOnly,
      seed: seed ?? this.seed,
      colorSeed: colorSeed ?? this.colorSeed,
      lockSeed: lockSeed ?? this.lockSeed,
      customText: customText ?? this.customText,
      textAlign: textAlign ?? this.textAlign,
      textVerticalAlign: textVerticalAlign ?? this.textVerticalAlign,
      textColorMode: textColorMode ?? this.textColorMode,
      textDecoration: textDecoration ?? this.textDecoration,
      textScale: textScale ?? this.textScale,
      textLetterSpacing: textLetterSpacing ?? this.textLetterSpacing,
      textLineSpacing: textLineSpacing ?? this.textLineSpacing,
      textFitToCanvas: textFitToCanvas ?? this.textFitToCanvas,
      textRepeatTile: textRepeatTile ?? this.textRepeatTile,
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
      styleVariant: styleVariant.clamp(minStyleVariant, maxStyleVariant),
      symmetry: symmetry,
      symmetryDuplicate: symmetryDuplicate,
      borderStyle: borderStyle,
      borderThickness: borderThickness.clamp(minBorderWidth, maxBorderWidth),
      complexity: complexity,
      groundMode: groundMode,
      tileWidth: clampedWidth,
      tileHeight: clampedHeight,
      linkTileDimensions: linkTileDimensions,
      halfDropOffset: halfDropOffset,
      density: clampedDensity,
      strokeThickness: strokeThickness.clamp(
        minStrokeThickness,
        maxStrokeThickness,
      ),
      motifSpacing: motifSpacing.clamp(minMotifSpacing, maxMotifSpacing),
      colorVibrancy: colorVibrancy.isFinite
          ? colorVibrancy.clamp(minColorVibrancy, maxColorVibrancy).toDouble()
          : defaultColorVibrancy,
      patternJitter: patternJitter.isFinite
          ? patternJitter.clamp(minPatternJitter, maxPatternJitter).toDouble()
          : defaultPatternJitter,
      patternRotation: patternRotation.clamp(
        minPatternRotation,
        maxPatternRotation,
      ),
      paletteMode: paletteMode,
      colorCount: colorCount.clamp(minColorCount, maxColorCount),
      customColors: _normalizeOpaqueList(_customColors),
      fillEmptyOnly: fillEmptyOnly,
      seed: seed.clamp(minSeed, maxSeed),
      colorSeed: colorSeed.clamp(minSeed, maxSeed),
      lockSeed: lockSeed,
      customText: customText,
      textAlign: textAlign,
      textVerticalAlign: textVerticalAlign,
      textColorMode: textColorMode,
      textDecoration: textDecoration,
      textScale: textScale.clamp(minTextScale, maxTextScale),
      textLetterSpacing: textLetterSpacing.clamp(
        minTextLetterSpacing,
        maxTextLetterSpacing,
      ),
      textLineSpacing: textLineSpacing.clamp(
        minTextLineSpacing,
        maxTextLineSpacing,
      ),
      textFitToCanvas: textFitToCanvas,
      textRepeatTile: textRepeatTile,
    );
  }

  /// Resolves the physical width/height context hint for algorithms that adapt to
  /// chart orientation (such as [RandomPatternAlgorithm.tribalKilim]).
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
        other.styleVariant == styleVariant &&
        other.symmetry == symmetry &&
        other.symmetryDuplicate == symmetryDuplicate &&
        other.borderStyle == borderStyle &&
        other.borderThickness == borderThickness &&
        other.complexity == complexity &&
        other.groundMode == groundMode &&
        other.tileWidth == tileWidth &&
        other.tileHeight == tileHeight &&
        other.linkTileDimensions == linkTileDimensions &&
        other.halfDropOffset == halfDropOffset &&
        other.density == density &&
        other.strokeThickness == strokeThickness &&
        other.motifSpacing == motifSpacing &&
        other.colorVibrancy == colorVibrancy &&
        other.patternJitter == patternJitter &&
        other.patternRotation == patternRotation &&
        other.paletteMode == paletteMode &&
        other.colorCount == colorCount &&
        _colorsEqual(_customColors, other._customColors) &&
        other.fillEmptyOnly == fillEmptyOnly &&
        other.seed == seed &&
        other.colorSeed == colorSeed &&
        other.lockSeed == lockSeed &&
        other.customText == customText &&
        other.textAlign == textAlign &&
        other.textVerticalAlign == textVerticalAlign &&
        other.textColorMode == textColorMode &&
        other.textDecoration == textDecoration &&
        other.textScale == textScale &&
        other.textLetterSpacing == textLetterSpacing &&
        other.textLineSpacing == textLineSpacing &&
        other.textFitToCanvas == textFitToCanvas &&
        other.textRepeatTile == textRepeatTile;
  }

  @override
  int get hashCode => Object.hashAll(<Object?>[
    algorithm,
    styleVariant,
    symmetry,
    symmetryDuplicate,
    borderStyle,
    borderThickness,
    complexity,
    groundMode,
    tileWidth,
    tileHeight,
    linkTileDimensions,
    halfDropOffset,
    density,
    strokeThickness,
    motifSpacing,
    colorVibrancy,
    patternJitter,
    patternRotation,
    paletteMode,
    colorCount,
    Object.hashAll(
      _customColors.map((Color c) => ColorUtils.forceOpaque(c).toARGB32()),
    ),
    fillEmptyOnly,
    seed,
    colorSeed,
    lockSeed,
    customText,
    textAlign,
    textVerticalAlign,
    textColorMode,
    textDecoration,
    textScale,
    textLetterSpacing,
    textLineSpacing,
    textFitToCanvas,
    textRepeatTile,
  ]);

  @override
  String toString() {
    return 'RandomPatternConfig('
        'algorithm: ${algorithm.name}, '
        'styleVariant: $styleVariant, '
        'symmetry: ${symmetry.name}, '
        'symmetryDuplicate: $symmetryDuplicate, '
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
