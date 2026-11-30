import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../core/utils/color_utils.dart';
import '../../color_palette/models/craft_palette.dart';
import '../models/random_pattern_config.dart';

/// Deterministic, O(rows * columns) craft-parametric stitch & weave synthesizer.
///
/// Generates crisp cross-stitch and pixel-weaving geometry (8-point Nordic stars,
/// interlocking diamond trellises, concentric kilim medallions, orientation-aware
/// folk runners, banded tapestries, outlined floral rosettes, and woven drafts)
/// directly from user settings and seed.
abstract final class RandomPatternGenerator {
  static const int _autoPaletteSeedMix = 0x5F3759DF;
  static const int _densitySeedMix = 0x517CC1B7;
  static const int _autoMixSeedMix = 0x27D4EB2F;

  static const int _roleEmpty = 0;
  static const int _rolePrimary = 1;
  static const int _roleSecondary = 2;
  static const int _roleAccent = 3;
  static const int _roleExtra = 4;
  static const int _roleBorder = 5;

  /// Curated high-contrast traditional craft palettes for Open Cloth mode
  /// (rich stitch colors designed to pop clearly on both Light and Dark themes).
  static const List<List<Color>> _openClothPalettes = <List<Color>>[
    // Festive Nordic Sampler (red, pine green, gold, charcoal, navy)
    <Color>[
      Color(0xFFC81D25),
      Color(0xFF1B7A43),
      Color(0xFFE8B923),
      Color(0xFF1B365D),
      Color(0xFF23272E),
      Color(0xFF8E1C44),
    ],
    // Selbu Cobalt & Crimson
    <Color>[
      Color(0xFF006BB6),
      Color(0xFF123462),
      Color(0xFFB8252A),
      Color(0xFF5FA8D3),
      Color(0xFFE09F1F),
      Color(0xFF2B4C3B),
    ],
    // Autumn Terracotta & Ochre
    <Color>[
      Color(0xFFC95B0C),
      Color(0xFF7A2E0B),
      Color(0xFFDF9A26),
      Color(0xFF2B5B3B),
      Color(0xFF2A2D34),
      Color(0xFF475B63),
    ],
    // Delft Folk Indigo & Gold
    <Color>[
      Color(0xFF1D3557),
      Color(0xFF4E86C2),
      Color(0xFFE9B44C),
      Color(0xFFD64933),
      Color(0xFF3E7C59),
      Color(0xFF5C245C),
    ],
    // Kilim Earth & Slate
    <Color>[
      Color(0xFF8C1D18),
      Color(0xFF3D5A6C),
      Color(0xFFC67D3E),
      Color(0xFF2E5238),
      Color(0xFF4A3224),
      Color(0xFFD4A017),
    ],
    // Southwestern Canyon
    <Color>[
      Color(0xFF9E2A2B),
      Color(0xFF218380),
      Color(0xFFC97A2B),
      Color(0xFF26282C),
      Color(0xFF587246),
      Color(0xFFB56576),
    ],
    // Botanical Rose & Sage
    <Color>[
      Color(0xFFA8182E),
      Color(0xFF2E6F40),
      Color(0xFFD45B7A),
      Color(0xFFD49A1A),
      Color(0xFF4D1935),
      Color(0xFF2454A6),
    ],
    // Monochrome Ink & Slate
    <Color>[
      Color(0xFF1F242B),
      Color(0xFF5A6577),
      Color(0xFFB22222),
      Color(0xFF2B4C7E),
      Color(0xFF8C6D46),
      Color(0xFF2F5D50),
    ],
    // Floral Tapestry Jewel
    <Color>[
      Color(0xFFB81D2A),
      Color(0xFF1E7B4F),
      Color(0xFFE0A82E),
      Color(0xFF2454A6),
      Color(0xFF6E3582),
      Color(0xFFC85D3B),
    ],
    // Spice & Loom
    <Color>[
      Color(0xFFA4421B),
      Color(0xFFE29D22),
      Color(0xFF1D6A6A),
      Color(0xFF57274E),
      Color(0xFF4C6B32),
      Color(0xFF28385E),
    ],
  ];

  /// Curated woven-ground palettes: index 0 is the intentional cloth ground tone,
  /// followed by crisp high-contrast foreground yarn colors.
  static const List<List<Color>> _wovenGroundPalettes = <List<Color>>[
    // Kilim Warm Cream + Brick + Slate + Ochre
    <Color>[
      Color(0xFFEDE0C8),
      Color(0xFF8C1D18),
      Color(0xFF3D5A6C),
      Color(0xFFC6824B),
      Color(0xFF2B211B),
    ],
    // Fair Isle Forest + Snow + Berry Red + Mustard
    <Color>[
      Color(0xFF1B3E26),
      Color(0xFFFAF8F2),
      Color(0xFFEB4D55),
      Color(0xFFF0BA49),
      Color(0xFF8ECAE6),
    ],
    // Natural Linen + Indigo + Madder + Forest
    <Color>[
      Color(0xFFF3EBDC),
      Color(0xFF1D3557),
      Color(0xFFA82424),
      Color(0xFF225E3B),
      Color(0xFFBD762A),
    ],
    // Midnight Wool + Cream + Gold + Coral + Sky
    <Color>[
      Color(0xFF16263E),
      Color(0xFFF4EFE2),
      Color(0xFFE6B83C),
      Color(0xFFEB5E4B),
      Color(0xFF7CB4E8),
    ],
    // Charcoal Hearth + Linen + Terracotta + Sage
    <Color>[
      Color(0xFF22252A),
      Color(0xFFFAF5E8),
      Color(0xFFEB6841),
      Color(0xFF6EC488),
      Color(0xFFEBB844),
    ],
    // Southwestern Ochre + Charcoal + Ivory + Crimson
    <Color>[
      Color(0xFFAD6E28),
      Color(0xFF1F2124),
      Color(0xFFF7F4EC),
      Color(0xFF6A1012),
      Color(0xFF1B4D4C),
    ],
    // Nordic Slate + Snow + Crimson + Tan
    <Color>[
      Color(0xFF2B3F52),
      Color(0xFFF8F9FA),
      Color(0xFFE04848),
      Color(0xFFE8B468),
      Color(0xFF82D1B8),
    ],
    // Terracotta Loom + Cream + Gold + Deep Slate
    <Color>[
      Color(0xFF6B2714),
      Color(0xFFF6EFE0),
      Color(0xFFE5A93C),
      Color(0xFFA8DADC),
      Color(0xFF90BE6D),
    ],
  ];

  /// Returns an unmodifiable list of unique opaque [Color] values preserving
  /// first-seen order.
  static List<Color> deduplicateOpaque(Iterable<Color> colors) =>
      ColorUtils.deduplicateOpaque(colors);

  /// Resolves the active opaque color palette for [config].
  ///
  /// - `chart`: deduplicated opaque [chartColors]; falls back deterministically
  ///   to the auto craft palette when [chartColors] is empty.
  /// - `custom`: deduplicated opaque `config.customColors`; falls back to
  ///   [fallbackColor] if provided, or otherwise to the auto craft palette.
  /// - `auto`: deterministically selects `config.colorCount` harmonious craft
  ///   colors respecting `config.groundMode`.
  static List<Color> resolvePalette({
    required RandomPatternConfig config,
    required Iterable<Color> chartColors,
    Color? fallbackColor,
  }) {
    final RandomPatternConfig cfg = config.clamped();
    switch (cfg.paletteMode) {
      case RandomPatternPaletteMode.custom:
        final List<Color> resolved = deduplicateOpaque(cfg.customColors);
        if (resolved.isNotEmpty) {
          return resolved;
        }
        if (fallbackColor != null) {
          return List<Color>.unmodifiable(<Color>[
            ChartPalette.forceOpaque(fallbackColor),
          ]);
        }
        return _resolveAutoPalette(cfg);
      case RandomPatternPaletteMode.auto:
        return _resolveAutoPalette(cfg);
    }
  }

  static List<Color> _resolveAutoPalette(RandomPatternConfig cfg) {
    final math.Random rng = math.Random(cfg.seed ^ _autoPaletteSeedMix);
    final int targetCount = cfg.colorCount.clamp(
      RandomPatternConfig.minColorCount,
      RandomPatternConfig.maxColorCount,
    );

    final List<Color> chosen = <Color>[];
    final Set<int> seenArgb = <int>{};

    if (cfg.groundMode == PatternGroundMode.solidGround && targetCount >= 2) {
      final List<Color> base =
          _wovenGroundPalettes[rng.nextInt(_wovenGroundPalettes.length)];
      // Keep ground color at index 0; shuffle the foreground colors for seed variety.
      final Color ground = ChartPalette.forceOpaque(base[0]);
      chosen.add(ground);
      seenArgb.add(ground.toARGB32());

      final List<Color> fgPool =
          base.skip(1).map(ChartPalette.forceOpaque).toList(growable: true)
            ..shuffle(rng);
      for (final Color c in fgPool) {
        if (chosen.length >= targetCount) break;
        if (seenArgb.add(c.toARGB32())) {
          chosen.add(c);
        }
      }

      if (chosen.length < targetCount) {
        final List<Color> extras = _extraContrastPool(
          rng: rng,
          ground: ground,
          includeWhite: true,
        );
        for (final Color c in extras) {
          if (chosen.length >= targetCount) break;
          if (_isDistinctFromAll(c, chosen) && seenArgb.add(c.toARGB32())) {
            chosen.add(c);
          }
        }
        // Fallback if strict distance threshold couldn't fill all 8 slots.
        for (final Color c in extras) {
          if (chosen.length >= targetCount) break;
          if (seenArgb.add(c.toARGB32())) {
            chosen.add(c);
          }
        }
      }
      return List<Color>.unmodifiable(chosen);
    }

    // Open cloth (or 1-color solidGround where generate() synthesizes ground):
    final List<Color> base =
        _openClothPalettes[rng.nextInt(_openClothPalettes.length)];
    final List<Color> primaryPool =
        base.map(ChartPalette.forceOpaque).toList(growable: true)..shuffle(rng);

    for (final Color c in primaryPool) {
      if (chosen.length >= targetCount) break;
      if (seenArgb.add(c.toARGB32())) {
        chosen.add(c);
      }
    }

    if (chosen.length < targetCount) {
      final bool includeWhite = targetCount >= ChartPalette.colors.length;
      final List<Color> extras =
          ChartPalette.colors
              .map(
                (NamedCraftColor item) => ChartPalette.forceOpaque(item.color),
              )
              .where((Color c) => includeWhite || c.toARGB32() != 0xFFFFFFFF)
              .toList(growable: true)
            ..shuffle(rng);

      for (final Color c in extras) {
        if (chosen.length >= targetCount) break;
        if (_isDistinctFromAll(c, chosen) && seenArgb.add(c.toARGB32())) {
          chosen.add(c);
        }
      }
      for (final Color c in extras) {
        if (chosen.length >= targetCount) break;
        if (seenArgb.add(c.toARGB32())) {
          chosen.add(c);
        }
      }
    }

    return List<Color>.unmodifiable(chosen);
  }

  static List<Color> _extraContrastPool({
    required math.Random rng,
    required Color ground,
    required bool includeWhite,
  }) {
    final List<Color> extras =
        ChartPalette.colors
            .map((NamedCraftColor item) => ChartPalette.forceOpaque(item.color))
            .where((Color c) => includeWhite || c.toARGB32() != 0xFFFFFFFF)
            .toList(growable: true)
          ..shuffle(rng);
    extras.sort((Color a, Color b) {
      final double ca = _contrastRatio(ground, a);
      final double cb = _contrastRatio(ground, b);
      return cb.compareTo(ca);
    });
    return extras;
  }

  static bool _isDistinctFromAll(Color candidate, List<Color> existing) {
    final int r1 = (candidate.toARGB32() >> 16) & 0xFF;
    final int g1 = (candidate.toARGB32() >> 8) & 0xFF;
    final int b1 = candidate.toARGB32() & 0xFF;
    for (final Color other in existing) {
      final int r2 = (other.toARGB32() >> 16) & 0xFF;
      final int g2 = (other.toARGB32() >> 8) & 0xFF;
      final int b2 = other.toARGB32() & 0xFF;
      final int dr = r1 - r2;
      final int dg = g1 - g2;
      final int db = b1 - b2;
      if (dr * dr + dg * dg + db * db < 3200) {
        return false;
      }
    }
    return true;
  }

  /// Generates a row-major fixed-length mutable `List<Color?>` of length
  /// `rows * columns`, where each painted box holds a single solid opaque color
  /// and unpainted boxes are `null`.
  static List<Color?> generate({
    required int rows,
    required int columns,
    required RandomPatternConfig config,
    required List<Color> palette,
    List<Color?>? existingCells,
  }) {
    if (rows <= 0 || columns <= 0) {
      return List<Color?>.empty(growable: false);
    }

    final RandomPatternConfig cfg = config.clamped();
    List<Color> uniquePalette = deduplicateOpaque(palette);
    if (uniquePalette.isEmpty) {
      uniquePalette = _resolveAutoPalette(cfg);
    }

    final ({Color? groundColor, List<Color> fgColors}) separated =
        _separateGroundAndForeground(
          palette: uniquePalette,
          groundMode: cfg.groundMode,
        );

    final Color? groundColor = separated.groundColor;
    final _CraftPalette craft = _CraftPalette(separated.fgColors);

    final RandomPatternAlgorithm activeAlgorithm = _resolveAlgorithm(
      cfg: cfg,
      rows: rows,
      columns: columns,
    );

    final _BorderLayout border = _computeBorderLayout(
      rows: rows,
      columns: columns,
      algorithm: activeAlgorithm,
      borderStyle: cfg.borderStyle,
      borderThickness: cfg.borderThickness,
    );

    final _StitchBuffer buf = _StitchBuffer(
      rows: rows,
      columns: columns,
      border: border,
    );

    // 1. Draw crisp perimeter / edge / top-bottom border frame using an independent RNG
    // so changing borderStyle never alters the inner motif variation.
    if (cfg.borderStyle != PatternBorderStyle.none && border.thickness > 0) {
      _drawBorder(
        buf: buf,
        border: border,
        style: cfg.borderStyle,
        complexity: cfg.complexity,
        craft: craft,
        rng: math.Random(cfg.seed ^ 0x3C6EF372),
      );
    }

    final math.Random rng = math.Random(cfg.seed);

    // 2. Synthesize inner craft motif pattern.
    switch (activeAlgorithm) {
      case RandomPatternAlgorithm.nordicStar:
        _generateStarLattice(buf: buf, cfg: cfg, craft: craft, rng: rng);
      case RandomPatternAlgorithm.mandalaMedallion:
        _generateMedallion(buf: buf, cfg: cfg, craft: craft, rng: rng);
      case RandomPatternAlgorithm.tribalKilim:
        _generateFolkRunner(buf: buf, cfg: cfg, craft: craft, rng: rng);
      case RandomPatternAlgorithm.chevronZigzag:
        _generateBandedTapestry(buf: buf, cfg: cfg, craft: craft, rng: rng);
      case RandomPatternAlgorithm.floralBotanical:
        _generateFloralRosette(buf: buf, cfg: cfg, craft: craft, rng: rng);
      case RandomPatternAlgorithm.basketWeave:
        _generateWeaveDraft(
          buf: buf,
          cfg: cfg,
          craft: craft,
          groundColor: groundColor,
          rng: rng,
        );
      case RandomPatternAlgorithm.diamondLattice:
        _generateDiamondLattice(buf: buf, cfg: cfg, craft: craft, rng: rng);
      case RandomPatternAlgorithm.ginghamPlaid:
        _generateGinghamPlaid(buf: buf, cfg: cfg, craft: craft, rng: rng);
      case RandomPatternAlgorithm.mosaicTile:
        _generateMosaicTile(buf: buf, cfg: cfg, craft: craft, rng: rng);
      case RandomPatternAlgorithm.polkaScatter:
        _generatePolkaScatter(buf: buf, cfg: cfg, craft: craft, rng: rng);
      case RandomPatternAlgorithm.heartSampler:
        _generateHeartSampler(buf: buf, cfg: cfg, craft: craft, rng: rng);
      case RandomPatternAlgorithm.christmasTree:
        _generateChristmasTree(buf: buf, cfg: cfg, craft: craft, rng: rng);
      case RandomPatternAlgorithm.sacredCross:
        _generateSacredCross(buf: buf, cfg: cfg, craft: craft, rng: rng);
      case RandomPatternAlgorithm.stainedGlass:
        _generateStainedGlass(buf: buf, cfg: cfg, craft: craft, rng: rng);
      case RandomPatternAlgorithm.textPattern:
        _generateTextPattern(buf: buf, cfg: cfg, craft: craft);
      case RandomPatternAlgorithm.autoMix:
        // _resolveAlgorithm never returns autoMix; fallback cleanly.
        _generateStarLattice(buf: buf, cfg: cfg, craft: craft, rng: rng);
    }

    // 3. Apply requested symmetry across the inner motif field (keeping borders mitered).
    // Skip symmetry and density thinning for text patterns so lettering stays legible.
    if (activeAlgorithm != RandomPatternAlgorithm.textPattern) {
      _applyInnerSymmetry(buf, cfg.symmetry);

      // 4. Thin foreground stitches cleanly when density < 1.0, preserving symmetry & structure.
      if (cfg.density < 0.999) {
        _applyDensityThinning(buf: buf, cfg: cfg, border: border);
      }
    }

    // 5. Fill unpainted cells with a contrasting background color so no cell is left blank.
    final int total = rows * columns;
    final Color fallbackGround =
        groundColor ??
        (palette.length > 1 && palette.last != craft.primary
            ? palette.last
            : const Color(0xFFF5F0E6));
    for (int i = 0; i < total; i++) {
      buf.cells[i] ??= fallbackGround;
    }

    // 6. Preserve existing painted boxes last when fillEmptyOnly is enabled.
    if (cfg.fillEmptyOnly &&
        existingCells != null &&
        existingCells.length == total) {
      for (int i = 0; i < total; i++) {
        final Color? existing = existingCells[i];
        if (existing != null) {
          buf.cells[i] = ChartPalette.forceOpaque(existing);
        }
      }
    }

    return buf.cells;
  }

  static RandomPatternAlgorithm _resolveAlgorithm({
    required RandomPatternConfig cfg,
    required int rows,
    required int columns,
  }) {
    if (cfg.algorithm != RandomPatternAlgorithm.autoMix) {
      return cfg.algorithm;
    }

    final int pickSeed = cfg.seed ^ _autoMixSeedMix;
    final double aspect =
        math.max(rows, columns) / math.max(1, math.min(rows, columns));

    if (aspect >= 1.55) {
      const List<RandomPatternAlgorithm> elongatedChoices =
          <RandomPatternAlgorithm>[
            RandomPatternAlgorithm.tribalKilim,
            RandomPatternAlgorithm.chevronZigzag,
            RandomPatternAlgorithm.nordicStar,
            RandomPatternAlgorithm.floralBotanical,
            RandomPatternAlgorithm.ginghamPlaid,
          ];
      return elongatedChoices[pickSeed % elongatedChoices.length];
    }

    const List<RandomPatternAlgorithm> balancedChoices =
        <RandomPatternAlgorithm>[
          RandomPatternAlgorithm.nordicStar,
          RandomPatternAlgorithm.mandalaMedallion,
          RandomPatternAlgorithm.floralBotanical,
          RandomPatternAlgorithm.chevronZigzag,
          RandomPatternAlgorithm.tribalKilim,
          RandomPatternAlgorithm.diamondLattice,
          RandomPatternAlgorithm.ginghamPlaid,
          RandomPatternAlgorithm.basketWeave,
          RandomPatternAlgorithm.mosaicTile,
          RandomPatternAlgorithm.polkaScatter,
          RandomPatternAlgorithm.heartSampler,
          RandomPatternAlgorithm.christmasTree,
          RandomPatternAlgorithm.sacredCross,
          RandomPatternAlgorithm.stainedGlass,
        ];
    return balancedChoices[pickSeed % balancedChoices.length];
  }

  static ({Color? groundColor, List<Color> fgColors})
  _separateGroundAndForeground({
    required List<Color> palette,
    required PatternGroundMode groundMode,
  }) {
    if (groundMode == PatternGroundMode.unpainted) {
      return (groundColor: null, fgColors: palette);
    }

    if (palette.length == 1) {
      final Color single = palette[0];
      final Color synthesizedGround = _relativeLuminance(single) > 0.72
          ? const Color(0xFF1F242D)
          : const Color(0xFFFAF6ED);
      return (groundColor: synthesizedGround, fgColors: palette);
    }

    int bestIdx = 0;
    double bestScore = -1.0;
    final List<double> minContrasts = List<double>.filled(palette.length, 0.0);
    final List<double> scores = List<double>.filled(palette.length, 0.0);

    for (int i = 0; i < palette.length; i++) {
      double minC = double.infinity;
      double sumC = 0.0;
      for (int j = 0; j < palette.length; j++) {
        if (i == j) continue;
        final double cr = _contrastRatio(palette[i], palette[j]);
        if (cr < minC) minC = cr;
        sumC += cr;
      }
      final double avgC = sumC / math.max(1, palette.length - 1);
      final double score = minC * 2.0 + avgC;
      minContrasts[i] = minC;
      scores[i] = score;
      if (score > bestScore) {
        bestScore = score;
        bestIdx = i;
      }
    }

    // Preserve intentional ground color at index 0 when it offers strong contrast.
    if (minContrasts[0] >= 2.6 && scores[0] >= bestScore * 0.75) {
      bestIdx = 0;
    }

    final Color groundColor = palette[bestIdx];
    final List<Color> fgColors = <Color>[
      for (int i = 0; i < palette.length; i++)
        if (i != bestIdx) palette[i],
    ];
    return (
      groundColor: groundColor,
      fgColors: fgColors.isNotEmpty ? fgColors : palette,
    );
  }

  static double _relativeLuminance(Color c) => ColorUtils.relativeLuminance(c);

  static double _contrastRatio(Color a, Color b) =>
      ColorUtils.contrastRatio(a, b);

  // ---------------------------------------------------------------------------
  // Border Frame Layout & Renderer
  // ---------------------------------------------------------------------------

  static _BorderLayout _computeBorderLayout({
    required int rows,
    required int columns,
    required RandomPatternAlgorithm algorithm,
    required PatternBorderStyle borderStyle,
    required int borderThickness,
  }) {
    if (borderStyle == PatternBorderStyle.none) {
      return _BorderLayout.none(rows, columns);
    }

    if (algorithm == RandomPatternAlgorithm.tribalKilim) {
      final bool verticalRunner = rows >= columns;
      final int minorAxis = verticalRunner ? columns : rows;
      final int maxT = math.max(0, (minorAxis - 4) ~/ 2);
      final int t = math.min(borderThickness, maxT);
      if (t <= 0) {
        return _BorderLayout.none(rows, columns);
      }
      final int remaining = minorAxis - 2 * t;
      final int gutter = remaining >= 14 && t >= 2
          ? 2
          : (remaining >= 5 ? 1 : 0);
      final int inset = t + gutter;
      if (verticalRunner) {
        return _BorderLayout(
          mode: _BorderMode.leftRight,
          thickness: t,
          gutter: gutter,
          innerTop: 0,
          innerLeft: inset,
          innerRows: rows,
          innerCols: math.max(1, columns - 2 * inset),
        );
      } else {
        return _BorderLayout(
          mode: _BorderMode.topBottom,
          thickness: t,
          gutter: gutter,
          innerTop: inset,
          innerLeft: 0,
          innerRows: math.max(1, rows - 2 * inset),
          innerCols: columns,
        );
      }
    }

    if (algorithm == RandomPatternAlgorithm.chevronZigzag) {
      final int maxT = math.max(0, (rows - 6) ~/ 2);
      final int t = math.min(borderThickness, maxT);
      if (t <= 0) {
        return _BorderLayout.none(rows, columns);
      }
      final int remaining = rows - 2 * t;
      final int gutter = remaining >= 8 ? 1 : 0;
      final int inset = t + gutter;
      return _BorderLayout(
        mode: _BorderMode.topBottom,
        thickness: t,
        gutter: gutter,
        innerTop: inset,
        innerLeft: 0,
        innerRows: math.max(1, rows - 2 * inset),
        innerCols: columns,
      );
    }

    // Full 4-sided mitered frame for medallion, starLattice, floralRosette, weaveDraft.
    final int minDim = math.min(rows, columns);
    final int maxT = math.max(0, (minDim - 4) ~/ 2);
    final int t = math.min(borderThickness, maxT);
    if (t <= 0) {
      return _BorderLayout.none(rows, columns);
    }
    final int remaining = minDim - 2 * t;
    final int gutter = remaining >= 5 ? 1 : 0;
    final int inset = t + gutter;
    return _BorderLayout(
      mode: _BorderMode.fourSided,
      thickness: t,
      gutter: gutter,
      innerTop: inset,
      innerLeft: inset,
      innerRows: math.max(1, rows - 2 * inset),
      innerCols: math.max(1, columns - 2 * inset),
    );
  }

  static void _drawBorder({
    required _StitchBuffer buf,
    required _BorderLayout border,
    required PatternBorderStyle style,
    required PatternComplexity complexity,
    required _CraftPalette craft,
    required math.Random rng,
  }) {
    final int rows = buf.rows;
    final int cols = buf.columns;
    final int t = border.thickness;
    final int variant = rng.nextInt(2);

    switch (border.mode) {
      case _BorderMode.none:
        return;
      case _BorderMode.leftRight:
        for (int r = 0; r < rows; r++) {
          final int s = math.min(r, rows - 1 - r);
          for (int d = 0; d < t; d++) {
            final Color? color = _borderSample(
              d: d,
              t: t,
              s: s,
              style: style,
              complexity: complexity,
              craft: craft,
              variant: variant,
            );
            if (color != null) {
              buf.setGrid(r, d, color, _roleBorder);
              buf.setGrid(r, cols - 1 - d, color, _roleBorder);
            }
          }
        }
      case _BorderMode.topBottom:
        for (int c = 0; c < cols; c++) {
          final int s = math.min(c, cols - 1 - c);
          for (int d = 0; d < t; d++) {
            final Color? color = _borderSample(
              d: d,
              t: t,
              s: s,
              style: style,
              complexity: complexity,
              craft: craft,
              variant: variant,
            );
            if (color != null) {
              buf.setGrid(d, c, color, _roleBorder);
              buf.setGrid(rows - 1 - d, c, color, _roleBorder);
            }
          }
        }
      case _BorderMode.fourSided:
        // Top & bottom straight rails (between corners)
        for (int c = t; c < cols - t; c++) {
          final int s = math.min(c - t, (cols - t - 1) - c);
          for (int d = 0; d < t; d++) {
            final Color? color = _borderSample(
              d: d,
              t: t,
              s: s,
              style: style,
              complexity: complexity,
              craft: craft,
              variant: variant,
            );
            if (color != null) {
              buf.setGrid(d, c, color, _roleBorder);
              buf.setGrid(rows - 1 - d, c, color, _roleBorder);
            }
          }
        }
        // Left & right straight rails (between corners)
        for (int r = t; r < rows - t; r++) {
          final int s = math.min(r - t, (rows - t - 1) - r);
          for (int d = 0; d < t; d++) {
            final Color? color = _borderSample(
              d: d,
              t: t,
              s: s,
              style: style,
              complexity: complexity,
              craft: craft,
              variant: variant,
            );
            if (color != null) {
              buf.setGrid(r, d, color, _roleBorder);
              buf.setGrid(r, cols - 1 - d, color, _roleBorder);
            }
          }
        }
        // Symmetric mitered t x t corners
        for (int dr = 0; dr < t; dr++) {
          for (int dc = 0; dc < t; dc++) {
            final Color? color = _cornerSample(
              dr: dr,
              dc: dc,
              t: t,
              style: style,
              complexity: complexity,
              craft: craft,
            );
            if (color != null) {
              buf.setGrid(dr, dc, color, _roleBorder);
              buf.setGrid(dr, cols - 1 - dc, color, _roleBorder);
              buf.setGrid(rows - 1 - dr, dc, color, _roleBorder);
              buf.setGrid(rows - 1 - dr, cols - 1 - dc, color, _roleBorder);
            }
          }
        }
    }
  }

  static Color? _borderSample({
    required int d,
    required int t,
    required int s,
    required PatternBorderStyle style,
    required PatternComplexity complexity,
    required _CraftPalette craft,
    required int variant,
  }) {
    final Color c1 = craft.primary;
    final Color c2 = craft.secondary;
    final Color c3 = craft.accent;
    final bool multi = craft.count >= 2;
    final bool tri = craft.count >= 3;

    switch (style) {
      case PatternBorderStyle.none:
        return null;
      case PatternBorderStyle.stripe:
        if (t == 1) return c1;
        if (t == 2) {
          if (d == 0) return c1;
          if (complexity == PatternComplexity.intricate && multi) {
            return s.isEven ? c2 : null;
          }
          return multi ? c2 : c1;
        }
        if (t == 3) {
          if (d == 0) return c1;
          if (d == 1) {
            if (complexity == PatternComplexity.simple) return null;
            return multi ? (s.isEven ? c2 : (tri ? c3 : null)) : null;
          }
          return multi ? (tri ? c3 : c1) : c1;
        }
        // t == 4
        if (d == 0) return c1;
        if (d == 1) return complexity == PatternComplexity.simple ? null : c2;
        if (d == 2) return tri ? c3 : (multi ? null : c2);
        return c1;

      case PatternBorderStyle.checkered:
        if (t == 1) {
          return s.isEven ? c1 : (multi ? c2 : null);
        }
        if (t == 2) {
          final int block = s ~/ 2;
          final bool on = (block + d).isEven;
          if (variant == 0) {
            return (s + d).isEven ? c1 : (multi ? c2 : null);
          }
          return on ? c1 : (multi ? c2 : null);
        }
        if (t == 3) {
          if (d == 0) return c1;
          if (d == 2) return multi ? c2 : c1;
          final int block = s ~/ 2;
          if (block.isEven) return tri ? c3 : c1;
          return multi ? c2 : null;
        }
        // t == 4: classic kilim framed block checker
        if (d == 0 || d == 3) return c1;
        final int block = s ~/ 2;
        final bool alt = (block + d).isEven;
        return alt ? c2 : (tri ? c3 : null);

      case PatternBorderStyle.zigzag:
        if (t == 1) {
          return (s % 3 == 0) ? c1 : ((s % 3 == 1 && multi) ? c2 : null);
        }
        if (t == 2) {
          final int wave = _triWave(s, 1);
          if (d == wave) return c1;
          if (complexity != PatternComplexity.simple &&
              (s % 2 == 0) &&
              d == 1 - wave) {
            return tri ? c3 : (multi ? c2 : null);
          }
          return null;
        }
        if (t == 3) {
          final int wave = _triWave(s, 2);
          if (d == wave) return c1;
          if (multi && (d == wave - 1 || d == wave + 1) && s.isEven) {
            return c2;
          }
          if (complexity == PatternComplexity.intricate &&
              (d == 0 || d == 2) &&
              s % 4 == 2) {
            return tri ? c3 : c2;
          }
          return null;
        }
        // t == 4
        if (d == 0 && complexity != PatternComplexity.simple) {
          return s.isEven ? c1 : null;
        }
        final int wave =
            _triWave(s, 2) + (complexity == PatternComplexity.simple ? 0 : 1);
        final int wClamped = wave.clamp(0, 3);
        if (d == wClamped) return c1;
        if (multi && d == (wClamped - 1).clamp(0, 3)) return c2;
        if (tri && d == 3 && s % 4 == 0) return c3;
        return null;
    }
  }

  static Color? _cornerSample({
    required int dr,
    required int dc,
    required int t,
    required PatternBorderStyle style,
    required PatternComplexity complexity,
    required _CraftPalette craft,
  }) {
    final Color c1 = craft.primary;
    final Color c2 = craft.secondary;
    final Color c3 = craft.accent;
    final bool multi = craft.count >= 2;
    final bool tri = craft.count >= 3;

    if (t == 1) return c1;
    final int d = math.min(dr, dc);

    switch (style) {
      case PatternBorderStyle.none:
        return null;
      case PatternBorderStyle.stripe:
        if (d == 0) return c1;
        if (dr == t - 1 && dc == t - 1) {
          return tri ? c3 : (multi ? c2 : c1);
        }
        if (d == 1 && complexity == PatternComplexity.simple && t >= 3) {
          return null;
        }
        return multi ? c2 : c1;
      case PatternBorderStyle.checkered:
        // Symmetric corner anchor rosette like traditional kilims (Image 2).
        if (d == 0) return c1;
        if (dr == dc && dr == t - 1) return tri ? c3 : c1;
        return multi ? c2 : null;
      case PatternBorderStyle.zigzag:
        if (dr + dc == t - 1) return c1;
        if (dr == dc && dr == 0) return tri ? c3 : (multi ? c2 : c1);
        if (dr == t - 1 && dc == t - 1 && multi) return c2;
        return null;
    }
  }

  static int _triWave(int s, int maxAmp) {
    if (maxAmp <= 0) return 0;
    final int period = maxAmp * 2;
    final int m = s % period;
    return m <= maxAmp ? m : period - m;
  }

  static void _generateDiamondLattice({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required math.Random rng,
  }) {
    final int tw = math.max(4, cfg.tileWidth);
    final int th = math.max(4, cfg.tileHeight);
    final int halfW = tw ~/ 2;
    final int halfH = th ~/ 2;
    final Color primary = craft.primary;
    final Color secondary = craft.secondary;
    final Color accent = craft.accent;

    for (int ir = 0; ir < buf.innerRows; ir++) {
      for (int ic = 0; ic < buf.innerCols; ic++) {
        final int tileCol = ic ~/ tw;
        final int drop = (cfg.halfDropOffset && tileCol.isOdd) ? halfH : 0;
        final int lx = ic % tw;
        final int ly = (ir + drop) % th;
        final double dx = (lx - halfW).abs() / math.max(1, halfW);
        final double dy = (ly - halfH).abs() / math.max(1, halfH);
        final double d = dx + dy;

        if ((d - 1.0).abs() <= 0.16) {
          buf.setInner(ir, ic, primary, _rolePrimary);
        } else if (cfg.complexity != PatternComplexity.simple &&
            (d - 0.55).abs() <= 0.14) {
          buf.setInner(ir, ic, secondary, _roleSecondary);
        } else if (d <= 0.22) {
          buf.setInner(ir, ic, accent, _roleAccent);
        } else if (cfg.complexity == PatternComplexity.intricate &&
            (lx == 0 || ly == 0) &&
            ((ic + ir) % 2 == 0)) {
          buf.setInner(ir, ic, secondary, _roleSecondary);
        }
      }
    }
  }

  static void _generateGinghamPlaid({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required math.Random rng,
  }) {
    final int tw = math.max(4, cfg.tileWidth);
    final int th = math.max(4, cfg.tileHeight);
    final int halfW = math.max(2, tw ~/ 2);
    final int halfH = math.max(2, th ~/ 2);
    final Color primary = craft.primary;
    final Color secondary = craft.secondary;
    final Color accent = craft.accent;

    for (int ir = 0; ir < buf.innerRows; ir++) {
      final int ly = ir % th;
      final bool inHBand = ly < halfH;
      final bool isHStripe =
          cfg.complexity != PatternComplexity.simple &&
          (ly == halfH || ly == th - 1);

      for (int ic = 0; ic < buf.innerCols; ic++) {
        final int lx = ic % tw;
        final bool inVBand = lx < halfW;
        final bool isVStripe =
            cfg.complexity != PatternComplexity.simple &&
            (lx == halfW || lx == tw - 1);

        if (isHStripe || isVStripe) {
          buf.setInner(ir, ic, accent, _roleAccent);
        } else if (inHBand && inVBand) {
          buf.setInner(ir, ic, primary, _rolePrimary);
        } else if (inHBand || inVBand) {
          if ((ic + ir).isEven || cfg.complexity == PatternComplexity.intricate) {
            buf.setInner(ir, ic, secondary, _roleSecondary);
          }
        }
      }
    }
  }

  static void _generateMosaicTile({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required math.Random rng,
  }) {
    final int tw = math.max(5, cfg.tileWidth);
    final int th = math.max(5, cfg.tileHeight);
    final int cx = tw ~/ 2;
    final int cy = th ~/ 2;
    final Color primary = craft.primary;
    final Color secondary = craft.secondary;
    final Color accent = craft.accent;

    for (int ir = 0; ir < buf.innerRows; ir++) {
      final int ly = ir % th;
      for (int ic = 0; ic < buf.innerCols; ic++) {
        final int lx = ic % tw;
        final int dx = (lx - cx).abs();
        final int dy = (ly - cy).abs();
        final int chebyshev = math.max(dx, dy);
        final int manhattan = dx + dy;

        if (lx == 0 || ly == 0) {
          buf.setInner(ir, ic, primary, _rolePrimary);
        } else if (chebyshev <= 1) {
          buf.setInner(ir, ic, accent, _roleAccent);
        } else if (manhattan == math.max(2, math.min(cx, cy))) {
          buf.setInner(ir, ic, secondary, _roleSecondary);
        } else if (cfg.complexity == PatternComplexity.intricate &&
            dx == dy &&
            dx > 1) {
          buf.setInner(ir, ic, primary, _rolePrimary);
        }
      }
    }
  }

  static void _generatePolkaScatter({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required math.Random rng,
  }) {
    final int tw = math.max(4, cfg.tileWidth);
    final int th = math.max(4, cfg.tileHeight);
    final int radius = cfg.complexity == PatternComplexity.simple ? 1 : 2;
    final int halfH = th ~/ 2;

    for (int ir = 0; ir < buf.innerRows; ir++) {
      for (int ic = 0; ic < buf.innerCols; ic++) {
        final int tileCol = ic ~/ tw;
        final int drop = (cfg.halfDropOffset && tileCol.isOdd) ? halfH : 0;
        final int tileRow = (ir + drop) ~/ th;
        final int lx = ic % tw;
        final int ly = (ir + drop) % th;
        final int cx = tw ~/ 2;
        final int cy = th ~/ 2;
        final int dx = (lx - cx).abs();
        final int dy = (ly - cy).abs();

        final int colorIdx = (tileCol + tileRow) % 3;
        final Color dotColor = switch (colorIdx) {
          0 => craft.primary,
          1 => craft.secondary,
          _ => craft.accent,
        };
        if (dx + dy <= radius) {
          buf.setInner(ir, ic, dotColor, _rolePrimary);
        } else if (cfg.complexity == PatternComplexity.intricate &&
            lx == 0 &&
            ly == 0) {
          buf.setInner(ir, ic, craft.accent, _roleAccent);
        }
      }
    }
  }

  static void _generateHeartSampler({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required math.Random rng,
  }) {
    const List<String> heartMask = <String>[
      '.XX.XX.',
      'XXXXXXX',
      'XXXXXXX',
      '.XXXXX.',
      '..XXX..',
      '...X...',
    ];
    const int maskH = 6;
    const int maskW = 7;
    final int tw = math.max(maskW + 2, cfg.tileWidth);
    final int th = math.max(maskH + 2, cfg.tileHeight);
    final int padX = (tw - maskW) ~/ 2;
    final int padY = (th - maskH) ~/ 2;
    final int halfH = th ~/ 2;

    for (int ir = 0; ir < buf.innerRows; ir++) {
      for (int ic = 0; ic < buf.innerCols; ic++) {
        final int tileCol = ic ~/ tw;
        final int drop = (cfg.halfDropOffset && tileCol.isOdd) ? halfH : 0;
        final int tileRow = (ir + drop) ~/ th;
        final int lx = ic % tw;
        final int ly = (ir + drop) % th;

        final int mx = lx - padX;
        final int my = ly - padY;
        if (mx >= 0 && mx < maskW && my >= 0 && my < maskH) {
          if (heartMask[my][mx] == 'X') {
            final int colorIdx = (tileCol + tileRow) % 3;
            final Color heartColor = switch (colorIdx) {
              0 => craft.primary,
              1 => craft.secondary,
              _ => craft.accent,
            };
            buf.setInner(ir, ic, heartColor, _rolePrimary);
          }
        } else if (cfg.complexity != PatternComplexity.simple &&
            lx == 0 &&
            ly == 0) {
          buf.setInner(ir, ic, craft.accent, _roleAccent);
        }
      }
    }
  }

  static void _generateChristmasTree({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required math.Random rng,
  }) {
    // 5 distinct Christmas & holiday motifs:
    // 0: Classic Evergreen Tree, 1: Garland Pine, 2: Festive Wreath,
    // 3: Christmas Bell, 4: Gift Box with Bow.
    const List<List<String>> masks = <List<String>>[
      <String>[
        '....S....',
        '...SSS...',
        '....T....',
        '...TTT...',
        '..TOTTT..',
        '...TTT...',
        '..TTTOT..',
        '.TTTTTTT.',
        '.TOTTTOT.',
        'TTTTTTTTT',
        '...WWW...',
      ],
      <String>[
        '....S....',
        '....T....',
        '...TTT...',
        '..TTOOT..',
        '.TTTTTTT.',
        '..OOTTT..',
        '.TTTTTTT.',
        'TTTOOTTTT',
        'TTTTTTTTT',
        '...WWW...',
        '..WWWWW..',
      ],
      <String>[
        '..SSSSS..',
        '.STTTTTS.',
        'ST.OOO.TS',
        'ST.....TS',
        'ST.....TS',
        'ST.OOO.TS',
        '.STTTTTS.',
        '..SSWSS..',
        '...WWW...',
      ],
      <String>[
        '...SSS...',
        '..SWWWS..',
        '...TTT...',
        '..TTTTT..',
        '..TTTTT..',
        '.TTTTTTT.',
        '.TTTTTTT.',
        'TTTTTTTTT',
        '....O....',
      ],
      <String>[
        '..SS.SS..',
        '.S.SSS.S.',
        '..SSSSS..',
        'TTTTTTTTT',
        'TTTTSTTTT',
        'TTTTSTTTT',
        'TTTTTTTTT',
        'TTTTSTTTT',
        'TTTTTTTTT',
      ],
    ];

    final int variant = rng.nextInt(masks.length);
    final List<String> treeMask = masks[variant];
    final int maskH = treeMask.length;
    final int maskW = treeMask.first.length;
    final int tw = math.max(maskW + 2, cfg.tileWidth);
    final int th = math.max(maskH + 2, cfg.tileHeight);
    final int padX = (tw - maskW) ~/ 2;
    final int padY = (th - maskH) ~/ 2;
    final int halfH = th ~/ 2;
    final bool showOrnaments = cfg.complexity != PatternComplexity.simple;
    final bool showSnow = cfg.complexity == PatternComplexity.intricate;

    for (int ir = 0; ir < buf.innerRows; ir++) {
      for (int ic = 0; ic < buf.innerCols; ic++) {
        final int tileCol = ic ~/ tw;
        final int drop = (cfg.halfDropOffset && tileCol.isOdd) ? halfH : 0;
        final int tileRow = (ir + drop) ~/ th;
        final int lx = ic % tw;
        final int ly = (ir + drop) % th;

        final int mx = lx - padX;
        final int my = ly - padY;
        if (mx >= 0 && mx < maskW && my >= 0 && my < maskH) {
          final String ch = treeMask[my][mx];
          if (ch == 'S') {
            buf.setInner(ir, ic, craft.accent, _roleAccent);
          } else if (ch == 'T') {
            buf.setInner(ir, ic, craft.primary, _rolePrimary);
          } else if (ch == 'O') {
            final Color ornament = showOrnaments
                ? ((tileCol + tileRow).isEven ? craft.secondary : craft.accent)
                : craft.primary;
            buf.setInner(
              ir,
              ic,
              ornament,
              showOrnaments ? _roleSecondary : _rolePrimary,
            );
          } else if (ch == 'W') {
            buf.setInner(ir, ic, craft.secondary, _roleSecondary);
          }
        } else if (showSnow &&
            ((lx + ly * 3 + tileCol + tileRow) % 11 == 0) &&
            rng.nextInt(3) == 0) {
          buf.setInner(ir, ic, craft.accent, _roleAccent);
        }
      }
    }
  }

  static void _generateSacredCross({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required math.Random rng,
  }) {
    // 5 distinct Christian & church motifs:
    // 0: Latin Cross, 1: Celtic Ringed Cross, 2: Jerusalem Cross,
    // 3: Sanctuary Chalice & Cross, 4: Chapel Steeple & Cross.
    const List<List<String>> masks = <List<String>>[
      <String>[
        '...C...',
        '...C...',
        '.CCJCC.',
        '...C...',
        '...C...',
        '...C...',
        '...C...',
        '...C...',
        '..CCC..',
      ],
      <String>[
        '...C...',
        '.J.C.J.',
        '.CCJCC.',
        '.J.C.J.',
        '...C...',
        '...C...',
        '...C...',
        '...C...',
        '..CCC..',
      ],
      <String>[
        '..CCC..',
        '...C...',
        'C.CJ.CC',
        'CCCJCCC',
        'C.CJ.CC',
        '...C...',
        '..CCC..',
        '...C...',
        '..CCC..',
      ],
      <String>[
        '...J...',
        '..JJJ..',
        '...J...',
        '.CCCCC.',
        '.CCCCC.',
        '..CCC..',
        '...C...',
        '...C...',
        '.CCCCC.',
      ],
      <String>[
        '...J...',
        '..JJJ..',
        '...C...',
        '..CCC..',
        '.CCCCC.',
        '.CCJCC.',
        '.CC.CC.',
        '.CC.CC.',
        'CCCCCCC',
      ],
    ];

    final int variant = rng.nextInt(masks.length);
    final List<String> crossMask = masks[variant];
    final int maskH = crossMask.length;
    final int maskW = crossMask.first.length;
    final int tw = math.max(maskW + 2, cfg.tileWidth);
    final int th = math.max(maskH + 2, cfg.tileHeight);
    final int padX = (tw - maskW) ~/ 2;
    final int padY = (th - maskH) ~/ 2;
    final int halfH = th ~/ 2;
    final bool showJewel = cfg.complexity != PatternComplexity.simple;
    final bool showRays = cfg.complexity == PatternComplexity.intricate;

    for (int ir = 0; ir < buf.innerRows; ir++) {
      for (int ic = 0; ic < buf.innerCols; ic++) {
        final int tileCol = ic ~/ tw;
        final int drop = (cfg.halfDropOffset && tileCol.isOdd) ? halfH : 0;
        final int tileRow = (ir + drop) ~/ th;
        final int lx = ic % tw;
        final int ly = (ir + drop) % th;

        final int mx = lx - padX;
        final int my = ly - padY;
        if (mx >= 0 && mx < maskW && my >= 0 && my < maskH) {
          final String ch = crossMask[my][mx];
          if (ch == 'C') {
            final Color beamColor =
                (tileCol + tileRow).isEven ? craft.primary : craft.secondary;
            buf.setInner(ir, ic, beamColor, _rolePrimary);
          } else if (ch == 'J') {
            buf.setInner(
              ir,
              ic,
              showJewel ? craft.accent : craft.primary,
              showJewel ? _roleAccent : _rolePrimary,
            );
          }
        } else if (showRays &&
            ((lx == 0 && ly == 0) ||
                (lx == tw - 1 && ly == 0) ||
                (lx == 0 && ly == th - 1))) {
          buf.setInner(ir, ic, craft.accent, _roleAccent);
        }
      }
    }
  }

  static void _generateStainedGlass({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required math.Random rng,
  }) {
    final int tw = math.max(6, cfg.tileWidth);
    final int th = math.max(8, cfg.tileHeight);
    final double hx = tw * 0.5;
    final double hy = th * 0.5;
    // 5 distinct cathedral stained-glass leadwork designs:
    // 0: Rose Window Medallion, 1: Gothic Lancet Arch, 2: Diamond Quarry,
    // 3: Quatrefoil Tracery, 4: Sunburst Cathedral Pane.
    final int variant = rng.nextInt(5);

    for (int ir = 0; ir < buf.innerRows; ir++) {
      for (int ic = 0; ic < buf.innerCols; ic++) {
        final int tileCol = ic ~/ tw;
        final int tileRow = ir ~/ th;
        final int lx = ic % tw;
        final int ly = ir % th;

        final double dx = (lx + 0.5 - hx) / math.max(1.0, hx);
        final double dy = (ly + 0.5 - hy) / math.max(1.0, hy);
        final double dist = math.sqrt(dx * dx + dy * dy);
        final double manhattan = dx.abs() + dy.abs();

        final bool isOuterFrame =
            lx == 0 || ly == 0 || lx == tw - 1 || ly == th - 1;
        final bool isVariantLead = switch (variant) {
          0 =>
            (cfg.complexity != PatternComplexity.simple &&
                    (lx == tw ~/ 2 || ly == th ~/ 2)) ||
                (cfg.complexity == PatternComplexity.intricate &&
                    (dist - 0.58).abs() < 0.12),
          1 =>
            (lx == tw ~/ 2) ||
                (ly < th ~/ 2 && (dx.abs() + (dy + 0.35).abs() - 0.85).abs() < 0.14),
          2 => (manhattan - 0.85).abs() < 0.14 || (lx == tw ~/ 2 && ly == th ~/ 2),
          3 =>
            ((dx.abs() - 0.4).abs() < 0.12 && dy.abs() < 0.55) ||
                ((dy.abs() - 0.4).abs() < 0.12 && dx.abs() < 0.55),
          _ =>
            (dx.abs() - dy.abs()).abs() < 0.15 ||
                (cfg.complexity != PatternComplexity.simple && ly == th ~/ 2),
        };

        if (isOuterFrame || isVariantLead) {
          buf.setInner(ir, ic, craft.primary, _rolePrimary);
          continue;
        }

        if (dist < 0.36) {
          buf.setInner(ir, ic, craft.accent, _roleAccent);
        } else {
          final int sector = switch (variant) {
            1 => (lx < hx ? 0 : 1) + (ly < hy ? 0 : 2),
            2 => manhattan < 0.85 ? 0 : 1,
            3 => (dx.abs() < 0.45 && dy.abs() < 0.45) ? 2 : (lx < hx ? 0 : 1),
            4 => (dx * dy >= 0 ? 0 : 1) + (ly < hy ? 0 : 1),
            _ => (lx < hx ? 0 : 1) + (ly < hy ? 0 : 2),
          };
          final int paneIdx = (tileCol + tileRow + variant + sector) % 3;
          final Color paneColor = switch (paneIdx) {
            0 => craft.secondary,
            1 => craft.accent,
            _ => craft.primary,
          };
          buf.setInner(ir, ic, paneColor, _roleSecondary);
        }
      }
    }
  }

  // ---------------------------------------------------------------------------
  // 1. Star & Lattice (8-Point Selbu / Nordic Stars & Diamond Trellises)
  // ---------------------------------------------------------------------------

  static void _generateStarLattice({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required math.Random rng,
  }) {
    final int h = buf.innerRows;
    final int w = buf.innerCols;
    final int tw = cfg.tileWidth;
    final int th = cfg.tileHeight;
    final double midR = (h - 1) * 0.5;
    final double midC = (w - 1) * 0.5;
    final double hx = math.max(1.0, tw * 0.5);
    final double hy = math.max(1.0, th * 0.5);
    final int minTile = math.min(tw, th);
    final int variant = rng.nextInt(4);
    final bool showTrellis =
        cfg.complexity == PatternComplexity.intricate ||
        (variant == 2 && cfg.complexity != PatternComplexity.simple);
    final bool showCornerCrosses =
        cfg.complexity != PatternComplexity.simple && minTile >= 7;

    for (int r = 0; r < h; r++) {
      for (int c = 0; c < w; c++) {
        final double dcGlobal = c - midC;
        final int tileCol = (dcGlobal / tw + 1e-6).round();
        final double localC = dcGlobal - tileCol * tw;

        final double rowShift = (cfg.halfDropOffset && tileCol.abs().isOdd)
            ? (th * 0.5)
            : 0.0;
        final double drGlobal = (r - midR) - rowShift;
        final int tileRow = (drGlobal / th + 1e-6).round();
        final double localR = drGlobal - tileRow * th;

        final double ax = localC.abs();
        final double ay = localR.abs();

        if (minTile <= 4) {
          // Crisp mini-star cross for small tile sizes (2..4)
          final double manhBoxes = ax + ay;
          if (ax < 0.6 && ay < 0.6) {
            buf.setInner(r, c, craft.accent, _roleAccent);
          } else if (manhBoxes <= math.max(1.1, minTile * 0.45)) {
            buf.setInner(r, c, craft.primary, _rolePrimary);
          } else if (cfg.complexity == PatternComplexity.intricate &&
              (ax - hx).abs() < 0.6 &&
              (ay - hy).abs() < 0.6) {
            buf.setInner(r, c, craft.secondary, _roleSecondary);
          }
          continue;
        }

        final double nx = ax / hx;
        final double ny = ay / hy;
        final double u = math.min(nx, ny);
        final double v = math.max(nx, ny);
        final double diagDiff = (nx - ny).abs();
        final double manhNorm = nx + ny;

        // Corner intersection 4-dot crosses (wrapping cleanly across tile edges)
        final double cornerGapX = hx - ax;
        final double cornerGapY = hy - ay;
        final double cornerDist = cornerGapX + cornerGapY;
        if (showCornerCrosses &&
            cornerDist >= 0.45 &&
            cornerDist <= 1.85 &&
            (cornerGapX < 0.7 || cornerGapY < 0.7 || cornerDist >= 1.1)) {
          buf.setInner(
            r,
            c,
            craft.count >= 2 ? craft.secondary : craft.primary,
            _roleSecondary,
          );
          continue;
        }
        if (cfg.complexity == PatternComplexity.intricate &&
            cornerDist < 0.45 &&
            craft.count >= 3) {
          buf.setInner(r, c, craft.accent, _roleAccent);
          continue;
        }

        // Diamond trellis frame weaving between adjacent stars
        if (showTrellis && minTile >= 9) {
          final double trellisDiff = (manhNorm - 0.98).abs();
          if (trellisDiff <= 0.10) {
            final bool dotted = variant == 2;
            final bool keep =
                !dotted || ((localC.round() + localR.round()).isEven);
            if (keep) {
              buf.setInner(
                r,
                c,
                variant == 2 ? craft.primary : craft.secondary,
                variant == 2 ? _rolePrimary : _roleSecondary,
              );
              continue;
            }
          }
        }

        if (minTile <= 8) {
          // Small crisp 8-point star (5..8 boxes)
          if (ax < 0.6 && ay < 0.6) {
            if (variant != 0 || craft.count >= 3) {
              buf.setInner(r, c, craft.accent, _roleAccent);
            }
          } else if (u < 0.21 && v <= 0.85) {
            buf.setInner(
              r,
              c,
              variant == 1 && craft.count >= 2
                  ? craft.secondary
                  : craft.primary,
              variant == 1 ? _roleSecondary : _rolePrimary,
            );
          } else if (diagDiff <= 0.24 && v >= 0.28 && v <= 0.80 && u >= 0.20) {
            buf.setInner(r, c, craft.primary, _rolePrimary);
          }
          continue;
        }

        // Full Nordic / Selbu / Poinsettia 8-point star (9..32 boxes)
        final double maxArm = showTrellis ? 0.76 : 0.90;
        final double minAxisGap = minTile >= 14 ? 1.45 : 0.95;
        final double diagExtent = showTrellis ? 0.44 : maxArm * 0.88;

        // 1. Center jewel / Selbu hollow diamond core
        final double coreRadius = minTile >= 16 ? 2.2 : 1.2;
        if (ax + ay <= coreRadius) {
          if (ax < 0.6 && ay < 0.6) {
            if (variant != 0 || cfg.complexity == PatternComplexity.intricate) {
              buf.setInner(r, c, craft.accent, _roleAccent);
            }
          } else if ((ax + ay - coreRadius).abs() <= 0.65 && variant != 1) {
            buf.setInner(r, c, craft.primary, _rolePrimary);
          }
          continue;
        }

        // 2. Diagonal 45° arms separated from cardinal arms by a clean channel
        if (math.min(ax, ay) >= minAxisGap &&
            v <= diagExtent &&
            (!showTrellis || manhNorm <= 0.84)) {
          final double tDiag = ((v - 0.14) / math.max(0.1, diagExtent - 0.14))
              .clamp(0.0, 1.0);
          final double petalProfile = variant == 3
              ? 0.22 * (1.0 - tDiag * 0.65)
              : 0.14 + 0.26 * math.sin(tDiag * math.pi);
          if (diagDiff <= petalProfile) {
            // Hollow interior slits or hatched veins for crisp cross-stitch detail
            final bool insideHollow =
                (variant == 0 &&
                    diagDiff < petalProfile * 0.34 &&
                    tDiag > 0.22 &&
                    tDiag < 0.76 &&
                    minTile >= 13) ||
                (variant == 1 &&
                    diagDiff < petalProfile * 0.45 &&
                    tDiag > 0.20 &&
                    tDiag < 0.78 &&
                    ((localC.round() + localR.round()).isOdd));
            if (!insideHollow) {
              buf.setInner(r, c, craft.primary, _rolePrimary);
            } else if (variant == 1 &&
                cfg.complexity == PatternComplexity.intricate &&
                craft.count >= 3 &&
                tDiag > 0.35 &&
                tDiag < 0.60 &&
                diagDiff < 0.08) {
              buf.setInner(r, c, craft.accent, _roleAccent);
            }
            continue;
          }
        }

        // 3. Cardinal arms (straight lance or feathered sprig)
        if (u <= 0.30 && v <= maxArm && (!showTrellis || manhNorm <= 0.84)) {
          final double tCard = v / maxArm;
          if (variant == 1) {
            // Feathered evergreen sprig along cardinal axes (Image 1 style)
            final Color sprigColor = craft.count >= 2
                ? craft.secondary
                : craft.primary;
            final double sprigSpan = 0.27 * (1.0 - tCard * 0.72);
            final bool onSpine = math.min(ax, ay) < 0.6;
            final bool onFeather =
                u <= sprigSpan && ((maxBox(ax, ay) + minBox(ax, ay)) % 2 == 0);
            if (onSpine || onFeather) {
              buf.setInner(r, c, sprigColor, _roleSecondary);
            }
          } else {
            // Selbu / Lattice pointed cardinal diamond petal
            final double cardHalfW =
                0.24 * math.sin(tCard * math.pi).clamp(0.18, 1.0);
            if (u <= cardHalfW) {
              final bool slit =
                  math.min(ax, ay) < 0.6 &&
                  tCard > 0.22 &&
                  tCard < 0.74 &&
                  minTile >= 13;
              if (!slit) {
                buf.setInner(r, c, craft.primary, _rolePrimary);
              } else if (cfg.complexity == PatternComplexity.intricate &&
                  craft.count >= 3 &&
                  (tCard - 0.48).abs() < 0.08) {
                buf.setInner(r, c, craft.accent, _roleAccent);
              }
            }
          }
        }
      }
    }
  }

  static int maxBox(double a, double b) => math.max(a.round(), b.round());
  static int minBox(double a, double b) => math.min(a.round(), b.round());

  // ---------------------------------------------------------------------------
  // 2. Framed Medallion (Concentric Stepped Kilim / Tapestry Medallion)
  // ---------------------------------------------------------------------------

  static void _generateMedallion({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required math.Random rng,
  }) {
    final int h = buf.innerRows;
    final int w = buf.innerCols;
    final double cx = (w - 1) * 0.5;
    final double cy = (h - 1) * 0.5;
    final double hx = math.max(1.0, w * 0.5);
    final double hy = math.max(1.0, h * 0.5);

    final int avgTile = ((cfg.tileWidth + cfg.tileHeight) * 0.5).round();
    final int bandStep = avgTile <= 6 ? 1 : (avgTile <= 15 ? 2 : 3);
    final double aspectBias = cfg.linkTileDimensions
        ? 1.0
        : (cfg.tileWidth / cfg.tileHeight).clamp(0.68, 1.45);
    final int variant = rng.nextInt(3);

    final bool hasInnerFrame =
        math.min(w, h) >= 12 && cfg.complexity != PatternComplexity.simple;
    final double frameMargin = hasInnerFrame ? 2.0 : 0.0;
    final double maxDiamondR = math.max(
      2.0,
      math.min(hx - frameMargin, hy - frameMargin) * 0.94,
    );

    // 1. Chamfered octagonal inner frame (like Image 2)
    if (hasInnerFrame) {
      final int chamfer = math.max(2, math.min(w, h) ~/ 7);
      for (int r = 0; r < h; r++) {
        for (int c = 0; c < w; c++) {
          final int dr = math.min(r, h - 1 - r);
          final int dc = math.min(c, w - 1 - c);
          final bool onChamfer =
              (dr + dc == chamfer) && dr < chamfer && dc < chamfer;
          final bool onEdge =
              ((dr == 0 && dc >= chamfer) || (dc == 0 && dr >= chamfer));
          if (onEdge || onChamfer) {
            buf.setInner(r, c, craft.primary, _rolePrimary);
          } else if (cfg.complexity == PatternComplexity.intricate &&
              ((dr == 1 && dc >= chamfer) ||
                  (dc == 1 && dr >= chamfer) ||
                  (dr + dc == chamfer + 1 && dr <= chamfer && dc <= chamfer))) {
            buf.setInner(
              r,
              c,
              craft.count >= 3 ? craft.accent : craft.secondary,
              _roleExtra,
            );
          }
        }
      }
    }

    // 2. Central concentric stepped diamond medallion + serrated teeth / corner brackets
    final List<Color> ringColors = <Color>[
      craft.primary,
      craft.secondary,
      if (craft.count >= 3) craft.accent,
      if (craft.count >= 4) craft.extra,
    ];

    for (int r = 0; r < h; r++) {
      for (int c = 0; c < w; c++) {
        final double dx = (c - cx).abs();
        final double dy = (r - cy).abs();
        final double m = dx / aspectBias + dy;

        if (m <= maxDiamondR) {
          // Core jewel / 4-dot star
          if (m <= 0.85) {
            buf.setInner(r, c, craft.accent, _roleAccent);
            continue;
          }
          if (m <= 1.85 && variant != 0) {
            if (dx < 0.6 || dy < 0.6) {
              buf.setInner(r, c, craft.primary, _rolePrimary);
            }
            continue;
          }

          if (variant == 1 && m >= maxDiamondR * 0.68) {
            // Serrated stepped outer spikes (Image 3 style)
            final double serration = ((dx - dy).abs() % 3.0);
            final double limit = maxDiamondR - serration * 0.9;
            if (m <= limit) {
              buf.setInner(r, c, craft.primary, _rolePrimary);
            }
            continue;
          }

          final int ringIdx = (m / bandStep).floor();
          if (variant == 2) {
            // Hollow nested diamond outlines with breathing gaps
            final bool onRingLine = (m % (bandStep + 1)) < 1.1;
            if (onRingLine) {
              final Color col = ringColors[ringIdx % ringColors.length];
              final int role = (ringIdx % 3) + 1;
              buf.setInner(r, c, col, role);
            }
          } else {
            // Concentric stepped rings with breathing ground/open spacers
            final int cycleLen = ringColors.length + 1;
            final int slot = ringIdx % cycleLen;
            final bool leaveGap =
                slot == ringColors.length ||
                (cfg.complexity == PatternComplexity.simple && ringIdx.isOdd);
            if (!leaveGap) {
              final Color col = ringColors[slot];
              final int role = (slot % 3) + 1;
              buf.setInner(r, c, col, role);
            }
          }
        } else {
          // Corner anchor brackets & apex tips outside the main diamond
          final int dr = math.min(r, h - 1 - r);
          final int dc = math.min(c, w - 1 - c);
          final int margin = hasInnerFrame ? 3 : 1;
          final int cDist = (dr - margin) + (dc - margin);
          final int cornerSpan = math.max(2, (math.min(w, h) * 0.18).round());

          if (dr >= margin &&
              dc >= margin &&
              cDist >= 0 &&
              cDist <= cornerSpan) {
            if (cfg.complexity == PatternComplexity.simple) {
              if (cDist == 0 || cDist == cornerSpan) {
                buf.setInner(r, c, craft.secondary, _roleSecondary);
              }
            } else {
              final Color bracketCol = (cDist.isEven)
                  ? craft.primary
                  : craft.secondary;
              buf.setInner(r, c, bracketCol, _roleSecondary);
            }
          } else if (cfg.complexity != PatternComplexity.simple &&
              ((dx < 0.6 && (dy - maxDiamondR - 1.2).abs() < 1.1) ||
                  (dy < 0.6 && (dx - maxDiamondR - 1.2).abs() < 1.1))) {
            // Apex cross tips (Image 2)
            buf.setInner(r, c, craft.accent, _roleAccent);
          }

          // Wing diamonds on wide/tall rectangular frames
          if (cfg.complexity == PatternComplexity.intricate &&
              m > maxDiamondR + 3.0) {
            final double wingOffset = math.max(hx, hy) * 0.68;
            final double wingDist = hx > hy
                ? ((dx - wingOffset).abs() + dy)
                : (dx + (dy - wingOffset).abs());
            if (wingDist <= 2.3 && wingDist >= 0.8) {
              buf.setInner(r, c, craft.secondary, _roleAccent);
            } else if (wingDist < 0.8) {
              buf.setInner(r, c, craft.accent, _roleAccent);
            }
          }
        }
      }
    }
  }

  // ---------------------------------------------------------------------------
  // 3. Folk Runner (Orientation-Aware Scrolled Diamond / Chevron / Trellis Sash)
  // ---------------------------------------------------------------------------

  static void _generateFolkRunner({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required math.Random rng,
  }) {
    final bool isVertical = buf.rows >= buf.columns;
    final int majorLen = isVertical ? buf.innerRows : buf.innerCols;
    final int minorLen = isVertical ? buf.innerCols : buf.innerRows;
    final int majorTile = isVertical ? cfg.tileHeight : cfg.tileWidth;
    final int minorTile = isVertical ? cfg.tileWidth : cfg.tileHeight;

    final int unitPeriod = math.max(6, majorTile);
    final double majorMid = (majorLen - 1) * 0.5;
    final double minorMid = (minorLen - 1) * 0.5;
    final double halfMinor = math.max(1.5, minorLen * 0.5);
    final double lateralReach = cfg.linkTileDimensions
        ? math.max(2.5, halfMinor * 0.84)
        : math.min(halfMinor - 0.3, math.max(2.5, minorTile * 0.55));
    final int grammar = rng.nextInt(4);

    void plot(int u, int v, Color color, int role) {
      if (isVertical) {
        buf.setInner(u, v, color, role);
      } else {
        buf.setInner(v, u, color, role);
      }
    }

    for (int u = 0; u < majorLen; u++) {
      final double duGlobal = u - majorMid;
      final int unitIdx = (duGlobal / unitPeriod + 1e-6).round();
      final double pu = duGlobal - unitIdx * unitPeriod;
      final double ap = pu.abs();

      // Half-period offset coordinate for pocket junctions between medallions
      final double halfPhase = duGlobal - unitPeriod * 0.5;
      final int halfIdx = (halfPhase / unitPeriod + 1e-6).round();
      final double hu = (halfPhase - halfIdx * unitPeriod).abs();

      for (int v = 0; v < minorLen; v++) {
        final double pv = v - minorMid;
        final double av = pv.abs();

        switch (grammar) {
          case 0:
            // Scrolled / Hooked Folk Diamond Chain (Image 9 style)
            final double dR = math.min(
              unitPeriod * 0.40,
              math.max(2.2, lateralReach * 0.72),
            );
            final double manh = ap + av;

            if (manh <= dR + 0.4 && manh >= dR - 0.85) {
              plot(u, v, craft.primary, _rolePrimary);
            } else if (manh <= dR * 0.58 && manh >= dR * 0.36 && dR >= 3.2) {
              plot(u, v, craft.secondary, _roleSecondary);
            } else if (manh <= 1.25 && manh >= 0.65) {
              final bool isTip = ap < 0.6 || av < 0.6;
              if (isTip) {
                plot(u, v, craft.accent, _roleAccent);
              }
            } else if (cfg.complexity != PatternComplexity.simple &&
                halfMinor >= 4.5 &&
                ap >= dR * 0.45 &&
                ap <= dR * 0.92 &&
                av >= dR * 0.42 &&
                av <= lateralReach * 0.92) {
              // Hooked spiral curl arms sprouting diagonally off medallions
              final bool stem = (ap - dR * 0.65).abs() < 0.6;
              final bool hookTip = av >= lateralReach * 0.72 && ap <= dR * 0.65;
              final bool innerCurl =
                  (av - lateralReach * 0.72).abs() < 0.6 &&
                  (ap - dR * 0.45).abs() < 0.6;
              if (stem || hookTip || innerCurl) {
                plot(u, v, craft.primary, _rolePrimary);
              }
            }

            // Pocket cross-stars between medallions (Image 9 side stars)
            if (cfg.complexity != PatternComplexity.simple &&
                halfMinor >= 5.0) {
              final double starCenterV = halfMinor * 0.72;
              final double distPocket = hu + (av - starCenterV).abs();
              if (distPocket <= 1.5 &&
                  (hu < 0.6 || (av - starCenterV).abs() < 0.6)) {
                plot(
                  u,
                  v,
                  distPocket > 0.7 ? craft.accent : craft.secondary,
                  _roleAccent,
                );
              }
            }

          case 1:
            // Stepped Feather Chevron Spine (Image 5 style)
            final int stepPeriod = math.max(3, unitPeriod ~/ 3);
            if (av < 0.6) {
              // Central spine with 4-dot beads
              plot(u, v, craft.primary, _rolePrimary);
              continue;
            }
            if (cfg.complexity != PatternComplexity.simple &&
                av <= 1.25 &&
                hu <= 1.1) {
              plot(u, v, craft.primary, _rolePrimary);
              continue;
            }
            // Diagonal chevron feather wings
            final double diagPhase =
                ((duGlobal - av * 0.9) % stepPeriod + stepPeriod) % stepPeriod;
            final bool asymAlt =
                (cfg.symmetry == PatternSymmetry.none ||
                    cfg.symmetry == PatternSymmetry.vertical) &&
                pv < 0;
            final int bandId =
                ((duGlobal - av * 0.9) / stepPeriod).floor() +
                (asymAlt ? 1 : 0);
            if (av >= 1.2 &&
                av <= halfMinor * 0.68 &&
                diagPhase < math.max(1.2, stepPeriod * 0.56)) {
              final Color featherCol = switch (bandId.abs() % 3) {
                0 => craft.primary,
                1 => craft.secondary,
                _ => craft.accent,
              };
              plot(u, v, featherCol, (bandId.abs() % 3) + 1);
            } else if (cfg.complexity != PatternComplexity.simple &&
                halfMinor >= 5.0 &&
                av > halfMinor * 0.68) {
              // Mirrored edge half-diamond triangles
              final double edgeDepth = halfMinor - av;
              if (edgeDepth + hu <= halfMinor * 0.34) {
                plot(
                  u,
                  v,
                  edgeDepth < 1.1 ? craft.secondary : craft.primary,
                  _roleSecondary,
                );
              }
            }

          case 2:
            // Monochrome / Dual-Tone Diamond-Trellis Runner (Image 10 style)
            final double trellisR = math.min(
              unitPeriod * 0.46,
              halfMinor * 0.85,
            );
            final double manh = ap + av;
            final bool onTrellis = (manh - trellisR).abs() <= 1.0;
            final bool inDiamond = manh < trellisR - 1.5;
            if (onTrellis) {
              plot(u, v, craft.primary, _rolePrimary);
            } else if (inDiamond) {
              final bool hollowCore = manh <= 1.1;
              final bool hatch =
                  ((ap.round() + av.round()).isEven) &&
                  (cfg.complexity == PatternComplexity.intricate ||
                      manh <= trellisR * 0.55);
              if (!hollowCore && hatch) {
                plot(
                  u,
                  v,
                  manh <= trellisR * 0.45 ? craft.secondary : craft.primary,
                  _roleSecondary,
                );
              }
            } else if (cfg.complexity != PatternComplexity.simple &&
                av > halfMinor * 0.52) {
              // Side pocket half-diamonds
              final double sideDist = (halfMinor - av) + hu;
              if (sideDist <= halfMinor * 0.44 &&
                  ((sideDist.round()).isEven || sideDist < 1.2)) {
                plot(u, v, craft.secondary, _roleSecondary);
              }
            }

          default:
            // Star Medallion & Flanking Rosettes Runner (Image 1 style)
            final double starR = math.min(
              unitPeriod * 0.42,
              math.max(2.5, halfMinor * 0.78),
            );
            final double nx = av / starR;
            final double ny = ap / starR;
            final double minN = math.min(nx, ny);
            final double maxN = math.max(nx, ny);
            final double diagDiff = (nx - ny).abs();

            if (ap < 0.6 && av < 0.6) {
              plot(u, v, craft.accent, _roleAccent);
            } else if (minN < 0.22 && maxN <= 0.96) {
              plot(u, v, craft.secondary, _roleSecondary);
            } else if (diagDiff <= 0.24 &&
                maxN >= 0.22 &&
                maxN <= 0.88 &&
                minN >= 0.16) {
              final bool hatch =
                  cfg.complexity == PatternComplexity.intricate &&
                  ((ap.round() + av.round()).isOdd);
              if (!hatch) {
                plot(u, v, craft.primary, _rolePrimary);
              }
            } else if (cfg.complexity != PatternComplexity.simple &&
                halfMinor >= 4.5 &&
                hu + (av - halfMinor * 0.72).abs() <= 1.25 &&
                (hu < 0.6 || (av - halfMinor * 0.72).abs() < 0.6)) {
              plot(u, v, craft.secondary, _roleAccent);
            }
        }
      }
    }
  }

  // ---------------------------------------------------------------------------
  // 4. Banded Tapestry (Top/Bottom Chevron & Star Bands + Central Hero Band)
  // ---------------------------------------------------------------------------

  static void _generateBandedTapestry({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required math.Random rng,
  }) {
    final int h = buf.innerRows;
    final int w = buf.innerCols;
    final int tw = math.max(4, cfg.tileWidth);
    final int th = cfg.tileHeight;

    final int topStyle = rng.nextInt(3);
    final bool mirrorBands =
        cfg.symmetry == PatternSymmetry.fourWay ||
        cfg.symmetry == PatternSymmetry.vertical ||
        cfg.symmetry == PatternSymmetry.radial;
    final int bottomStyle = mirrorBands ? topStyle : rng.nextInt(3);
    final int heroStyle = rng.nextInt(3);

    if (h < 10) {
      // Compact grid: draw a clean repeating chevron + diamond band
      _drawTapestryHeroBand(
        buf: buf,
        topRow: 0,
        bottomRow: h - 1,
        tw: tw,
        heroStyle: heroStyle,
        complexity: cfg.complexity,
        craft: craft,
      );
      return;
    }

    final int bandH = (h * (th >= 16 ? 0.27 : 0.22)).round().clamp(
      3,
      math.max(3, h ~/ 3),
    );
    final int dividerOffset = h >= 14 ? 1 : 0;
    final int centerTop = bandH + dividerOffset;
    final int centerBottom = h - 1 - bandH - dividerOffset;

    _drawTapestryEdgeBand(
      buf: buf,
      topRow: 0,
      bottomRow: bandH - 1,
      tw: tw,
      style: topStyle,
      complexity: cfg.complexity,
      craft: craft,
      flipped: false,
    );

    _drawTapestryEdgeBand(
      buf: buf,
      topRow: h - bandH,
      bottomRow: h - 1,
      tw: tw,
      style: bottomStyle,
      complexity: cfg.complexity,
      craft: craft,
      flipped: true,
    );

    if (dividerOffset > 0 && cfg.complexity != PatternComplexity.simple) {
      for (int c = 0; c < w; c++) {
        if (c.isEven || cfg.complexity == PatternComplexity.intricate) {
          final Color divCol = c.isEven ? craft.primary : craft.secondary;
          buf.setInner(bandH, c, divCol, _roleExtra);
          buf.setInner(h - 1 - bandH, c, divCol, _roleExtra);
        }
      }
    }

    if (centerBottom >= centerTop) {
      _drawTapestryHeroBand(
        buf: buf,
        topRow: centerTop,
        bottomRow: centerBottom,
        tw: tw,
        heroStyle: heroStyle,
        complexity: cfg.complexity,
        craft: craft,
      );
    }
  }

  static void _drawTapestryEdgeBand({
    required _StitchBuffer buf,
    required int topRow,
    required int bottomRow,
    required int tw,
    required int style,
    required PatternComplexity complexity,
    required _CraftPalette craft,
    required bool flipped,
  }) {
    final int w = buf.innerCols;
    final int bandH = bottomRow - topRow + 1;
    final double midC = (w - 1) * 0.5;
    final double midR = (bandH - 1) * 0.5;

    switch (style) {
      case 0:
        // Fair Isle multi-wave zigzag chevrons (Image 7 style)
        final int waveStretch = math.max(1, (tw / 8).round().clamp(1, 3));
        final int waveAmp = math.max(1, math.min(2, bandH - 1));
        for (int rLocal = 0; rLocal < bandH; rLocal++) {
          final int r = flipped ? (bottomRow - rLocal) : (topRow + rLocal);
          for (int c = 0; c < w; c++) {
            final int symC = ((c - midC).abs() + 0.5).floor();
            final int stepX = symC ~/ waveStretch;
            final int wv = _triWave(stepX, waveAmp);
            if (rLocal == wv) {
              buf.setInner(r, c, craft.primary, _rolePrimary);
            } else if (bandH >= 4 && rLocal == bandH - 1 - wv) {
              buf.setInner(r, c, craft.secondary, _roleSecondary);
            } else if (complexity == PatternComplexity.intricate &&
                (rLocal - midR).abs() < 0.6 &&
                stepX % (waveAmp * 2) == waveAmp) {
              buf.setInner(r, c, craft.accent, _roleAccent);
            }
          }
        }
      case 1:
        // Rhythmic repeating 4-point mini diamond stars (Image 3 top band)
        final int spacing = math.max(5, tw);
        final int starR = math.min(2, math.max(1, (bandH - 1) ~/ 2));
        for (int rLocal = 0; rLocal < bandH; rLocal++) {
          final int r = flipped ? (bottomRow - rLocal) : (topRow + rLocal);
          final double dy = (rLocal - midR).abs();
          for (int c = 0; c < w; c++) {
            final double dcGlobal = c - midC;
            final int tileCol = (dcGlobal / spacing + 1e-6).round();
            final double dx = (dcGlobal - tileCol * spacing).abs();
            final double manh = dx + dy;
            if (dx < 0.6 && dy < 0.6) {
              buf.setInner(r, c, craft.accent, _roleAccent);
            } else if (manh <= starR + 0.3) {
              buf.setInner(
                r,
                c,
                manh > starR - 0.6 ? craft.primary : craft.secondary,
                _rolePrimary,
              );
            }
          }
        }
      default:
        // Rhythmic woven vertical pillar bars (Image 3 bottom band)
        final int stride = math.max(2, (tw / 4).round().clamp(2, 4));
        for (int rLocal = 0; rLocal < bandH; rLocal++) {
          final int r = flipped ? (bottomRow - rLocal) : (topRow + rLocal);
          final bool inMargin =
              bandH >= 4 && (rLocal == 0 || rLocal == bandH - 1);
          for (int c = 0; c < w; c++) {
            final int symC = ((c - midC).abs() + 0.5).floor();
            if (inMargin) {
              if (complexity != PatternComplexity.simple) {
                buf.setInner(r, c, craft.primary, _rolePrimary);
              }
              continue;
            }
            if (symC % stride == 0) {
              final int barIdx = symC ~/ stride;
              final Color barCol = switch (barIdx % 3) {
                0 => craft.accent,
                1 => craft.secondary,
                _ => craft.primary,
              };
              buf.setInner(r, c, barCol, (barIdx % 3) + 1);
            }
          }
        }
    }
  }

  static void _drawTapestryHeroBand({
    required _StitchBuffer buf,
    required int topRow,
    required int bottomRow,
    required int tw,
    required int heroStyle,
    required PatternComplexity complexity,
    required _CraftPalette craft,
  }) {
    final int bandH = bottomRow - topRow + 1;
    final int w = buf.innerCols;
    final double midR = (bandH - 1) * 0.5;
    final double midC = (w - 1) * 0.5;

    final bool repeatFrieze = w >= tw * 1.55;
    final int cellSpan = repeatFrieze ? math.max(6, tw) : w;
    final double medR = math.max(2.0, math.min(bandH * 0.46, cellSpan * 0.44));

    for (int rLocal = 0; rLocal < bandH; rLocal++) {
      final int r = topRow + rLocal;
      final double dy = (rLocal - midR).abs();
      for (int c = 0; c < w; c++) {
        final double dcGlobal = c - midC;
        final double dx;
        if (repeatFrieze) {
          final int tileCol = (dcGlobal / cellSpan + 1e-6).round();
          dx = (dcGlobal - tileCol * cellSpan).abs();
        } else {
          dx = dcGlobal.abs();
        }

        final double manh = dx + dy;
        switch (heroStyle) {
          case 0:
            // Serrated stepped Southwestern diamond (Image 3 center)
            final double serration = ((dx - dy).abs() % 3.0) * 0.7;
            if (manh <= 1.2 && (dx < 0.6 || dy < 0.6)) {
              buf.setInner(r, c, craft.accent, _roleAccent);
            } else if (manh <= medR * 0.48) {
              buf.setInner(r, c, craft.secondary, _roleSecondary);
            } else if (manh <= medR * 0.72) {
              buf.setInner(r, c, craft.accent, _roleAccent);
            } else if (manh <= medR - serration) {
              buf.setInner(r, c, craft.primary, _rolePrimary);
            }
          case 1:
            // Concentric stepped diamond with corner pocket 4-dot stars
            if (manh <= medR) {
              if (manh <= 0.85) {
                buf.setInner(r, c, craft.accent, _roleAccent);
              } else if (manh <= medR * 0.55) {
                if ((manh - medR * 0.42).abs() < 0.9 || manh < 2.1) {
                  buf.setInner(r, c, craft.secondary, _roleSecondary);
                }
              } else if ((manh - medR * 0.88).abs() < 1.0) {
                buf.setInner(r, c, craft.primary, _rolePrimary);
              }
            } else if (complexity != PatternComplexity.simple && repeatFrieze) {
              final double halfPhase = dcGlobal - cellSpan * 0.5;
              final int halfIdx = (halfPhase / cellSpan + 1e-6).round();
              final double hxDist = (halfPhase - halfIdx * cellSpan).abs();
              if (hxDist + dy <= 1.35 && (hxDist < 0.6 || dy < 0.6)) {
                buf.setInner(r, c, craft.secondary, _roleAccent);
              }
            }
          default:
            // Bold 8-point tapestry star medallion (Image 7 + Image 1)
            final double nx = dx / medR;
            final double ny = dy / medR;
            final double u = math.min(nx, ny);
            final double v = math.max(nx, ny);
            final double diagD = (nx - ny).abs();
            if (dx < 0.6 && dy < 0.6) {
              buf.setInner(r, c, craft.accent, _roleAccent);
            } else if (u < 0.20 && v <= 0.95) {
              buf.setInner(r, c, craft.secondary, _roleSecondary);
            } else if (diagD < 0.24 && v >= 0.20 && v <= 0.85 && u >= 0.16) {
              buf.setInner(r, c, craft.primary, _rolePrimary);
            }
        }
      }
    }
  }

  // ---------------------------------------------------------------------------
  // 5. Floral & Scroll (Outlined 8-Petal Rosettes, Leaves & Folk Curls)
  // ---------------------------------------------------------------------------

  static void _generateFloralRosette({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required math.Random rng,
  }) {
    final int h = buf.innerRows;
    final int w = buf.innerCols;
    final int tw = cfg.tileWidth;
    final int th = cfg.tileHeight;
    final double midR = (h - 1) * 0.5;
    final double midC = (w - 1) * 0.5;
    final int minTile = math.min(tw, th);
    final double maxR = math.max(1.5, minTile * 0.46);
    final int grammar = rng.nextInt(3);

    for (int r = 0; r < h; r++) {
      for (int c = 0; c < w; c++) {
        final double dcGlobal = c - midC;
        final int tileCol = (dcGlobal / tw + 1e-6).round();
        final double localC = dcGlobal - tileCol * tw;

        final double rowShift = (cfg.halfDropOffset && tileCol.abs().isOdd)
            ? (th * 0.5)
            : 0.0;
        final double drGlobal = (r - midR) - rowShift;
        final int tileRow = (drGlobal / th + 1e-6).round();
        final double localR = drGlobal - tileRow * th;

        final double ax = localC.abs();
        final double ay = localR.abs();

        if (minTile <= 7) {
          // Small crisp 4-petal cross blossom
          final double manh = ax + ay;
          if (ax < 0.6 && ay < 0.6) {
            buf.setInner(r, c, craft.accent, _roleAccent);
          } else if (manh >= 0.9 &&
              manh <= math.max(1.6, maxR * 0.9) &&
              (ax < 0.6 || ay < 0.6)) {
            buf.setInner(r, c, craft.primary, _rolePrimary);
          } else if (cfg.complexity != PatternComplexity.simple &&
              (ax - 1.0).abs() < 0.6 &&
              (ay - 1.0).abs() < 0.6 &&
              minTile >= 6) {
            buf.setInner(r, c, craft.secondary, _roleSecondary);
          }
          continue;
        }

        final double rad = math.sqrt(ax * ax + ay * ay);
        final double ringIn = minTile >= 16 ? maxR * 0.19 : 0.88;
        final double ringOut = ringIn + 1.0;

        if (rad < ringIn) {
          if (cfg.complexity != PatternComplexity.simple &&
              ax < 0.6 &&
              ay < 0.6) {
            buf.setInner(r, c, craft.accent, _roleAccent);
          }
          continue;
        }
        if (rad <= ringOut) {
          buf.setInner(r, c, craft.primary, _rolePrimary);
          continue;
        }

        if (grammar == 1) {
          // Grammar B: 4-petal notched tulip + 4 diagonal botanical leaf fronds
          final double u = math.min(ax, ay);
          final double v = math.max(ax, ay);
          final double diagDiff = (ax - ay).abs();

          if (v <= maxR * 0.94 && u <= maxR * 0.44 && u < v * 0.62) {
            // Cardinal tulip petal (outlined with hollow interior)
            final double t =
                ((v - ringOut) / math.max(1.0, maxR * 0.94 - ringOut)).clamp(
                  0.0,
                  1.0,
                );
            final double widthProfile =
                maxR * (0.14 + 0.28 * math.sin(t * math.pi * 0.85));
            final bool notch = t > 0.78 && u < 1.1;
            final bool onWall =
                u <= widthProfile &&
                (u >= widthProfile - 1.15 || t > 0.86 || notch);
            if (onWall) {
              buf.setInner(r, c, craft.primary, _rolePrimary);
            } else if (cfg.complexity == PatternComplexity.intricate &&
                u < 0.6 &&
                t > 0.22 &&
                t < 0.62) {
              buf.setInner(r, c, craft.accent, _roleAccent);
            }
          } else if (u >= 1.2 && v <= maxR * 0.86) {
            // 45° diagonal stepped leaf frond
            final bool onStem = diagDiff < 0.65;
            final bool onLeaflet =
                diagDiff <= 2.1 &&
                ((ax.round() + ay.round()).isEven) &&
                v < maxR * 0.78;
            if (onStem ||
                (cfg.complexity != PatternComplexity.simple && onLeaflet)) {
              buf.setInner(r, c, craft.secondary, _roleSecondary);
            }
          }
          continue;
        }

        // Grammar A (8-Petal Outlined Floral Rosette — Image 8) & Grammar C (Scrolled Folk)
        if (rad <= maxR) {
          final double theta = math.atan2(math.min(ax, ay), math.max(ax, ay));
          const double eighthPi = math.pi * 0.125;
          // Fold angle cleanly into 8-petal sector [0, pi/8]
          final double sectorOffset = (theta - eighthPi).abs() / eighthPi;
          final double petalSpan = math.max(1.0, maxR - ringOut);
          final double t = ((rad - ringOut) / petalSpan).clamp(0.0, 1.0);

          // Heart-notched petal envelope (wide middle, slight cleft notch at tip)
          final double wProfile = (0.30 + 0.56 * math.sin(t * math.pi * 0.82))
              .clamp(0.0, 0.88);
          final double tipLimit = t > 0.82 && sectorOffset < 0.26 ? 0.84 : 1.0;

          if (sectorOffset <= wProfile && t <= tipLimit) {
            final double distFromEdge =
                (wProfile - sectorOffset) * rad * eighthPi;
            final double distFromTip = (tipLimit - t) * petalSpan;
            final double wallBoxes = minTile >= 20 ? 1.35 : 1.05;
            final bool outerWall =
                distFromEdge <= wallBoxes ||
                distFromTip <= wallBoxes ||
                (t > 0.76 && sectorOffset < 0.26);
            if (outerWall) {
              buf.setInner(r, c, craft.primary, _rolePrimary);
            } else if (cfg.complexity == PatternComplexity.intricate &&
                sectorOffset < 0.14 &&
                t > 0.24 &&
                t < 0.62) {
              buf.setInner(r, c, craft.secondary, _roleSecondary);
            }
          }
        } else if (grammar == 2 &&
            cfg.complexity != PatternComplexity.simple &&
            minTile >= 12) {
          // Corner folk scroll curls outside the rosette
          final double cornerGapX = (tw * 0.5 - ax).abs();
          final double cornerGapY = (th * 0.5 - ay).abs();
          if (cornerGapX + cornerGapY <= 2.2 &&
              (cornerGapX < 0.8 || cornerGapY < 0.8)) {
            buf.setInner(
              r,
              c,
              cornerGapX + cornerGapY < 0.7 ? craft.accent : craft.secondary,
              _roleAccent,
            );
          }
        }
      }
    }
  }

  // ---------------------------------------------------------------------------
  // 6. Warp & Weft (Procedural Woven Draft)
  // ---------------------------------------------------------------------------

  static void _generateWeaveDraft({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required Color? groundColor,
    required math.Random rng,
  }) {
    final int h = buf.innerRows;
    final int w = buf.innerCols;
    final int tileW = cfg.tileWidth;
    final int tileH = cfg.tileHeight;

    final List<Color> colors = craft.colors;
    final bool singleFg = colors.length == 1;

    final List<Color> warp = _buildThreadSequence(tileW, colors, rng);
    final List<Color> weft = singleFg
        ? List<Color>.filled(tileH, groundColor ?? colors[0])
        : _buildThreadSequence(tileH, colors, rng);

    if (!singleFg) {
      final int firstArgb = warp[0].toARGB32();
      final bool allSame =
          warp.every((Color c) => c.toARGB32() == firstArgb) &&
          weft.every((Color c) => c.toARGB32() == firstArgb);
      if (allSame) {
        final Color alt = colors[1];
        for (int i = 0; i < weft.length; i++) {
          if (i.isOdd || weft.length == 1) {
            weft[i] = alt;
          }
        }
      }
    }

    final int maxShafts = switch (cfg.complexity) {
      PatternComplexity.simple => 4,
      PatternComplexity.balanced => 6,
      PatternComplexity.intricate => 8,
    };
    final int shafts = math.min(math.max(tileW, tileH), maxShafts).clamp(2, 8);
    final Int32List threading = _buildDraftSequence(tileW, shafts, rng);
    final Int32List treadling = _buildDraftSequence(tileH, shafts, rng);
    final List<bool> tieUp = _buildTieUpMatrix(shafts, rng);

    bool hasWarpUp = false;
    bool hasWeftUp = false;
    for (int tr = 0; tr < tileH && (!hasWarpUp || !hasWeftUp); tr++) {
      final int treadleOffset = treadling[tr] * shafts;
      for (int tc = 0; tc < tileW; tc++) {
        if (tieUp[treadleOffset + threading[tc]]) {
          hasWarpUp = true;
        } else {
          hasWeftUp = true;
        }
      }
    }
    final bool fallbackChecker = !hasWarpUp || !hasWeftUp;

    for (int r = 0; r < h; r++) {
      final int tr = r % tileH;
      final int treadleOffset = treadling[tr] * shafts;
      for (int c = 0; c < w; c++) {
        final int tc = c % tileW;
        final bool isWarp = fallbackChecker
            ? (tr + tc).isEven
            : tieUp[treadleOffset + threading[tc]];
        if (isWarp) {
          buf.setInner(r, c, warp[tc], _rolePrimary);
        } else if (!singleFg) {
          buf.setInner(r, c, weft[tr], _roleSecondary);
        } else if (groundColor != null) {
          buf.setInner(r, c, groundColor, _roleEmpty);
        }
      }
    }
  }

  static List<Color> _buildThreadSequence(
    int length,
    List<Color> palette,
    math.Random rng,
  ) {
    if (palette.length == 1) {
      return List<Color>.filled(length, palette[0]);
    }
    final int mode = rng.nextInt(4);
    final List<Color> seq = List<Color>.filled(length, palette[0]);
    final int offset = rng.nextInt(palette.length);

    switch (mode) {
      case 0:
        final int run = 1 + rng.nextInt(2);
        final Color cA = palette[offset % palette.length];
        final Color cB = palette[(offset + 1) % palette.length];
        for (int i = 0; i < length; i++) {
          seq[i] = ((i ~/ run).isEven) ? cA : cB;
        }
      case 1:
        int pos = 0;
        int colorIdx = offset;
        while (pos < length) {
          final int stripe = 1 + rng.nextInt(math.max(1, length ~/ 2));
          final Color color = palette[colorIdx % palette.length];
          for (int k = 0; k < stripe && pos < length; k++, pos++) {
            seq[pos] = color;
          }
          colorIdx += 1 + rng.nextInt(palette.length - 1);
        }
      case 2:
        final int half = (length + 1) ~/ 2;
        int pos = 0;
        int colorIdx = offset;
        while (pos < half) {
          final int stripe = 1 + rng.nextInt(math.max(1, half ~/ 2));
          final Color color = palette[colorIdx % palette.length];
          for (int k = 0; k < stripe && pos < half; k++, pos++) {
            seq[pos] = color;
            seq[length - 1 - pos] = color;
          }
          colorIdx += 1 + rng.nextInt(palette.length - 1);
        }
      default:
        final int block = 1 + rng.nextInt(3);
        for (int i = 0; i < length; i++) {
          seq[i] = palette[(offset + (i ~/ block)) % palette.length];
        }
    }
    return seq;
  }

  static Int32List _buildDraftSequence(
    int length,
    int shafts,
    math.Random rng,
  ) {
    final Int32List seq = Int32List(length);
    final int drawMode = rng.nextInt(4);
    final int shift = rng.nextInt(shafts);
    switch (drawMode) {
      case 0:
        for (int i = 0; i < length; i++) {
          seq[i] = (i + shift) % shafts;
        }
      case 1:
        final int period = math.max(2, 2 * (shafts - 1));
        for (int i = 0; i < length; i++) {
          final int p = (i + shift) % period;
          seq[i] = p < shafts ? p : period - p;
        }
      case 2:
        final int step = shafts > 2 ? 2 : 1;
        for (int i = 0; i < length; i++) {
          seq[i] = (i * step + (i.isOdd ? 1 : 0) + shift) % shafts;
        }
      default:
        final int blockLen = 1 + rng.nextInt(math.max(1, length ~/ 3));
        for (int i = 0; i < length; i++) {
          seq[i] = ((i ~/ blockLen) + shift) % shafts;
        }
    }
    return seq;
  }

  static List<bool> _buildTieUpMatrix(int shafts, math.Random rng) {
    final List<bool> tieUp = List<bool>.filled(shafts * shafts, false);
    final int structure = rng.nextInt(4);
    switch (structure) {
      case 0:
        final int floatLen = 1 + rng.nextInt(math.max(1, shafts - 1));
        final int dir = rng.nextBool() ? 1 : -1;
        for (int t = 0; t < shafts; t++) {
          for (int s = 0; s < shafts; s++) {
            final int diag = ((s + dir * t) % shafts + shafts) % shafts;
            tieUp[t * shafts + s] = diag < floatLen;
          }
        }
      case 1:
        final int block = shafts >= 4 && rng.nextBool() ? 2 : 1;
        for (int t = 0; t < shafts; t++) {
          for (int s = 0; s < shafts; s++) {
            tieUp[t * shafts + s] = ((t ~/ block) + (s ~/ block)).isEven;
          }
        }
      case 2:
        final int floatLen = 1 + rng.nextInt(math.max(1, shafts - 1));
        final int half = shafts ~/ 2;
        for (int t = 0; t < shafts; t++) {
          for (int s = 0; s < shafts; s++) {
            final int dist = ((s - half).abs() + (t - half).abs()) % shafts;
            tieUp[t * shafts + s] = dist < floatLen;
          }
        }
      default:
        int trueCount = 0;
        for (int i = 0; i < tieUp.length; i++) {
          final bool v = rng.nextBool();
          tieUp[i] = v;
          if (v) trueCount++;
        }
        if (trueCount == 0 || trueCount == tieUp.length) {
          for (int t = 0; t < shafts; t++) {
            for (int s = 0; s < shafts; s++) {
              tieUp[t * shafts + s] = (t + s).isEven;
            }
          }
        }
    }
    return tieUp;
  }

  // ---------------------------------------------------------------------------
  // Inner Symmetry & Symmetric Density Thinning
  // ---------------------------------------------------------------------------

  static void _applyInnerSymmetry(_StitchBuffer buf, PatternSymmetry symmetry) {
    if (symmetry == PatternSymmetry.none) {
      return;
    }
    final int h = buf.innerRows;
    final int w = buf.innerCols;
    if (h <= 1 && w <= 1) {
      return;
    }

    switch (symmetry) {
      case PatternSymmetry.none:
        return;
      case PatternSymmetry.horizontal:
        _mirrorInnerHorizontal(buf, h, w);
      case PatternSymmetry.vertical:
        _mirrorInnerVertical(buf, h, w);
      case PatternSymmetry.fourWay:
        final int halfR = (h + 1) ~/ 2;
        _mirrorInnerHorizontal(buf, halfR, w);
        _mirrorInnerVertical(buf, h, w);
      case PatternSymmetry.radial:
        final int halfR = (h + 1) ~/ 2;
        final int halfC = (w + 1) ~/ 2;
        final int dR = halfR - 1;
        final int dC = halfC - 1;
        if (dR > 0 && dC > 0) {
          for (int r = 0; r < halfR; r++) {
            for (int c = 0; c < halfC; c++) {
              if (r * dC > c * dR) {
                final int fr = dR == dC ? c : (c * dR) ~/ dC;
                final int fc = dR == dC ? r : (r * dC + dR - 1) ~/ dR;
                buf.copyInner(fr, fc, r, c);
              }
            }
          }
        }
        _mirrorInnerHorizontal(buf, halfR, w);
        _mirrorInnerVertical(buf, h, w);
    }
  }

  static void _mirrorInnerHorizontal(_StitchBuffer buf, int rowLimit, int w) {
    final int halfC = (w + 1) ~/ 2;
    for (int r = 0; r < rowLimit; r++) {
      for (int c = halfC; c < w; c++) {
        buf.copyInner(r, w - 1 - c, r, c);
      }
    }
  }

  static void _mirrorInnerVertical(_StitchBuffer buf, int h, int w) {
    final int halfR = (h + 1) ~/ 2;
    for (int r = halfR; r < h; r++) {
      for (int c = 0; c < w; c++) {
        buf.copyInner(h - 1 - r, c, r, c);
      }
    }
  }

  static void _applyDensityThinning({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _BorderLayout border,
  }) {
    final int rows = buf.rows;
    final int cols = buf.columns;
    final int total = rows * cols;
    final int hashSeed = cfg.seed ^ _densitySeedMix;

    int fgCount = 0;
    for (int i = 0; i < total; i++) {
      if (buf.cells[i] != null && buf.roles[i] != _roleEmpty) {
        fgCount++;
      }
    }
    if (fgCount == 0) {
      return;
    }

    final int targetKeep = (fgCount * cfg.density).round().clamp(1, fgCount);
    if (targetKeep >= fgCount) {
      return;
    }

    final Float64List scores = Float64List(total);
    final Int32List hist = Int32List(256);

    for (int r = 0; r < rows; r++) {
      final int rowOffset = r * cols;
      for (int c = 0; c < cols; c++) {
        final int idx = rowOffset + c;
        if (buf.cells[idx] == null || buf.roles[idx] == _roleEmpty) {
          continue;
        }
        final ({int sr, int sc}) symCoord = _canonicalDensityCoord(
          r: r,
          c: c,
          rows: rows,
          cols: cols,
          border: border,
          symmetry: cfg.symmetry,
        );
        final double basePrio = switch (buf.roles[idx]) {
          _rolePrimary || _roleBorder => 0.56,
          _roleSecondary => 0.34,
          _roleAccent => 0.18,
          _ => 0.06,
        };
        final double jitter = _hash2D(symCoord.sr, symCoord.sc, hashSeed);
        final double score = (basePrio + 0.44 * jitter).clamp(0.0, 0.999999);
        scores[idx] = score;
        final int bin = (score * 255.0).floor().clamp(0, 255);
        hist[bin]++;
      }
    }

    int above = 0;
    int cutoffBin = 0;
    for (int b = 255; b >= 0; b--) {
      above += hist[b];
      if (above >= targetKeep) {
        cutoffBin = b;
        break;
      }
    }

    final int strictlyAbove = above - hist[cutoffBin];
    final int neededInCutoff = targetKeep - strictlyAbove;
    final double cutoffFraction = hist[cutoffBin] > 0
        ? (neededInCutoff / hist[cutoffBin]).clamp(0.0, 1.0)
        : 0.0;

    for (int r = 0; r < rows; r++) {
      final int rowOffset = r * cols;
      for (int c = 0; c < cols; c++) {
        final int idx = rowOffset + c;
        if (buf.cells[idx] == null || buf.roles[idx] == _roleEmpty) {
          continue;
        }
        final double score = scores[idx];
        final int bin = (score * 255.0).floor().clamp(0, 255);
        bool keep;
        if (bin > cutoffBin) {
          keep = true;
        } else if (bin < cutoffBin) {
          keep = false;
        } else {
          final ({int sr, int sc}) symCoord = _canonicalDensityCoord(
            r: r,
            c: c,
            rows: rows,
            cols: cols,
            border: border,
            symmetry: cfg.symmetry,
          );
          keep =
              _hash2D(symCoord.sr, symCoord.sc, hashSeed ^ 0x9E3779B9) <
              cutoffFraction;
        }
        if (!keep) {
          buf.cells[idx] = null;
          buf.roles[idx] = _roleEmpty;
        }
      }
    }
  }

  static ({int sr, int sc}) _canonicalDensityCoord({
    required int r,
    required int c,
    required int rows,
    required int cols,
    required _BorderLayout border,
    required PatternSymmetry symmetry,
  }) {
    final bool inInner =
        r >= border.innerTop &&
        r < border.innerTop + border.innerRows &&
        c >= border.innerLeft &&
        c < border.innerLeft + border.innerCols;

    if (!inInner) {
      return (sr: math.min(r, rows - 1 - r), sc: math.min(c, cols - 1 - c));
    }

    int ir = r - border.innerTop;
    int ic = c - border.innerLeft;
    final int ih = border.innerRows;
    final int iw = border.innerCols;

    switch (symmetry) {
      case PatternSymmetry.none:
        return (sr: ir, sc: ic);
      case PatternSymmetry.horizontal:
        return (sr: ir, sc: math.min(ic, iw - 1 - ic));
      case PatternSymmetry.vertical:
        return (sr: math.min(ir, ih - 1 - ir), sc: ic);
      case PatternSymmetry.fourWay:
        return (sr: math.min(ir, ih - 1 - ir), sc: math.min(ic, iw - 1 - ic));
      case PatternSymmetry.radial:
        ir = math.min(ir, ih - 1 - ir);
        ic = math.min(ic, iw - 1 - ic);
        final int halfR = (ih + 1) ~/ 2;
        final int halfC = (iw + 1) ~/ 2;
        final int dR = halfR - 1;
        final int dC = halfC - 1;
        if (dR > 0 && dC > 0 && ir * dC > ic * dR) {
          final int fr = dR == dC ? ic : (ic * dR) ~/ dC;
          final int fc = dR == dC ? ir : (ir * dC + dR - 1) ~/ dR;
          return (sr: fr, sc: fc);
        }
        return (sr: ir, sc: ic);
    }
  }

  /// 53-bit JavaScript-safe deterministic 32-bit integer hash for Web & VM parity.
  static double _hash2D(int gx, int gy, int seed) {
    int h = seed & 0xFFFFFFFF;
    h = (h ^ _mul32(gx, 0x27D4EB2D)) & 0xFFFFFFFF;
    h = _mul32(h ^ (h >> 15), 0x85EBCA6B);
    h = (h ^ _mul32(gy, 0x165667B1)) & 0xFFFFFFFF;
    h = _mul32(h ^ (h >> 13), 0xC2B2AE35);
    h = (h ^ (h >> 16)) & 0xFFFFFFFF;
    return (h & 0xFFFFFF) / 16777216.0;
  }

  static int _mul32(int a, int b) {
    final int ua = a & 0xFFFFFFFF;
    final int ub = b & 0xFFFFFFFF;
    final int ah = (ua >> 16) & 0xFFFF;
    final int al = ua & 0xFFFF;
    final int bh = (ub >> 16) & 0xFFFF;
    final int bl = ub & 0xFFFF;
    final int high = (al * bh + ah * bl) & 0xFFFF;
    return (high * 65536 + al * bl) & 0xFFFFFFFF;
  }
}

class _CraftPalette {
  _CraftPalette(this.colors);

  final List<Color> colors;

  int get count => colors.length;
  Color get primary => colors[0];
  Color get secondary => colors[1 % colors.length];
  Color get accent => colors[2 % colors.length];
  Color get extra => colors[3 % colors.length];
}

enum _BorderMode { none, leftRight, topBottom, fourSided }

class _BorderLayout {
  const _BorderLayout({
    required this.mode,
    required this.thickness,
    required this.gutter,
    required this.innerTop,
    required this.innerLeft,
    required this.innerRows,
    required this.innerCols,
  });

  factory _BorderLayout.none(int rows, int cols) {
    return _BorderLayout(
      mode: _BorderMode.none,
      thickness: 0,
      gutter: 0,
      innerTop: 0,
      innerLeft: 0,
      innerRows: rows,
      innerCols: cols,
    );
  }

  final _BorderMode mode;
  final int thickness;
  final int gutter;
  final int innerTop;
  final int innerLeft;
  final int innerRows;
  final int innerCols;
}

class _StitchBuffer {
  _StitchBuffer({
    required this.rows,
    required this.columns,
    required _BorderLayout border,
  }) : cells = List<Color?>.filled(rows * columns, null),
       roles = Uint8List(rows * columns),
       innerTop = border.innerTop,
       innerLeft = border.innerLeft,
       innerRows = border.innerRows,
       innerCols = border.innerCols;

  final int rows;
  final int columns;
  final List<Color?> cells;
  final Uint8List roles;
  final int innerTop;
  final int innerLeft;
  final int innerRows;
  final int innerCols;

  void setGrid(int r, int c, Color color, int role) {
    if (r < 0 || r >= rows || c < 0 || c >= columns) return;
    final int idx = r * columns + c;
    cells[idx] = color;
    roles[idx] = role;
  }

  void setInner(int ir, int ic, Color color, int role) {
    if (ir < 0 || ir >= innerRows || ic < 0 || ic >= innerCols) return;
    final int idx = (innerTop + ir) * columns + (innerLeft + ic);
    cells[idx] = color;
    roles[idx] = role;
  }

  void copyInner(int srcR, int srcC, int dstR, int dstC) {
    if (srcR < 0 ||
        srcR >= innerRows ||
        srcC < 0 ||
        srcC >= innerCols ||
        dstR < 0 ||
        dstR >= innerRows ||
        dstC < 0 ||
        dstC >= innerCols) {
      return;
    }
    final int srcIdx = (innerTop + srcR) * columns + (innerLeft + srcC);
    final int dstIdx = (innerTop + dstR) * columns + (innerLeft + dstC);
    cells[dstIdx] = cells[srcIdx];
    roles[dstIdx] = roles[srcIdx];
  }
}

const Map<String, List<int>> _font5x7 = <String, List<int>>{
  'A': <int>[0x0E, 0x11, 0x11, 0x1F, 0x11, 0x11, 0x11],
  'B': <int>[0x1E, 0x11, 0x11, 0x1E, 0x11, 0x11, 0x1E],
  'C': <int>[0x0E, 0x11, 0x10, 0x10, 0x10, 0x11, 0x0E],
  'D': <int>[0x1E, 0x11, 0x11, 0x11, 0x11, 0x11, 0x1E],
  'E': <int>[0x1F, 0x10, 0x10, 0x1E, 0x10, 0x10, 0x1F],
  'F': <int>[0x1F, 0x10, 0x10, 0x1E, 0x10, 0x10, 0x10],
  'G': <int>[0x0E, 0x11, 0x10, 0x17, 0x11, 0x11, 0x0F],
  'H': <int>[0x11, 0x11, 0x11, 0x1F, 0x11, 0x11, 0x11],
  'I': <int>[0x0E, 0x04, 0x04, 0x04, 0x04, 0x04, 0x0E],
  'J': <int>[0x07, 0x02, 0x02, 0x02, 0x12, 0x12, 0x0C],
  'K': <int>[0x11, 0x12, 0x14, 0x18, 0x14, 0x12, 0x11],
  'L': <int>[0x10, 0x10, 0x10, 0x10, 0x10, 0x10, 0x1F],
  'M': <int>[0x11, 0x1B, 0x15, 0x15, 0x11, 0x11, 0x11],
  'N': <int>[0x11, 0x19, 0x15, 0x13, 0x11, 0x11, 0x11],
  'O': <int>[0x0E, 0x11, 0x11, 0x11, 0x11, 0x11, 0x0E],
  'P': <int>[0x1E, 0x11, 0x11, 0x1E, 0x10, 0x10, 0x10],
  'Q': <int>[0x0E, 0x11, 0x11, 0x11, 0x15, 0x12, 0x0D],
  'R': <int>[0x1E, 0x11, 0x11, 0x1E, 0x14, 0x12, 0x11],
  'S': <int>[0x0F, 0x10, 0x10, 0x0E, 0x01, 0x01, 0x1E],
  'T': <int>[0x1F, 0x04, 0x04, 0x04, 0x04, 0x04, 0x04],
  'U': <int>[0x11, 0x11, 0x11, 0x11, 0x11, 0x11, 0x0E],
  'V': <int>[0x11, 0x11, 0x11, 0x11, 0x11, 0x0A, 0x04],
  'W': <int>[0x11, 0x11, 0x11, 0x15, 0x15, 0x1B, 0x11],
  'X': <int>[0x11, 0x11, 0x0A, 0x04, 0x0A, 0x11, 0x11],
  'Y': <int>[0x11, 0x11, 0x0A, 0x04, 0x04, 0x04, 0x04],
  'Z': <int>[0x1F, 0x01, 0x02, 0x04, 0x08, 0x10, 0x1F],
  '0': <int>[0x0E, 0x11, 0x13, 0x15, 0x19, 0x11, 0x0E],
  '1': <int>[0x04, 0x0C, 0x04, 0x04, 0x04, 0x04, 0x0E],
  '2': <int>[0x0E, 0x11, 0x01, 0x02, 0x04, 0x08, 0x1F],
  '3': <int>[0x1F, 0x02, 0x04, 0x02, 0x01, 0x11, 0x0E],
  '4': <int>[0x02, 0x06, 0x0A, 0x12, 0x1F, 0x02, 0x02],
  '5': <int>[0x1F, 0x10, 0x1E, 0x01, 0x01, 0x11, 0x0E],
  '6': <int>[0x06, 0x08, 0x10, 0x1E, 0x11, 0x11, 0x0E],
  '7': <int>[0x1F, 0x01, 0x02, 0x04, 0x08, 0x08, 0x08],
  '8': <int>[0x0E, 0x11, 0x11, 0x0E, 0x11, 0x11, 0x0E],
  '9': <int>[0x0E, 0x11, 0x11, 0x0F, 0x01, 0x02, 0x0C],
  '!': <int>[0x04, 0x04, 0x04, 0x04, 0x04, 0x00, 0x04],
  '?': <int>[0x0E, 0x11, 0x01, 0x02, 0x04, 0x00, 0x04],
  '.': <int>[0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04],
  ',': <int>[0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x08],
  '-': <int>[0x00, 0x00, 0x00, 0x1F, 0x00, 0x00, 0x00],
  '+': <int>[0x00, 0x04, 0x04, 0x1F, 0x04, 0x04, 0x00],
  ':': <int>[0x00, 0x04, 0x00, 0x00, 0x00, 0x04, 0x00],
  '/': <int>[0x01, 0x02, 0x02, 0x04, 0x08, 0x08, 0x10],
  ' ': <int>[0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00],
};

void _generateTextPattern({
  required _StitchBuffer buf,
  required RandomPatternConfig cfg,
  required _CraftPalette craft,
}) {
  if (buf.innerCols <= 0 || buf.innerRows <= 0) {
    return;
  }

  final List<String> rawLines = cfg.customText
      .toUpperCase()
      .split('\n')
      .map((String l) => l.trimRight())
      .toList(growable: false);
  if (rawLines.isEmpty || rawLines.every((String l) => l.isEmpty)) {
    return;
  }

  const int baseCharW = 5;
  const int baseCharH = 7;
  final int charGap = cfg.textLetterSpacing.clamp(
    RandomPatternConfig.minTextLetterSpacing,
    RandomPatternConfig.maxTextLetterSpacing,
  );
  final int lineGap = cfg.textLineSpacing.clamp(
    RandomPatternConfig.minTextLineSpacing,
    RandomPatternConfig.maxTextLineSpacing,
  );

  int scale = cfg.textScale.clamp(
    RandomPatternConfig.minTextScale,
    RandomPatternConfig.maxTextScale,
  );

  List<String> lines = const <String>[];
  int charW = baseCharW * scale;
  int charH = baseCharH * scale;
  int totalH = 0;

  while (true) {
    charW = baseCharW * scale;
    charH = baseCharH * scale;
    lines = _wrapTextLines(
      rawLines: rawLines,
      maxCols: buf.innerCols,
      charW: charW,
      charGap: charGap,
    );
    totalH = lines.isEmpty
        ? 0
        : lines.length * charH + (lines.length - 1) * lineGap;

    final bool fitsHeight = totalH <= buf.innerRows;
    final bool fitsWidth = lines.every((String line) {
      if (line.isEmpty) return true;
      final int w = line.length * charW + (line.length - 1) * charGap;
      return w <= buf.innerCols;
    });

    if ((fitsHeight && fitsWidth) || scale <= 1) {
      break;
    }
    scale--;
  }

  final int startR = math.max(0, (buf.innerRows - totalH) ~/ 2);

  for (int lineIdx = 0; lineIdx < lines.length; lineIdx++) {
    final String line = lines[lineIdx];
    if (line.isEmpty) continue;
    final Color color = craft.primary;
    final int lineW = line.length * charW + (line.length - 1) * charGap;
    final int startC = switch (cfg.textAlign) {
      PatternTextAlign.left => 0,
      PatternTextAlign.center => (buf.innerCols - lineW) ~/ 2,
      PatternTextAlign.right => buf.innerCols - lineW,
    };
    final int rowBase = startR + lineIdx * (charH + lineGap);

    for (int chIdx = 0; chIdx < line.length; chIdx++) {
      final List<int>? glyph = _font5x7[line[chIdx]];
      if (glyph == null) continue;
      final int colBase = startC + chIdx * (charW + charGap);
      for (int r = 0; r < baseCharH; r++) {
        final int bits = glyph[r];
        for (int c = 0; c < baseCharW; c++) {
          if ((bits & (1 << (baseCharW - 1 - c))) != 0) {
            for (int sy = 0; sy < scale; sy++) {
              for (int sx = 0; sx < scale; sx++) {
                buf.setInner(
                  rowBase + r * scale + sy,
                  colBase + c * scale + sx,
                  color,
                  1,
                );
              }
            }
          }
        }
      }
    }
  }
}

/// Wraps [rawLines] to fit within [maxCols] grid columns given [charW] and [charGap].
List<String> _wrapTextLines({
  required List<String> rawLines,
  required int maxCols,
  required int charW,
  required int charGap,
}) {
  final int step = charW + charGap;
  final int maxChars = step <= 0
      ? 1
      : math.max(1, (maxCols + charGap) ~/ step);
  final List<String> result = <String>[];

  for (final String raw in rawLines) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) {
      result.add('');
      continue;
    }

    final List<String> words = trimmed.split(RegExp(r'\s+'));
    String current = '';

    for (final String word in words) {
      if (word.length > maxChars) {
        if (current.isNotEmpty) {
          result.add(current);
          current = '';
        }
        for (int i = 0; i < word.length; i += maxChars) {
          final int end = math.min(i + maxChars, word.length);
          final String chunk = word.substring(i, end);
          if (end < word.length) {
            result.add(chunk);
          } else {
            current = chunk;
          }
        }
        continue;
      }

      if (current.isEmpty) {
        current = word;
      } else if (current.length + 1 + word.length <= maxChars) {
        current = '$current $word';
      } else {
        result.add(current);
        current = word;
      }
    }

    if (current.isNotEmpty) {
      result.add(current);
    }
  }

  return result;
}
