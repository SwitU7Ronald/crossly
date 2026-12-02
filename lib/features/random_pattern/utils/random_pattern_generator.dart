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
/// folk runners, banded tapestries, outlined floral rosettes, woven drafts,
/// holiday/sampler motifs, and configurable multi-line pixel lettering)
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

  /// Rich curated high-contrast traditional craft palettes for Open Cloth mode
  /// (each with up to 8 coordinated shades that pop on both Light & Dark themes).
  static const List<List<Color>> _openClothPalettes = <List<Color>>[
    // Festive Nordic Sampler
    <Color>[
      Color(0xFFC81D25),
      Color(0xFF1B7A43),
      Color(0xFFE8B923),
      Color(0xFF1B365D),
      Color(0xFF8E1C44),
      Color(0xFF2B6CB0),
      Color(0xFFD97706),
      Color(0xFF2F5D50),
    ],
    // Selbu Cobalt & Crimson
    <Color>[
      Color(0xFF006BB6),
      Color(0xFFB8252A),
      Color(0xFFE09F1F),
      Color(0xFF123462),
      Color(0xFF5FA8D3),
      Color(0xFF2B4C3B),
      Color(0xFFD45B7A),
      Color(0xFF7A2E0B),
    ],
    // Autumn Terracotta & Ochre
    <Color>[
      Color(0xFFC95B0C),
      Color(0xFF2B5B3B),
      Color(0xFFDF9A26),
      Color(0xFF7A2E0B),
      Color(0xFF475B63),
      Color(0xFFB81D2A),
      Color(0xFF1D6A6A),
      Color(0xFF6E3582),
    ],
    // Delft Folk Indigo & Gold
    <Color>[
      Color(0xFF1D3557),
      Color(0xFFD64933),
      Color(0xFFE9B44C),
      Color(0xFF4E86C2),
      Color(0xFF3E7C59),
      Color(0xFF5C245C),
      Color(0xFFC85D3B),
      Color(0xFF218380),
    ],
    // Kilim Earth & Slate
    <Color>[
      Color(0xFF8C1D18),
      Color(0xFF3D5A6C),
      Color(0xFFC67D3E),
      Color(0xFF2E5238),
      Color(0xFFD4A017),
      Color(0xFF4A3224),
      Color(0xFFB56576),
      Color(0xFF1D6A6A),
    ],
    // Southwestern Canyon
    <Color>[
      Color(0xFF9E2A2B),
      Color(0xFF218380),
      Color(0xFFC97A2B),
      Color(0xFF587246),
      Color(0xFFB56576),
      Color(0xFF26282C),
      Color(0xFFE0A82E),
      Color(0xFF2454A6),
    ],
    // Botanical Rose & Sage
    <Color>[
      Color(0xFFA8182E),
      Color(0xFF2E6F40),
      Color(0xFFD49A1A),
      Color(0xFFD45B7A),
      Color(0xFF2454A6),
      Color(0xFF4D1935),
      Color(0xFF3E7C59),
      Color(0xFFC95B0C),
    ],
    // Ink, Teal & Berry
    <Color>[
      Color(0xFF1F242B),
      Color(0xFFB22222),
      Color(0xFF2B4C7E),
      Color(0xFF2F5D50),
      Color(0xFF8C6D46),
      Color(0xFF5A6577),
      Color(0xFFE09F1F),
      Color(0xFF8E1C44),
    ],
    // Floral Tapestry Jewel
    <Color>[
      Color(0xFFB81D2A),
      Color(0xFF1E7B4F),
      Color(0xFFE0A82E),
      Color(0xFF2454A6),
      Color(0xFF6E3582),
      Color(0xFFC85D3B),
      Color(0xFF008B8B),
      Color(0xFFD45B7A),
    ],
    // Spice & Loom
    <Color>[
      Color(0xFFA4421B),
      Color(0xFFE29D22),
      Color(0xFF1D6A6A),
      Color(0xFF57274E),
      Color(0xFF4C6B32),
      Color(0xFF28385E),
      Color(0xFFD64933),
      Color(0xFF4E86C2),
    ],
    // Mediterranean Ceramic
    <Color>[
      Color(0xFF0B5394),
      Color(0xFFE69138),
      Color(0xFF38761D),
      Color(0xFFCC0000),
      Color(0xFF674EA7),
      Color(0xFF134F5C),
      Color(0xFFF1C232),
      Color(0xFFA64D79),
    ],
    // Meadow & Berry
    <Color>[
      Color(0xFF2D6A4F),
      Color(0xFFD90429),
      Color(0xFFF77F00),
      Color(0xFF3A86FF),
      Color(0xFF8338EC),
      Color(0xFFFF006E),
      Color(0xFF40916C),
      Color(0xFF1D3557),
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
      Color(0xFF2E5238),
      Color(0xFF5C245C),
      Color(0xFF2B211B),
      Color(0xFF1D6A6A),
    ],
    // Fair Isle Forest + Snow + Berry Red + Mustard
    <Color>[
      Color(0xFF1B3E26),
      Color(0xFFFAF8F2),
      Color(0xFFEB4D55),
      Color(0xFFF0BA49),
      Color(0xFF8ECAE6),
      Color(0xFFFF9F1C),
      Color(0xFFF4A261),
      Color(0xFFDDBDFC),
    ],
    // Natural Linen + Indigo + Madder + Forest
    <Color>[
      Color(0xFFF3EBDC),
      Color(0xFF1D3557),
      Color(0xFFA82424),
      Color(0xFF225E3B),
      Color(0xFFBD762A),
      Color(0xFF6E3582),
      Color(0xFF006BB6),
      Color(0xFF4A3224),
    ],
    // Midnight Wool + Cream + Gold + Coral + Sky
    <Color>[
      Color(0xFF16263E),
      Color(0xFFF4EFE2),
      Color(0xFFE6B83C),
      Color(0xFFEB5E4B),
      Color(0xFF7CB4E8),
      Color(0xFF70D6A3),
      Color(0xFFF28482),
      Color(0xFFCDB4DB),
    ],
    // Charcoal Hearth + Linen + Terracotta + Sage
    <Color>[
      Color(0xFF22252A),
      Color(0xFFFAF5E8),
      Color(0xFFEB6841),
      Color(0xFF6EC488),
      Color(0xFFEBB844),
      Color(0xFF72B5E8),
      Color(0xFFFF758F),
      Color(0xFFB388EB),
    ],
    // Southwestern Ochre + Charcoal + Ivory + Crimson
    <Color>[
      Color(0xFFAD6E28),
      Color(0xFF1F2124),
      Color(0xFFF7F4EC),
      Color(0xFF6A1012),
      Color(0xFF1B4D4C),
      Color(0xFF2B2D42),
      Color(0xFF0F3D2E),
      Color(0xFF4A1942),
    ],
    // Nordic Slate + Snow + Crimson + Tan
    <Color>[
      Color(0xFF2B3F52),
      Color(0xFFF8F9FA),
      Color(0xFFE04848),
      Color(0xFFE8B468),
      Color(0xFF82D1B8),
      Color(0xFF90CAF9),
      Color(0xFFF48FB1),
      Color(0xFFFFCC80),
    ],
    // Terracotta Loom + Cream + Gold + Deep Slate
    <Color>[
      Color(0xFF6B2714),
      Color(0xFFF6EFE0),
      Color(0xFFE5A93C),
      Color(0xFFA8DADC),
      Color(0xFF90BE6D),
      Color(0xFFF28482),
      Color(0xFFFFE66D),
      Color(0xFFD8BBFF),
    ],
    // Warm Ivory + Berry + Peacock + Plum
    <Color>[
      Color(0xFFFBF6EE),
      Color(0xFF9B2226),
      Color(0xFF005F73),
      Color(0xFFCA6702),
      Color(0xFF5A189A),
      Color(0xFF2D6A4F),
      Color(0xFF0A9396),
      Color(0xFF3D405B),
    ],
    // Deep Plum Cloth + Pearl + Marigold + Mint
    <Color>[
      Color(0xFF331832),
      Color(0xFFFDF0D5),
      Color(0xFFF4A261),
      Color(0xFF80ED99),
      Color(0xFF64DFDF),
      Color(0xFFFF6B6B),
      Color(0xFFFFE66D),
      Color(0xFFB8C0FF),
    ],
  ];

  /// Returns an unmodifiable list of unique opaque [Color] values preserving
  /// first-seen order.
  static List<Color> deduplicateOpaque(Iterable<Color> colors) =>
      ColorUtils.deduplicateOpaque(colors);

  /// Resolves the active opaque color palette for [config].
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

  static int _mixSeed32(int a, int b) {
    int h = (a ^ _autoPaletteSeedMix) & 0xFFFFFFFF;
    h = _mul32(h ^ (b & 0xFFFFFFFF), 0x85EBCA6B);
    h = _mul32(h ^ (h >> 13), 0xC2B2AE35);
    return (h ^ (h >> 16)) & 0xFFFFFFFF;
  }

  static List<Color> _resolveAutoPalette(RandomPatternConfig cfg) {
    final int mixedSeed = _mixSeed32(cfg.seed, cfg.colorSeed);
    final math.Random rng = math.Random(mixedSeed);
    final int targetCount = cfg.colorCount.clamp(
      RandomPatternConfig.minColorCount,
      RandomPatternConfig.maxColorCount,
    );

    final List<Color> chosen = <Color>[];
    final Set<int> seenArgb = <int>{};

    if (cfg.groundMode == PatternGroundMode.solidGround && targetCount >= 2) {
      final List<List<Color>> candidates = <List<Color>>[
        ..._solidGroundPalettesFor(cfg.algorithm),
        ..._wovenGroundPalettes,
      ];
      // Half of colorSeed rolls use procedural harmonious palettes so Auto Color
      // always offers deep, virtually unlimited variety beyond curated presets.
      final bool useProcedural = cfg.colorSeed > 0 && rng.nextBool();
      final List<Color> base = useProcedural
          ? _buildProceduralWovenPalette(rng, targetCount)
          : candidates[rng.nextInt(candidates.length)];

      final Color ground = ChartPalette.forceOpaque(base[0]);
      chosen.add(ground);
      seenArgb.add(ground.toARGB32());

      final List<Color> fgPool = base
          .skip(1)
          .map(ChartPalette.forceOpaque)
          .toList(growable: true);

      // Rotate foreground colors on colorSeed changes for fresh role pairings.
      if (fgPool.length > 1 && cfg.colorSeed > 0) {
        final int rot = rng.nextInt(fgPool.length);
        if (rot > 0) {
          fgPool.setAll(0, <Color>[
            ...fgPool.sublist(rot),
            ...fgPool.sublist(0, rot),
          ]);
        }
      }

      if (fgPool.isNotEmpty && _contrastRatio(ground, fgPool[0]) < 3.8) {
        final int bestReadableIdx = fgPool.indexWhere(
          (Color c) => _contrastRatio(ground, c) >= 3.8,
        );
        if (bestReadableIdx > 0) {
          final Color readable = fgPool.removeAt(bestReadableIdx);
          fgPool.insert(0, readable);
        } else {
          fgPool.sort(
            (Color a, Color b) =>
                _contrastRatio(ground, b).compareTo(_contrastRatio(ground, a)),
          );
        }
      }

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
        for (final Color c in extras) {
          if (chosen.length >= targetCount) break;
          if (seenArgb.add(c.toARGB32())) {
            chosen.add(c);
          }
        }
      }

      return List<Color>.unmodifiable(<Color>[
        chosen.first,
        ...chosen.skip(1).map((Color c) => _applyVibrancy(c, cfg.colorVibrancy)),
      ]);
    }

    // Open cloth (or 1-color solidGround where generate() synthesizes ground):
    final List<List<Color>> candidates = <List<Color>>[
      ..._openClothPalettesFor(cfg.algorithm),
      ..._openClothPalettes,
    ];
    final bool useProcedural = cfg.colorSeed > 0 && rng.nextBool();
    final List<Color> base = useProcedural
        ? _buildProceduralOpenPalette(rng, targetCount)
        : candidates[rng.nextInt(candidates.length)];
    final List<Color> primaryPool = base
        .map(ChartPalette.forceOpaque)
        .toList(growable: true);

    if (primaryPool.length > 1 && cfg.colorSeed > 0) {
      final int rot = rng.nextInt(primaryPool.length);
      if (rot > 0) {
        primaryPool.setAll(0, <Color>[
          ...primaryPool.sublist(rot),
          ...primaryPool.sublist(0, rot),
        ]);
      }
    }

    for (final Color c in primaryPool) {
      if (chosen.length >= targetCount) break;
      if (seenArgb.add(c.toARGB32())) {
        chosen.add(c);
      }
    }

    if (chosen.length < targetCount) {
      final bool includeNeutrals = targetCount >= ChartPalette.colors.length;
      final List<Color> extras =
          ChartPalette.colors
              .map(
                (NamedCraftColor item) => ChartPalette.forceOpaque(item.color),
              )
              .where(
                (Color c) =>
                    includeNeutrals ||
                    (c.toARGB32() != 0xFFFFFFFF && c.toARGB32() != 0xFF000000),
              )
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

    return List<Color>.unmodifiable(
      chosen
          .map((Color c) => _applyVibrancy(c, cfg.colorVibrancy))
          .toList(growable: false),
    );
  }

  static List<Color> _buildProceduralOpenPalette(math.Random rng, int count) {
    final double baseHue = rng.nextDouble() * 360.0;
    final int harmony = rng.nextInt(4);
    final List<double> offsets = switch (harmony) {
      // Complementary + split
      0 => <double>[0, 180, 30, 210, 150, 330, 60, 240, 120, 300],
      // Triadic
      1 => <double>[0, 120, 240, 30, 150, 270, 60, 180, 300, 90],
      // Analogous + accent
      2 => <double>[0, 32, 328, 180, 64, 296, 148, 212, 96, 264],
      // Tetradic / Golden-angle craft wheel
      _ => List<double>.generate(10, (int i) => i * 137.508),
    };
    final List<Color> result = <Color>[];
    final int n = math.max(8, count);
    for (int i = 0; i < n; i++) {
      final double hue = (baseHue + offsets[i % offsets.length]) % 360.0;
      final double sat = 0.56 + rng.nextDouble() * 0.30;
      final double light = (i % 3 == 0)
          ? 0.36 + rng.nextDouble() * 0.14
          : (i % 3 == 1)
          ? 0.44 + rng.nextDouble() * 0.16
          : 0.52 + rng.nextDouble() * 0.14;
      result.add(
        ChartPalette.forceOpaque(
          HSLColor.fromAHSL(1.0, hue, sat, light).toColor(),
        ),
      );
    }
    return result;
  }

  static List<Color> _buildProceduralWovenPalette(math.Random rng, int count) {
    final bool darkCloth = rng.nextBool();
    final double clothHue = rng.nextDouble() * 360.0;
    final Color ground = ChartPalette.forceOpaque(
      HSLColor.fromAHSL(
        1.0,
        clothHue,
        darkCloth ? 0.28 + rng.nextDouble() * 0.25 : 0.22 + rng.nextDouble() * 0.22,
        darkCloth ? 0.14 + rng.nextDouble() * 0.10 : 0.90 + rng.nextDouble() * 0.06,
      ).toColor(),
    );

    final List<Color> result = <Color>[ground];
    final double baseHue = (clothHue + 90.0 + rng.nextDouble() * 180.0) % 360.0;
    final int n = math.max(8, count);
    for (int i = 0; i < n; i++) {
      final double hue = (baseHue + i * 137.508) % 360.0;
      final double sat = 0.58 + rng.nextDouble() * 0.30;
      final double light = darkCloth
          ? 0.62 + rng.nextDouble() * 0.24
          : 0.26 + rng.nextDouble() * 0.22;
      result.add(
        ChartPalette.forceOpaque(
          HSLColor.fromAHSL(1.0, hue, sat, light).toColor(),
        ),
      );
    }
    return result;
  }

  static Color _applyVibrancy(Color color, double vibrancy) {
    if ((vibrancy - RandomPatternConfig.defaultColorVibrancy).abs() < 0.01) {
      return color;
    }
    final HSLColor hsl = HSLColor.fromColor(color);
    // Scale saturation smoothly: 0.0 -> 0.35x, 0.75 -> 1.0x, 1.0 -> 1.30x.
    final double factor = vibrancy <= 0.75
        ? 0.35 + (vibrancy / 0.75) * 0.65
        : 1.0 + ((vibrancy - 0.75) / 0.25) * 0.30;
    final double nextSat = (hsl.saturation * factor).clamp(0.0, 1.0);
    return ChartPalette.forceOpaque(hsl.withSaturation(nextSat).toColor());
  }

  static List<List<Color>> _openClothPalettesFor(
    RandomPatternAlgorithm algorithm,
  ) {
    switch (algorithm) {
      case RandomPatternAlgorithm.christmasTree:
        return const <List<Color>>[
          <Color>[
            Color(0xFF1B7A43),
            Color(0xFFC81D25),
            Color(0xFFE8B923),
            Color(0xFF1B365D),
            Color(0xFF8E1C44),
            Color(0xFF5FA8D3),
          ],
          <Color>[
            Color(0xFF225E3B),
            Color(0xFFD62828),
            Color(0xFFF0BA49),
            Color(0xFF2B4C3B),
            Color(0xFF1D3557),
            Color(0xFFD45B7A),
          ],
          <Color>[
            Color(0xFF2D6A4F),
            Color(0xFFB81D2A),
            Color(0xFFFFB703),
            Color(0xFF219EBC),
            Color(0xFF6E3582),
            Color(0xFFFB8500),
          ],
          <Color>[
            Color(0xFF1E7B4F),
            Color(0xFF9E2A2B),
            Color(0xFFE09F3E),
            Color(0xFF335C67),
            Color(0xFF540B0E),
            Color(0xFF4E86C2),
          ],
        ];
      case RandomPatternAlgorithm.heartSampler:
        return const <List<Color>>[
          <Color>[
            Color(0xFFC81D25),
            Color(0xFFD45B7A),
            Color(0xFFE8B923),
            Color(0xFF6A1012),
            Color(0xFF2E6F40),
            Color(0xFF1D3557),
          ],
          <Color>[
            Color(0xFFA8182E),
            Color(0xFFEB5E4B),
            Color(0xFF4D1935),
            Color(0xFFD49A1A),
            Color(0xFF1D3557),
            Color(0xFF218380),
          ],
          <Color>[
            Color(0xFFD90429),
            Color(0xFFFF4D6D),
            Color(0xFF800F2F),
            Color(0xFF3A86FF),
            Color(0xFFFFBE0B),
            Color(0xFF2B9348),
          ],
          <Color>[
            Color(0xFFB5179E),
            Color(0xFF7209B7),
            Color(0xFFF72585),
            Color(0xFF4361EE),
            Color(0xFF4CC9F0),
            Color(0xFFF0BA49),
          ],
        ];
      case RandomPatternAlgorithm.floralBotanical:
        return const <List<Color>>[
          <Color>[
            Color(0xFFA8182E),
            Color(0xFF2E6F40),
            Color(0xFFD49A1A),
            Color(0xFFD45B7A),
            Color(0xFF2454A6),
            Color(0xFF6E3582),
          ],
          <Color>[
            Color(0xFFC85D3B),
            Color(0xFF1E7B4F),
            Color(0xFFE0A82E),
            Color(0xFF6E3582),
            Color(0xFF1D3557),
            Color(0xFF40916C),
          ],
          <Color>[
            Color(0xFF0077B6),
            Color(0xFF2D6A4F),
            Color(0xFFFFB703),
            Color(0xFFFB5607),
            Color(0xFF8338EC),
            Color(0xFFFF006E),
          ],
          <Color>[
            Color(0xFF9E2A2B),
            Color(0xFF386641),
            Color(0xFFBC4749),
            Color(0xFF6A994E),
            Color(0xFFE09F3E),
            Color(0xFF335C67),
          ],
        ];
      case RandomPatternAlgorithm.textPattern:
        return const <List<Color>>[
          <Color>[
            Color(0xFF1D3557),
            Color(0xFFC81D25),
            Color(0xFF1B7A43),
            Color(0xFFE09F1F),
            Color(0xFF5C245C),
            Color(0xFF218380),
          ],
          <Color>[
            Color(0xFFB81D2A),
            Color(0xFF1B365D),
            Color(0xFF2E6F40),
            Color(0xFFD49A1A),
            Color(0xFF6E3582),
            Color(0xFFC95B0C),
          ],
          <Color>[
            Color(0xFF1B7A43),
            Color(0xFF1D3557),
            Color(0xFFC81D25),
            Color(0xFFE8B923),
            Color(0xFF4D1935),
            Color(0xFF006BB6),
          ],
          <Color>[
            Color(0xFF006BB6),
            Color(0xFFE63946),
            Color(0xFFF4A261),
            Color(0xFF2A9D8F),
            Color(0xFF264653),
            Color(0xFF8338EC),
          ],
          <Color>[
            Color(0xFF5C245C),
            Color(0xFFD64933),
            Color(0xFF3E7C59),
            Color(0xFF0B5394),
            Color(0xFFE9B44C),
            Color(0xFF8C1D18),
          ],
        ];
      case RandomPatternAlgorithm.nordicStar:
      case RandomPatternAlgorithm.sacredCross:
        return const <List<Color>>[
          <Color>[
            Color(0xFF006BB6),
            Color(0xFFB8252A),
            Color(0xFFE09F1F),
            Color(0xFF123462),
            Color(0xFF2B4C3B),
            Color(0xFF5FA8D3),
          ],
          <Color>[
            Color(0xFFC81D25),
            Color(0xFF1B365D),
            Color(0xFFE8B923),
            Color(0xFF1B7A43),
            Color(0xFF8E1C44),
            Color(0xFF4E86C2),
          ],
          <Color>[
            Color(0xFF4A1942),
            Color(0xFFD49A1A),
            Color(0xFF8C1D18),
            Color(0xFF1D6A6A),
            Color(0xFF2E5238),
            Color(0xFF3D5A6C),
          ],
          <Color>[
            Color(0xFF1D3557),
            Color(0xFF2A9D8F),
            Color(0xFFE76F51),
            Color(0xFFE9C46A),
            Color(0xFF264653),
            Color(0xFF9E2A2B),
          ],
        ];
      case RandomPatternAlgorithm.mandalaMedallion:
      case RandomPatternAlgorithm.stainedGlass:
        return const <List<Color>>[
          <Color>[
            Color(0xFF2454A6),
            Color(0xFFB81D2A),
            Color(0xFFE0A82E),
            Color(0xFF1E7B4F),
            Color(0xFF6E3582),
            Color(0xFF008B8B),
          ],
          <Color>[
            Color(0xFF6E3582),
            Color(0xFF1D6A6A),
            Color(0xFFE29D22),
            Color(0xFFC81D25),
            Color(0xFF28385E),
            Color(0xFF4C6B32),
          ],
          <Color>[
            Color(0xFF1F242B),
            Color(0xFFD90429),
            Color(0xFF3A86FF),
            Color(0xFFFFBE0B),
            Color(0xFF2B9348),
            Color(0xFF8338EC),
          ],
          <Color>[
            Color(0xFF134F5C),
            Color(0xFFE69138),
            Color(0xFFCC0000),
            Color(0xFF38761D),
            Color(0xFF674EA7),
            Color(0xFF0B5394),
          ],
        ];
      case RandomPatternAlgorithm.autoMix:
      case RandomPatternAlgorithm.tribalKilim:
      case RandomPatternAlgorithm.chevronZigzag:
      case RandomPatternAlgorithm.basketWeave:
      case RandomPatternAlgorithm.diamondLattice:
      case RandomPatternAlgorithm.ginghamPlaid:
      case RandomPatternAlgorithm.mosaicTile:
      case RandomPatternAlgorithm.polkaScatter:
        return _openClothPalettes;
    }
  }

  static List<List<Color>> _solidGroundPalettesFor(
    RandomPatternAlgorithm algorithm,
  ) {
    switch (algorithm) {
      case RandomPatternAlgorithm.christmasTree:
        return const <List<Color>>[
          <Color>[
            Color(0xFFF3EBDC),
            Color(0xFF1B7A43),
            Color(0xFFC81D25),
            Color(0xFFE8B923),
            Color(0xFF1D3557),
            Color(0xFF8E1C44),
          ],
          <Color>[
            Color(0xFF16263E),
            Color(0xFF2E8B57),
            Color(0xFFEB4D55),
            Color(0xFFF0BA49),
            Color(0xFFFAF8F2),
            Color(0xFF7CB4E8),
          ],
          <Color>[
            Color(0xFF5C1018),
            Color(0xFF52B788),
            Color(0xFFFFE66D),
            Color(0xFFFAF8F2),
            Color(0xFF8ECAE6),
            Color(0xFFF4A261),
          ],
        ];
      case RandomPatternAlgorithm.heartSampler:
        return const <List<Color>>[
          <Color>[
            Color(0xFFF3EBDC),
            Color(0xFFC81D25),
            Color(0xFFD45B7A),
            Color(0xFF6A1012),
            Color(0xFFE8B923),
            Color(0xFF1D3557),
          ],
          <Color>[
            Color(0xFF22252A),
            Color(0xFFEB4D55),
            Color(0xFFF4EFE2),
            Color(0xFFEBB844),
            Color(0xFFD45B7A),
            Color(0xFF7CB4E8),
          ],
          <Color>[
            Color(0xFFFDF0F5),
            Color(0xFFB5179E),
            Color(0xFFC81D25),
            Color(0xFF3A0CA3),
            Color(0xFF2D6A4F),
            Color(0xFFE09F1F),
          ],
        ];
      case RandomPatternAlgorithm.floralBotanical:
        return const <List<Color>>[
          <Color>[
            Color(0xFFF3EBDC),
            Color(0xFFA8182E),
            Color(0xFF225E3B),
            Color(0xFFBD762A),
            Color(0xFF1D3557),
            Color(0xFF6E3582),
          ],
          <Color>[
            Color(0xFF1B3E26),
            Color(0xFFFAF8F2),
            Color(0xFFEB4D55),
            Color(0xFFF0BA49),
            Color(0xFF8ECAE6),
            Color(0xFFFF9F1C),
          ],
        ];
      case RandomPatternAlgorithm.textPattern:
        return const <List<Color>>[
          <Color>[
            Color(0xFFFAF8F2),
            Color(0xFF1D3557),
            Color(0xFFC81D25),
            Color(0xFF1B7A43),
            Color(0xFF5C245C),
            Color(0xFFC95B0C),
          ],
          <Color>[
            Color(0xFF16263E),
            Color(0xFFF4EFE2),
            Color(0xFFE6B83C),
            Color(0xFFEB5E4B),
            Color(0xFF7CB4E8),
            Color(0xFF70D6A3),
          ],
          <Color>[
            Color(0xFF22252A),
            Color(0xFFFAF5E8),
            Color(0xFFEB6841),
            Color(0xFF6EC488),
            Color(0xFFEBB844),
            Color(0xFF72B5E8),
          ],
          <Color>[
            Color(0xFFEDE0C8),
            Color(0xFF8C1D18),
            Color(0xFF3D5A6C),
            Color(0xFF2E5238),
            Color(0xFF4A3224),
            Color(0xFF006BB6),
          ],
        ];
      case RandomPatternAlgorithm.autoMix:
      case RandomPatternAlgorithm.nordicStar:
      case RandomPatternAlgorithm.mandalaMedallion:
      case RandomPatternAlgorithm.tribalKilim:
      case RandomPatternAlgorithm.chevronZigzag:
      case RandomPatternAlgorithm.basketWeave:
      case RandomPatternAlgorithm.diamondLattice:
      case RandomPatternAlgorithm.ginghamPlaid:
      case RandomPatternAlgorithm.mosaicTile:
      case RandomPatternAlgorithm.polkaScatter:
      case RandomPatternAlgorithm.sacredCross:
      case RandomPatternAlgorithm.stainedGlass:
        return _wovenGroundPalettes;
    }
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
    final List<Color> vibrantFg = separated.fgColors
        .map((Color c) => _applyVibrancy(c, cfg.colorVibrancy))
        .toList(growable: false);
    final _CraftPalette craft = _CraftPalette(vibrantFg);

    final RandomPatternAlgorithm activeAlgorithm = _resolveAlgorithm(
      cfg: cfg,
      rows: rows,
      columns: columns,
    );

    final PatternSymmetry effectiveSymmetry = cfg.symmetry.resolveEffective(
      activeAlgorithm,
      halfDropOffset: cfg.halfDropOffset,
    );

    final _BorderLayout border = _computeBorderLayout(
      rows: rows,
      columns: columns,
      algorithm: activeAlgorithm,
      borderStyle: cfg.borderStyle,
      borderThickness: cfg.borderThickness,
      motifSpacing: cfg.motifSpacing,
      textRepeatTile: cfg.textRepeatTile,
    );

    final _StitchBuffer buf = _StitchBuffer(
      rows: rows,
      columns: columns,
      border: border,
    );

    // 1. Draw perimeter / edge border frame using an independent RNG so
    // changing borderStyle never alters the inner motif variation.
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

    // 2. Synthesize inner motif/text (using expanded virtual buffer when rotated
    // so arbitrary rotation angles fill corners cleanly without blank cutoffs).
    final int rotDeg = cfg.patternRotation % 360;
    if (rotDeg != 0 && buf.innerRows > 1 && buf.innerCols > 1) {
      final int ih = buf.innerRows;
      final int iw = buf.innerCols;
      final double halfDiag = 0.5 * math.sqrt(iw * iw + ih * ih);
      final int padR = math.max(0, (halfDiag - ih * 0.5).ceil() + 2);
      final int padC = math.max(0, (halfDiag - iw * 0.5).ceil() + 2);
      final int virtH = ih + 2 * padR;
      final int virtW = iw + 2 * padC;

      final _StitchBuffer virtBuf = _StitchBuffer(
        rows: virtH,
        columns: virtW,
        border: _BorderLayout.none(virtH, virtW),
      );

      _synthesizeInner(
        buf: virtBuf,
        activeAlgorithm: activeAlgorithm,
        cfg: cfg,
        craft: craft,
        groundColor: groundColor,
        effectiveSymmetry: effectiveSymmetry,
      );

      _sampleRotatedInto(
        src: virtBuf,
        dst: buf,
        degrees: rotDeg,
        padR: padR,
        padC: padC,
      );
    } else {
      _synthesizeInner(
        buf: buf,
        activeAlgorithm: activeAlgorithm,
        cfg: cfg,
        craft: craft,
        groundColor: groundColor,
        effectiveSymmetry: effectiveSymmetry,
      );
    }

    // 3. Apply organic hand-woven jitter & symmetric density thinning.
    if (cfg.patternJitter > 0.01) {
      _applyPatternJitter(
        buf,
        cfg.patternJitter,
        math.Random(cfg.seed ^ 0x9E3779B9),
      );
    }

    if (cfg.density < 0.999) {
      _applyDensityThinning(
        buf: buf,
        cfg: cfg,
        border: border,
        effectiveSymmetry: effectiveSymmetry,
      );
    }

    // 4. Fill unpainted cells ONLY when Woven Ground (solidGround) is active.
    // Open Cloth (unpainted) leaves background boxes null for airy stitch work.
    final int total = rows * columns;
    if (groundColor != null) {
      for (int i = 0; i < total; i++) {
        buf.cells[i] ??= groundColor;
      }
    }

    // 5. Preserve existing painted boxes last when fillEmptyOnly is enabled.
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

  static void _synthesizeInner({
    required _StitchBuffer buf,
    required RandomPatternAlgorithm activeAlgorithm,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required Color? groundColor,
    required PatternSymmetry effectiveSymmetry,
  }) {
    final math.Random rng = math.Random(cfg.seed);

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
        _generateStarLattice(buf: buf, cfg: cfg, craft: craft, rng: rng);
    }

    _applyInnerSymmetry(buf, effectiveSymmetry);
  }

  static void _sampleRotatedInto({
    required _StitchBuffer src,
    required _StitchBuffer dst,
    required int degrees,
    required int padR,
    required int padC,
  }) {
    final int h = dst.innerRows;
    final int w = dst.innerCols;
    final double rad = -degrees * math.pi / 180.0;
    final double cosA = math.cos(rad);
    final double sinA = math.sin(rad);
    final double dstCy = (h - 1) * 0.5;
    final double dstCx = (w - 1) * 0.5;
    final double srcCy = dstCy + padR;
    final double srcCx = dstCx + padC;

    for (int r = 0; r < h; r++) {
      for (int c = 0; c < w; c++) {
        final double dy = r - dstCy;
        final double dx = c - dstCx;
        final int sr = (srcCy + dy * cosA - dx * sinA).round();
        final int sc = (srcCx + dy * sinA + dx * cosA).round();
        final int role = src.innerRoleAt(sr, sc);
        final Color? color = src.innerColorAt(sr, sc);
        if (role != _roleEmpty && color != null) {
          dst.setInner(r, c, color, role);
        }
      }
    }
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

  static bool _usesInterTileSpacing(
    RandomPatternAlgorithm algorithm,
    bool textRepeatTile,
  ) {
    return switch (algorithm) {
      RandomPatternAlgorithm.diamondLattice ||
      RandomPatternAlgorithm.nordicStar ||
      RandomPatternAlgorithm.floralBotanical ||
      RandomPatternAlgorithm.ginghamPlaid ||
      RandomPatternAlgorithm.basketWeave ||
      RandomPatternAlgorithm.mosaicTile ||
      RandomPatternAlgorithm.polkaScatter ||
      RandomPatternAlgorithm.heartSampler ||
      RandomPatternAlgorithm.christmasTree ||
      RandomPatternAlgorithm.sacredCross ||
      RandomPatternAlgorithm.stainedGlass => true,
      RandomPatternAlgorithm.textPattern => textRepeatTile,
      RandomPatternAlgorithm.mandalaMedallion ||
      RandomPatternAlgorithm.tribalKilim ||
      RandomPatternAlgorithm.chevronZigzag ||
      RandomPatternAlgorithm.autoMix => false,
    };
  }

  static _BorderLayout _computeBorderLayout({
    required int rows,
    required int columns,
    required RandomPatternAlgorithm algorithm,
    required PatternBorderStyle borderStyle,
    required int borderThickness,
    int motifSpacing = 0,
    bool textRepeatTile = false,
  }) {
    final bool tiledSpacing = _usesInterTileSpacing(algorithm, textRepeatTile);

    if (borderStyle == PatternBorderStyle.none) {
      // Non-tiled centered/runner patterns use motifSpacing as outer padding when borderless;
      // tiled patterns apply motifSpacing directly between motif cells instead.
      if (motifSpacing <= 0 || tiledSpacing) {
        return _BorderLayout.none(rows, columns);
      }
      final int maxPad = math.max(0, (math.min(rows, columns) - 3) ~/ 2);
      final int pad = math.min(motifSpacing, maxPad);
      return _BorderLayout(
        mode: _BorderMode.none,
        thickness: 0,
        gutter: pad,
        innerTop: pad,
        innerLeft: pad,
        innerRows: math.max(1, rows - 2 * pad),
        innerCols: math.max(1, columns - 2 * pad),
      );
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
      final int baseGutter = remaining >= 14 && t >= 2
          ? 2
          : (remaining >= 5 ? 1 : 0);
      final int maxExtra = math.max(0, (remaining - 2 * baseGutter - 1) ~/ 2);
      final int gutter = baseGutter + math.min(motifSpacing, maxExtra);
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
      final int baseGutter = remaining >= 8 ? 1 : 0;
      final int maxExtra = math.max(0, (remaining - 2 * baseGutter - 2) ~/ 2);
      final int gutter = baseGutter + math.min(motifSpacing, maxExtra);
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

    // Full 4-sided mitered frame.
    final int minDim = math.min(rows, columns);
    final int maxT = math.max(0, (minDim - 4) ~/ 2);
    final int t = math.min(borderThickness, maxT);
    if (t <= 0) {
      return _BorderLayout.none(rows, columns);
    }
    final int remaining = minDim - 2 * t;
    final int baseGutter = remaining >= 5 ? 1 : 0;
    final int borderSpace = tiledSpacing
        ? math.min(motifSpacing, 2)
        : motifSpacing;
    final int maxExtra = math.max(0, (remaining - 2 * baseGutter - 2) ~/ 2);
    final int gutter = baseGutter + math.min(borderSpace, maxExtra);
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
        if (d == 0 || d == t - 1) return c1;
        if (complexity == PatternComplexity.simple && d == 1 && t >= 3) {
          return null;
        }
        if (complexity == PatternComplexity.intricate &&
            d == t ~/ 2 &&
            s.isOdd &&
            tri) {
          return c3;
        }
        return multi ? craft.colorAt(1 + (d - 1)) : c1;

      case PatternBorderStyle.checkered:
        if (t == 1) {
          return s.isEven ? c1 : (multi ? c2 : null);
        }
        if (t >= 3 && (d == 0 || d == t - 1)) {
          return d == 0 ? c1 : (multi ? c2 : c1);
        }
        final int blockSize = t >= 4 ? 2 : (variant == 0 ? 1 : 2);
        final int block = s ~/ blockSize;
        final bool alt = (block + d).isEven;
        return alt ? c1 : (tri ? c3 : (multi ? c2 : null));

      case PatternBorderStyle.zigzag:
        if (t == 1) {
          return (s % 3 == 0) ? c1 : ((s % 3 == 1 && multi) ? c2 : null);
        }
        final int amp = math.max(1, t - 1);
        final int wave = _triWave(s, amp);
        if (d == wave) return c1;
        if (multi && (d - wave).abs() == 1 && s.isEven) {
          return c2;
        }
        if (complexity == PatternComplexity.intricate &&
            (d == 0 || d == t - 1) &&
            s % (amp * 2) == amp) {
          return tri ? c3 : c2;
        }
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
        if (d == 0 || d == t - 1) return c1;
        if (dr == t ~/ 2 && dc == t ~/ 2) {
          return tri ? c3 : (multi ? c2 : c1);
        }
        if (d == 1 && complexity == PatternComplexity.simple && t >= 3) {
          return null;
        }
        return multi ? craft.colorAt(1 + (d - 1)) : c1;
      case PatternBorderStyle.checkered:
        if (d == 0) return c1;
        if (dr == dc && dr == t - 1) return tri ? c3 : c1;
        return ((dr + dc).isEven) ? (multi ? c2 : c1) : (tri ? c3 : null);
      case PatternBorderStyle.zigzag:
        if (dr + dc == t - 1) return c1;
        if (dr == dc && (dr == 0 || dr == t - 1)) {
          return tri ? c3 : (multi ? c2 : c1);
        }
        return null;
    }
  }

  static int _triWave(int s, int maxAmp) {
    if (maxAmp <= 0) return 0;
    final int period = maxAmp * 2;
    final int m = s % period;
    return m <= maxAmp ? m : period - m;
  }

  // ---------------------------------------------------------------------------
  // 1. Diamond Lattice
  // ---------------------------------------------------------------------------

  static void _generateDiamondLattice({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required math.Random rng,
  }) {
    final int tw = math.max(3, cfg.tileWidth);
    final int th = math.max(3, cfg.tileHeight);
    final int spacing = cfg.motifSpacing;
    final int strideW = tw + spacing;
    final int strideH = th + spacing;
    final double hx = tw * 0.5;
    final double hy = th * 0.5;
    final int variant = rng.nextInt(4);
    final double strokeNorm =
        0.13 +
        ((cfg.strokeThickness - 1) / math.max(4, math.min(tw, th))) * 0.65;

    for (int ir = 0; ir < buf.innerRows; ir++) {
      for (int ic = 0; ic < buf.innerCols; ic++) {
        final int tileCol = ic ~/ strideW;
        final int drop = (cfg.halfDropOffset && tileCol.isOdd)
            ? (strideH ~/ 2)
            : 0;
        final int tileRow = (ir + drop) ~/ strideH;
        final int lx = ic % strideW;
        final int ly = (ir + drop) % strideH;
        if (lx >= tw || ly >= th) continue;

        final double dx = (lx + 0.5 - hx).abs() / math.max(1.0, hx);
        final double dy = (ly + 0.5 - hy).abs() / math.max(1.0, hy);
        final double d = dx + dy;

        final Color tilePrimary = craft.colorAt((tileCol + tileRow) % 2 == 0 ? 0 : (craft.count > 3 ? 3 : 0));
        final Color tileSecondary = craft.colorAt(1 + ((tileCol + tileRow) % math.max(1, craft.count - 1)));
        final Color tileAccent = craft.colorAt(2 + ((tileCol * 2 + tileRow) % math.max(1, craft.count)));

        switch (variant) {
          case 0:
            // Classic nested diamond lattice
            if ((d - 1.0).abs() <= strokeNorm) {
              buf.setInner(ir, ic, tilePrimary, _rolePrimary);
            } else if (cfg.complexity != PatternComplexity.simple &&
                (d - 0.55).abs() <= strokeNorm * 0.85) {
              buf.setInner(ir, ic, tileSecondary, _roleSecondary);
            } else if (d <= 0.22) {
              buf.setInner(ir, ic, tileAccent, _roleAccent);
            } else if (cfg.complexity == PatternComplexity.intricate &&
                (lx == 0 || ly == 0 || lx == tw - 1 || ly == th - 1) &&
                ((ic + ir).isEven)) {
              buf.setInner(ir, ic, tileSecondary, _roleSecondary);
            }
          case 1:
            // Double-ringed interlocking trellis
            if ((d - 0.96).abs() <= strokeNorm * 0.9 ||
                (d - 0.72).abs() <= strokeNorm * 0.65) {
              buf.setInner(
                ir,
                ic,
                (d > 0.84) ? tilePrimary : tileSecondary,
                _rolePrimary,
              );
            } else if (d <= 0.28) {
              buf.setInner(ir, ic, tileAccent, _roleAccent);
            }
          case 2:
            // Beaded ogee diamond
            if ((d - 0.95).abs() <= strokeNorm) {
              final bool bead = (lx + ly).isEven || cfg.strokeThickness > 1;
              if (bead) {
                buf.setInner(ir, ic, tilePrimary, _rolePrimary);
              }
            } else if (d < 0.65 &&
                cfg.complexity != PatternComplexity.simple &&
                (dx < 0.18 || dy < 0.18)) {
              buf.setInner(ir, ic, tileSecondary, _roleSecondary);
            } else if (d <= 0.24) {
              buf.setInner(ir, ic, tileAccent, _roleAccent);
            }
          default:
            // Faceted harlequin diamond
            if ((d - 1.0).abs() <= strokeNorm * 0.85) {
              buf.setInner(ir, ic, craft.primary, _rolePrimary);
            } else if (d < 1.0) {
              final int quad = (lx < hx ? 0 : 1) + (ly < hy ? 0 : 2);
              if (d <= 0.25) {
                buf.setInner(ir, ic, craft.accent, _roleAccent);
              } else if (cfg.complexity != PatternComplexity.simple ||
                  quad.isEven) {
                buf.setInner(
                  ir,
                  ic,
                  craft.colorAt(1 + ((tileCol + tileRow + quad) % math.max(1, craft.count - 1))),
                  _roleSecondary,
                );
              }
            }
        }
      }
    }
  }

  // ---------------------------------------------------------------------------
  // 2. Gingham & Plaid
  // ---------------------------------------------------------------------------

  static void _generateGinghamPlaid({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required math.Random rng,
  }) {
    final int tw = math.max(4, cfg.tileWidth);
    final int th = math.max(4, cfg.tileHeight);
    final int spacing = cfg.motifSpacing;
    final int strideW = tw + spacing;
    final int strideH = th + spacing;
    final int halfW = math.max(2, tw ~/ 2);
    final int halfH = math.max(2, th ~/ 2);
    final int variant = rng.nextInt(4);
    final int stripeW = math.max(1, math.min(tw ~/ 3, (cfg.strokeThickness + 1) ~/ 2));
    final int stripeH = math.max(1, math.min(th ~/ 3, (cfg.strokeThickness + 1) ~/ 2));

    for (int ir = 0; ir < buf.innerRows; ir++) {
      final int tileRow = ir ~/ strideH;
      final int ly = ir % strideH;
      if (ly >= th) continue;

      for (int ic = 0; ic < buf.innerCols; ic++) {
        final int tileCol = ic ~/ strideW;
        final int lx = ic % strideW;
        if (lx >= tw) continue;

        final Color warpCol = craft.colorAt(0);
        final Color weftCol = craft.colorAt(1);
        final Color overStripe = craft.colorAt(
          2 + ((tileCol + tileRow) % math.max(1, craft.count - 2)),
        );
        final Color subStripe = craft.colorAt(
          3 + ((tileCol + tileRow) % math.max(1, craft.count - 1)),
        );

        switch (variant) {
          case 0:
            // Classic Gingham Check
            final bool inHBand = ly < halfH;
            final bool inVBand = lx < halfW;
            final bool isHStripe =
                cfg.complexity != PatternComplexity.simple &&
                (ly < stripeH || (ly >= halfH && ly < halfH + stripeH));
            final bool isVStripe =
                cfg.complexity != PatternComplexity.simple &&
                (lx < stripeW || (lx >= halfW && lx < halfW + stripeW));
            if (isHStripe && isVStripe) {
              buf.setInner(ir, ic, overStripe, _roleAccent);
            } else if (isHStripe || isVStripe) {
              buf.setInner(
                ir,
                ic,
                craft.count >= 4 ? subStripe : overStripe,
                _roleAccent,
              );
            } else if (inHBand && inVBand) {
              buf.setInner(ir, ic, warpCol, _rolePrimary);
            } else if (inHBand || inVBand) {
              if ((ic + ir).isEven || cfg.complexity == PatternComplexity.intricate) {
                buf.setInner(ir, ic, weftCol, _roleSecondary);
              }
            }
          case 1:
            // Multi-stripe Tartan Plaid
            final bool inMajorH = ly < (th * 0.45).round();
            final bool inMajorV = lx < (tw * 0.45).round();
            final bool accentH = (ly - (th * 0.72).round()).abs() < stripeH;
            final bool accentV = (lx - (tw * 0.72).round()).abs() < stripeW;
            if (accentH && accentV) {
              buf.setInner(ir, ic, craft.accent, _roleAccent);
            } else if (accentH || accentV) {
              buf.setInner(ir, ic, overStripe, _roleAccent);
            } else if (inMajorH && inMajorV) {
              buf.setInner(ir, ic, warpCol, _rolePrimary);
            } else if (inMajorH || inMajorV) {
              buf.setInner(
                ir,
                ic,
                ((ic + ir) % 2 == 0) ? weftCol : subStripe,
                _roleSecondary,
              );
            } else if (cfg.complexity == PatternComplexity.intricate &&
                (lx + ly) % 3 == 0) {
              buf.setInner(ir, ic, subStripe, _roleExtra);
            }
          case 2:
            // Windowpane Check
            final bool onVLine = lx < stripeW;
            final bool onHLine = ly < stripeH;
            final bool subLine =
                cfg.complexity != PatternComplexity.simple &&
                ((lx - halfW).abs() < 1 || (ly - halfH).abs() < 1);
            if (onVLine && onHLine) {
              buf.setInner(ir, ic, overStripe, _roleAccent);
            } else if (onVLine) {
              buf.setInner(ir, ic, warpCol, _rolePrimary);
            } else if (onHLine) {
              buf.setInner(ir, ic, weftCol, _roleSecondary);
            } else if (subLine) {
              buf.setInner(ir, ic, subStripe, _roleExtra);
            }
          default:
            // Twill Tartan
            final bool twill = (lx + ly) % 3 != 0;
            final bool vBand = lx < halfW;
            final bool hBand = ly < halfH;
            if (vBand && hBand) {
              buf.setInner(ir, ic, twill ? warpCol : weftCol, _rolePrimary);
            } else if (vBand || hBand) {
              if (twill) {
                buf.setInner(ir, ic, weftCol, _roleSecondary);
              } else if (cfg.complexity == PatternComplexity.intricate) {
                buf.setInner(ir, ic, subStripe, _roleExtra);
              }
            } else if (lx == halfW || ly == halfH) {
              buf.setInner(ir, ic, overStripe, _roleAccent);
            }
        }
      }
    }
  }

  // ---------------------------------------------------------------------------
  // 3. Mosaic Tile
  // ---------------------------------------------------------------------------

  static void _generateMosaicTile({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required math.Random rng,
  }) {
    final int tw = math.max(5, cfg.tileWidth);
    final int th = math.max(5, cfg.tileHeight);
    final int spacing = cfg.motifSpacing;
    final int strideW = tw + spacing;
    final int strideH = th + spacing;
    final double cx = (tw - 1) * 0.5;
    final double cy = (th - 1) * 0.5;
    final int variant = rng.nextInt(4);
    final int grout = math.max(
      1,
      math.min(math.min(tw, th) ~/ 4, 1 + ((cfg.strokeThickness - 1) ~/ 2)),
    );

    for (int ir = 0; ir < buf.innerRows; ir++) {
      for (int ic = 0; ic < buf.innerCols; ic++) {
        final int tileCol = ic ~/ strideW;
        final int drop = (cfg.halfDropOffset && tileCol.isOdd)
            ? (strideH ~/ 2)
            : 0;
        final int tileRow = (ir + drop) ~/ strideH;
        final int lx = ic % strideW;
        final int ly = (ir + drop) % strideH;
        if (lx >= tw || ly >= th) continue;

        final double dx = (lx - cx).abs();
        final double dy = (ly - cy).abs();
        final double chebyshev = math.max(dx, dy);
        final double manhattan = dx + dy;
        final int tileIdx = tileCol + tileRow;
        final Color frameCol = craft.primary;
        final Color bodyCol = craft.colorAt(1 + (tileIdx % math.max(1, craft.count - 1)));
        final Color centerCol = craft.colorAt(2 + ((tileIdx * 2) % math.max(1, craft.count)));

        final bool isFrame =
            lx < grout ||
            ly < grout ||
            (spacing > 0 && (lx >= tw - grout || ly >= th - grout));
        if (isFrame) {
          buf.setInner(ir, ic, frameCol, _rolePrimary);
          continue;
        }

        switch (variant) {
          case 0:
            // Framed Medallion Tile
            final double ringR = math.max(1.8, math.min(cx, cy) * 0.72);
            if (chebyshev <= grout * 0.85) {
              buf.setInner(ir, ic, centerCol, _roleAccent);
            } else if ((manhattan - ringR).abs() <= grout * 0.65) {
              buf.setInner(ir, ic, bodyCol, _roleSecondary);
            } else if (cfg.complexity == PatternComplexity.intricate &&
                (dx - dy).abs() < 0.7 &&
                chebyshev > 1.2) {
              buf.setInner(ir, ic, frameCol, _rolePrimary);
            }
          case 1:
            // Moroccan Cross-Star Tile
            final double maxR = math.max(2.0, math.min(cx, cy) - grout * 0.5);
            if (dx < grout * 0.75 || dy < grout * 0.75) {
              buf.setInner(ir, ic, centerCol, _roleAccent);
            } else if (chebyshev <= maxR * 0.68 &&
                (chebyshev >= maxR * 0.42 || cfg.complexity != PatternComplexity.simple)) {
              buf.setInner(ir, ic, bodyCol, _roleSecondary);
            }
          case 2:
            // Nested Stepped Square Tile
            final int ring = (chebyshev / math.max(1, grout)).floor();
            if (ring.isEven) {
              buf.setInner(
                ir,
                ic,
                craft.colorAt(1 + ((tileIdx + ring) % math.max(1, craft.count - 1))),
                _roleSecondary,
              );
            } else if (cfg.complexity == PatternComplexity.intricate) {
              buf.setInner(ir, ic, centerCol, _roleAccent);
            }
          default:
            // Diagonal Pinwheel Mosaic
            final bool diag1 = (lx - cx) * (ly - cy) >= 0;
            final Color quadCol = diag1
                ? bodyCol
                : craft.colorAt(3 + (tileIdx % math.max(1, craft.count)));
            if (chebyshev <= 1.1) {
              buf.setInner(ir, ic, centerCol, _roleAccent);
            } else if (cfg.complexity != PatternComplexity.simple ||
                manhattan > math.min(cx, cy) * 0.5) {
              buf.setInner(ir, ic, quadCol, _roleSecondary);
            }
        }
      }
    }
  }

  // ---------------------------------------------------------------------------
  // 4. Polka & Confetti
  // ---------------------------------------------------------------------------

  static void _generatePolkaScatter({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required math.Random rng,
  }) {
    final int tw = math.max(3, cfg.tileWidth);
    final int th = math.max(3, cfg.tileHeight);
    final int spacing = cfg.motifSpacing;
    final int strideW = tw + spacing;
    final int strideH = th + spacing;
    final int halfH = strideH ~/ 2;
    final int minDim = math.min(tw, th);
    final int variant = rng.nextInt(4);
    final double baseRadius = math.max(
      0.8,
      (minDim * (cfg.complexity == PatternComplexity.simple ? 0.22 : 0.30)) +
          (cfg.strokeThickness - 1) * 0.4,
    ).clamp(0.8, minDim * 0.46);

    for (int ir = 0; ir < buf.innerRows; ir++) {
      for (int ic = 0; ic < buf.innerCols; ic++) {
        final int tileCol = ic ~/ strideW;
        final int drop = (cfg.halfDropOffset && tileCol.isOdd) ? halfH : 0;
        final int tileRow = (ir + drop) ~/ strideH;
        final int lx = ic % strideW;
        final int ly = (ir + drop) % strideH;
        if (lx >= tw || ly >= th) continue;

        // Deterministic per-cell jitter for organic confetti scatter
        final double cellHashX = _hash2D(tileCol, tileRow, cfg.seed ^ 0x1357);
        final double cellHashY = _hash2D(tileCol, tileRow, cfg.seed ^ 0x2468);
        final double maxShift = variant == 1 ? math.max(0.0, minDim * 0.18) : 0.0;
        final double cx = (tw - 1) * 0.5 + (cellHashX - 0.5) * 2 * maxShift;
        final double cy = (th - 1) * 0.5 + (cellHashY - 0.5) * 2 * maxShift;
        final double dx = (lx - cx).abs();
        final double dy = (ly - cy).abs();
        final double euclid = math.sqrt(dx * dx + dy * dy);
        final double manh = dx + dy;

        final int colorSeedIdx = (tileCol * 3 + tileRow * 5 + (cellHashX * 7).floor());
        final Color dotColor = craft.colorAt(colorSeedIdx);
        final Color innerCol = craft.colorAt(colorSeedIdx + 1);

        switch (variant) {
          case 0:
            // Classic Euclidean Polka Dots
            if (euclid <= baseRadius) {
              buf.setInner(ir, ic, dotColor, _rolePrimary);
            } else if (cfg.complexity == PatternComplexity.intricate &&
                lx == 0 &&
                ly == 0) {
              buf.setInner(ir, ic, innerCol, _roleAccent);
            }
          case 1:
            // Organic Confetti Scatter
            final double sizeScale = 0.72 + cellHashX * 0.52;
            if (euclid <= baseRadius * sizeScale) {
              buf.setInner(ir, ic, dotColor, _rolePrimary);
            }
          case 2:
            // Diamond / Star Confetti
            if (manh <= baseRadius * 1.15) {
              buf.setInner(
                ir,
                ic,
                (manh <= baseRadius * 0.45 && cfg.complexity != PatternComplexity.simple)
                    ? innerCol
                    : dotColor,
                _rolePrimary,
              );
            }
          default:
            // Ringed Bullseye Dots
            if (euclid <= baseRadius) {
              final bool core = euclid <= baseRadius * 0.44;
              buf.setInner(
                ir,
                ic,
                core ? innerCol : dotColor,
                core ? _roleSecondary : _rolePrimary,
              );
            }
        }
      }
    }
  }

  // ---------------------------------------------------------------------------
  // 5. Hearts & Sampler
  // ---------------------------------------------------------------------------

  static void _generateHeartSampler({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required math.Random rng,
  }) {
    final int tw = math.max(5, cfg.tileWidth);
    final int th = math.max(5, cfg.tileHeight);
    final int spacing = cfg.motifSpacing;
    final int strideW = tw + spacing;
    final int strideH = th + spacing;
    final int halfH = strideH ~/ 2;
    final int variant = rng.nextInt(4);

    // Parametric implicit heart scaled cleanly to any tw x th (5..64)
    final double rx = math.max(1.8, (tw - 1) * 0.46);
    final double ry = math.max(1.8, (th - 1) * 0.44);
    final double cx = (tw - 1) * 0.5;
    final double cy = (th - 1) * 0.54;
    final double wallNorm =
        0.16 + ((cfg.strokeThickness - 1) / math.max(4, math.min(tw, th))) * 0.55;

    for (int ir = 0; ir < buf.innerRows; ir++) {
      for (int ic = 0; ic < buf.innerCols; ic++) {
        final int tileCol = ic ~/ strideW;
        final int drop = (cfg.halfDropOffset && tileCol.isOdd) ? halfH : 0;
        final int tileRow = (ir + drop) ~/ strideH;
        final int lx = ic % strideW;
        final int ly = (ir + drop) % strideH;
        if (lx >= tw || ly >= th) continue;

        final Color heartCol = craft.colorAt(tileCol + tileRow);
        final Color innerCol = craft.colorAt(tileCol + tileRow + 1);
        final Color accentCol = craft.colorAt(tileCol + tileRow + 2);

        if (tw <= 6 || th <= 6) {
          // Crisp pixel-art mini heart for tiny tiles (2..6)
          const List<String> mini = <String>[
            '.X.X.',
            'XXXXX',
            'XXXXX',
            '.XXX.',
            '..X..',
          ];
          final int ox = (tw - 5) ~/ 2;
          final int oy = (th - 5) ~/ 2;
          final int mx = lx - ox;
          final int my = ly - oy;
          if (mx >= 0 && mx < 5 && my >= 0 && my < 5 && mini[my][mx] == 'X') {
            buf.setInner(ir, ic, heartCol, _rolePrimary);
          }
          continue;
        }

        // Standard upward heart equation: (x^2 + y^2 - 1)^3 - x^2 * y^3 <= 0
        // Note: y points upward, so invert row offset.
        final double nx = ((lx - cx) / rx) * 1.24;
        final double ny = ((cy - ly) / ry) * 1.18 + 0.12;
        final double a = nx * nx + ny * ny - 1.0;
        final double f = a * a * a - nx * nx * ny * ny * ny;

        final bool inside = f <= 0.0;
        if (inside) {
          switch (variant) {
            case 0:
              // Classic solid heart (with optional center sparkle in intricate mode)
              if (cfg.complexity == PatternComplexity.intricate &&
                  nx.abs() < 0.22 &&
                  (ny - 0.15).abs() < 0.22) {
                buf.setInner(ir, ic, accentCol, _roleAccent);
              } else {
                buf.setInner(ir, ic, heartCol, _rolePrimary);
              }
            case 1:
              // Outlined heirloom heart
              if (f >= -wallNorm * 2.2) {
                buf.setInner(ir, ic, heartCol, _rolePrimary);
              } else if (cfg.complexity == PatternComplexity.intricate &&
                  nx.abs() < 0.22 &&
                  (ny - 0.12).abs() < 0.22) {
                buf.setInner(ir, ic, innerCol, _roleSecondary);
              }
            case 2:
              // Nested concentric double heart
              final double nx2 = nx * 1.75;
              final double ny2 = (ny - 0.06) * 1.75;
              final double a2 = nx2 * nx2 + ny2 * ny2 - 1.0;
              final double f2 = a2 * a2 * a2 - nx2 * nx2 * ny2 * ny2 * ny2;
              if (f2 <= 0.0) {
                buf.setInner(ir, ic, innerCol, _roleSecondary);
              } else if (f >= -wallNorm * 1.8 ||
                  cfg.complexity != PatternComplexity.simple) {
                buf.setInner(ir, ic, heartCol, _rolePrimary);
              }
            default:
              // Quilt-divided half-and-half sampler heart
              final bool rightSide = lx >= cx;
              buf.setInner(
                ir,
                ic,
                rightSide && cfg.complexity != PatternComplexity.simple
                    ? innerCol
                    : heartCol,
                rightSide ? _roleSecondary : _rolePrimary,
              );
          }
        } else if (cfg.complexity != PatternComplexity.simple &&
            ((lx == 0 && ly == 0) ||
                (cfg.complexity == PatternComplexity.intricate &&
                    (lx - cx).abs() < 0.6 &&
                    ly == 0))) {
          buf.setInner(ir, ic, accentCol, _roleAccent);
        }
      }
    }
  }

  // ---------------------------------------------------------------------------
  // 6. Christmas Tree & Holiday Motifs
  // ---------------------------------------------------------------------------

  static void _generateChristmasTree({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required math.Random rng,
  }) {
    const List<List<String>> smallMasks = <List<String>>[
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

    final int variant = rng.nextInt(5);
    final int tw = math.max(7, cfg.tileWidth);
    final int th = math.max(9, cfg.tileHeight);
    final int spacing = cfg.motifSpacing;
    final int strideW = tw + spacing;
    final int strideH = th + spacing;
    final int halfH = strideH ~/ 2;
    final bool showOrnaments = cfg.complexity != PatternComplexity.simple;
    final bool showSnow = cfg.complexity == PatternComplexity.intricate;
    final bool useSmallMask = tw <= 11 && th <= 12;

    final List<String> treeMask = smallMasks[variant];
    final int maskH = treeMask.length;
    final int maskW = treeMask.first.length;
    final int padX = math.max(0, (tw - maskW) ~/ 2);
    final int padY = math.max(0, (th - maskH) ~/ 2);
    final int strokeW = math.max(1, (cfg.strokeThickness + 1) ~/ 2);

    for (int ir = 0; ir < buf.innerRows; ir++) {
      for (int ic = 0; ic < buf.innerCols; ic++) {
        final int tileCol = ic ~/ strideW;
        final int drop = (cfg.halfDropOffset && tileCol.isOdd) ? halfH : 0;
        final int tileRow = (ir + drop) ~/ strideH;
        final int lx = ic % strideW;
        final int ly = (ir + drop) % strideH;
        if (lx >= tw || ly >= th) continue;

        final Color treeCol = craft.primary;
        final Color trunkCol = craft.secondary;
        final Color starCol = craft.accent;
        final Color ornamentCol = craft.colorAt(
          1 + ((tileCol + tileRow) % math.max(1, craft.count - 1)),
        );

        if (useSmallMask) {
          final int mx = lx - padX;
          final int my = ly - padY;
          if (mx >= 0 && mx < maskW && my >= 0 && my < maskH) {
            final String ch = treeMask[my][mx];
            if (ch == 'S') {
              buf.setInner(ir, ic, starCol, _roleAccent);
            } else if (ch == 'T') {
              buf.setInner(ir, ic, treeCol, _rolePrimary);
            } else if (ch == 'O') {
              buf.setInner(
                ir,
                ic,
                showOrnaments ? ornamentCol : treeCol,
                showOrnaments ? _roleSecondary : _rolePrimary,
              );
            } else if (ch == 'W') {
              buf.setInner(ir, ic, trunkCol, _roleSecondary);
            }
          } else if (showSnow &&
              ((lx + ly * 3 + tileCol + tileRow) % 11 == 0) &&
              _hash2D(lx + tileCol * 7, ly + tileRow * 13, cfg.seed) < 0.35) {
            buf.setInner(ir, ic, starCol, _roleAccent);
          }
          continue;
        }

        // Procedurally scaled holiday motifs for tw/th 12..64
        final double cx = (tw - 1) * 0.5;
        final double nx = (lx - cx) / math.max(1.0, tw * 0.45);
        final double ny = ly / math.max(1.0, th - 1);
        final double ax = nx.abs();

        if (variant == 2) {
          // Scaled Festive Wreath
          final double dy = (ly - (th - 1) * 0.52) / math.max(1.0, th * 0.42);
          final double r = math.sqrt(nx * nx + dy * dy);
          final double thickness = 0.24 + (strokeW - 1) * 0.08;
          if (dy < -0.55 && ax < 0.34) {
            buf.setInner(ir, ic, starCol, _roleAccent);
          } else if ((r - 0.65).abs() <= thickness) {
            final bool isBerry =
                showOrnaments &&
                ((lx + ly * 2) % 7 == 0) &&
                (r - 0.65).abs() <= thickness * 0.5;
            buf.setInner(
              ir,
              ic,
              isBerry ? ornamentCol : treeCol,
              isBerry ? _roleSecondary : _rolePrimary,
            );
          } else if (dy > 0.62 && ax < 0.20) {
            buf.setInner(ir, ic, trunkCol, _roleSecondary);
          }
        } else if (variant == 3) {
          // Scaled Holiday Bell
          if (ny < 0.16 && ax < 0.24) {
            buf.setInner(ir, ic, starCol, _roleAccent);
          } else if (ny >= 0.16 && ny <= 0.85) {
            final double bellT = (ny - 0.16) / 0.69;
            final double width = 0.22 + 0.68 * math.pow(bellT, 1.35);
            if (ax <= width) {
              final bool band =
                  showOrnaments && ((ny - 0.68).abs() < 0.06 * strokeW);
              buf.setInner(
                ir,
                ic,
                band ? ornamentCol : treeCol,
                band ? _roleSecondary : _rolePrimary,
              );
            }
          } else if (ny > 0.85 && ax < 0.18) {
            buf.setInner(ir, ic, starCol, _roleAccent);
          }
        } else if (variant == 4) {
          // Scaled Gift Box with Bow
          if (ny < 0.26) {
            final bool inBow =
                (ny > 0.14 && ax < 0.42) ||
                (ax > 0.10 && ax < 0.44 && (ny - 0.12).abs() < 0.10);
            if (inBow) {
              buf.setInner(ir, ic, starCol, _roleAccent);
            }
          } else if (ny <= 0.94 && ax <= 0.86) {
            final bool ribbon =
                ax < 0.14 * strokeW || (ny - 0.58).abs() < 0.08 * strokeW;
            buf.setInner(
              ir,
              ic,
              ribbon ? starCol : treeCol,
              ribbon ? _roleAccent : _rolePrimary,
            );
          }
        } else {
          // Scaled Tiered Evergreen Tree (variants 0 & 1)
          final double starH = 0.16;
          final double trunkTop = 0.84;
          if (ny <= starH) {
            final double sdy = ((ny / starH) - 0.55).abs();
            if (ax * 1.4 + sdy <= 0.42) {
              buf.setInner(ir, ic, starCol, _roleAccent);
            }
          } else if (ny < trunkTop) {
            final double treeT = (ny - starH) / (trunkTop - starH);
            final int tiers = variant == 1 ? 4 : 3;
            final double tierPhase = (treeT * tiers) % 1.0;
            final double tierBase = (treeT * tiers).floor() / tiers;
            final double maxSpan =
                0.24 + 0.72 * (tierBase + tierPhase * (1.0 / tiers) * 1.35);
            if (ax <= maxSpan.clamp(0.12, 0.96)) {
              final bool isGarland =
                  variant == 1 &&
                  showOrnaments &&
                  (tierPhase > 0.62 && tierPhase < 0.78);
              final bool isOrnament =
                  variant == 0 &&
                  showOrnaments &&
                  ((lx + ly * 3) % 11 == 0) &&
                  ax < maxSpan * 0.75;
              if (isGarland || isOrnament) {
                buf.setInner(ir, ic, ornamentCol, _roleSecondary);
              } else {
                buf.setInner(ir, ic, treeCol, _rolePrimary);
              }
            }
          } else if (ax <= 0.18 * strokeW.clamp(1, 2)) {
            buf.setInner(ir, ic, trunkCol, _roleSecondary);
          }
        }

        if (showSnow &&
            buf.innerRoleAt(ir, ic) == _roleEmpty &&
            ((lx + ly * 3 + tileCol + tileRow) % 13 == 0) &&
            _hash2D(lx + tileCol * 7, ly + tileRow * 13, cfg.seed) < 0.3) {
          buf.setInner(ir, ic, starCol, _roleAccent);
        }
      }
    }
  }

  // ---------------------------------------------------------------------------
  // 7. Sacred Cross
  // ---------------------------------------------------------------------------

  static void _generateSacredCross({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required math.Random rng,
  }) {
    final int variant = rng.nextInt(5);
    final int tw = math.max(5, cfg.tileWidth);
    final int th = math.max(5, cfg.tileHeight);
    final int spacing = cfg.motifSpacing;
    final int strideW = tw + spacing;
    final int strideH = th + spacing;
    final int halfH = strideH ~/ 2;
    final bool showJewel = cfg.complexity != PatternComplexity.simple;
    final bool showRays = cfg.complexity == PatternComplexity.intricate;
    final int beamHalf = math.max(0, (cfg.strokeThickness - 1) ~/ 2);

    for (int ir = 0; ir < buf.innerRows; ir++) {
      for (int ic = 0; ic < buf.innerCols; ic++) {
        final int tileCol = ic ~/ strideW;
        final int drop = (cfg.halfDropOffset && tileCol.isOdd) ? halfH : 0;
        final int tileRow = (ir + drop) ~/ strideH;
        final int lx = ic % strideW;
        final int ly = (ir + drop) % strideH;
        if (lx >= tw || ly >= th) continue;

        final Color beamColor = craft.colorAt(
          (tileCol + tileRow) % math.max(1, craft.count),
        );
        final Color jewelColor = craft.colorAt(tileCol + tileRow + 1);
        final Color rayColor = craft.colorAt(tileCol + tileRow + 2);

        final int cx = tw ~/ 2;
        final int crossBarY = variant == 2 ? th ~/ 2 : math.max(1, (th * 0.34).round());
        final int dx = (lx - cx).abs();
        final int dy = (ly - crossBarY).abs();
        final int armW = math.max(1, (tw * 0.36).round());
        final int stemTop = 1;
        final int stemBottom = th - 2;
        final int halfBeam = math.min(math.max(0, tw ~/ 6), beamHalf);

        final bool onVBeam =
            dx <= halfBeam && ly >= stemTop && ly <= stemBottom;
        final bool onHBeam =
            dy <= halfBeam && (lx - cx).abs() <= armW;
        final bool onBase =
            variant == 0 &&
            ly == stemBottom &&
            dx <= math.max(1, armW ~/ 2);
        final bool onCelticRing =
            variant == 1 &&
            ((math.sqrt(dx * dx + dy * dy) - math.max(2.0, armW * 0.65)).abs() <=
                0.75);
        final bool onJerusalemMini =
            variant == 2 &&
            dx >= halfBeam + 2 &&
            dx <= armW &&
            dy >= halfBeam + 2 &&
            dy <= armW &&
            ((dx - (armW + halfBeam + 2) ~/ 2).abs() == 0 ||
                (dy - (armW + halfBeam + 2) ~/ 2).abs() == 0);
        final bool onBudTips =
            variant == 3 &&
            ((ly == stemTop && dx <= halfBeam + 1) ||
                (ly == stemBottom && dx <= halfBeam + 1) ||
                (dx == armW && dy <= halfBeam + 1));
        final bool onSteeple =
            variant == 4 &&
            ly >= crossBarY + 2 &&
            dx <= ((ly - crossBarY) * armW ~/ math.max(1, stemBottom - crossBarY));

        if (dx <= math.min(1, halfBeam) && dy <= math.min(1, halfBeam) && showJewel) {
          buf.setInner(ir, ic, jewelColor, _roleAccent);
        } else if (onVBeam ||
            onHBeam ||
            onBase ||
            onCelticRing ||
            onJerusalemMini ||
            onBudTips ||
            onSteeple) {
          buf.setInner(ir, ic, beamColor, _rolePrimary);
        } else if (showRays &&
            ((lx == 0 && ly == 0) ||
                (lx == tw - 1 && ly == 0) ||
                (lx == 0 && ly == th - 1) ||
                (lx == tw - 1 && ly == th - 1))) {
          buf.setInner(ir, ic, rayColor, _roleAccent);
        }
      }
    }
  }

  // ---------------------------------------------------------------------------
  // 8. Stained Glass
  // ---------------------------------------------------------------------------

  static void _generateStainedGlass({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required math.Random rng,
  }) {
    final int tw = math.max(5, cfg.tileWidth);
    final int th = math.max(6, cfg.tileHeight);
    final int spacing = cfg.motifSpacing;
    final int strideW = tw + spacing;
    final int strideH = th + spacing;
    final int halfH = strideH ~/ 2;
    final double hx = tw * 0.5;
    final double hy = th * 0.5;
    final int variant = rng.nextInt(5);
    final int leadBoxes = math.max(
      1,
      math.min(math.min(tw, th) ~/ 4, 1 + ((cfg.strokeThickness - 1) ~/ 2)),
    );
    final double leadTol = 0.11 + (leadBoxes - 1) * 0.08;

    for (int ir = 0; ir < buf.innerRows; ir++) {
      for (int ic = 0; ic < buf.innerCols; ic++) {
        final int tileCol = ic ~/ strideW;
        final int drop = (cfg.halfDropOffset && tileCol.isOdd) ? halfH : 0;
        final int tileRow = (ir + drop) ~/ strideH;
        final int lx = ic % strideW;
        final int ly = (ir + drop) % strideH;
        if (lx >= tw || ly >= th) continue;

        final double dx = (lx + 0.5 - hx) / math.max(1.0, hx);
        final double dy = (ly + 0.5 - hy) / math.max(1.0, hy);
        final double dist = math.sqrt(dx * dx + dy * dy);
        final double manhattan = dx.abs() + dy.abs();

        final bool isOuterFrame =
            lx < leadBoxes ||
            ly < leadBoxes ||
            lx >= tw - leadBoxes ||
            ly >= th - leadBoxes;
        final bool onCenterX = (lx - tw ~/ 2).abs() < leadBoxes;
        final bool onCenterY = (ly - th ~/ 2).abs() < leadBoxes;

        final bool isVariantLead = switch (variant) {
          0 =>
            (cfg.complexity != PatternComplexity.simple &&
                    (onCenterX || onCenterY)) ||
                (cfg.complexity == PatternComplexity.intricate &&
                    (dist - 0.58).abs() < leadTol),
          1 =>
            onCenterX ||
                (ly < th ~/ 2 &&
                    (dx.abs() + (dy + 0.35).abs() - 0.85).abs() < leadTol),
          2 => (manhattan - 0.85).abs() < leadTol || (onCenterX && onCenterY),
          3 =>
            ((dx.abs() - 0.4).abs() < leadTol && dy.abs() < 0.55) ||
                ((dy.abs() - 0.4).abs() < leadTol && dx.abs() < 0.55),
          _ =>
            (dx.abs() - dy.abs()).abs() < leadTol ||
                (cfg.complexity != PatternComplexity.simple && onCenterY),
        };

        if (isOuterFrame || isVariantLead) {
          buf.setInner(ir, ic, craft.primary, _rolePrimary);
          continue;
        }

        if (dist < 0.34) {
          buf.setInner(ir, ic, craft.accent, _roleAccent);
        } else {
          final int sector = switch (variant) {
            1 => (lx < hx ? 0 : 1) + (ly < hy ? 0 : 2),
            2 => manhattan < 0.85 ? 0 : 1,
            3 => (dx.abs() < 0.45 && dy.abs() < 0.45) ? 2 : (lx < hx ? 0 : 1),
            4 => (dx * dy >= 0 ? 0 : 1) + (ly < hy ? 0 : 1),
            _ => (lx < hx ? 0 : 1) + (ly < hy ? 0 : 2),
          };
          final int fgSpan = math.max(1, craft.count - 1);
          final Color paneColor = craft.count == 1
              ? craft.primary
              : craft.colorAt(
                  1 + ((tileCol + tileRow + variant + sector) % fgSpan),
                );
          buf.setInner(ir, ic, paneColor, _roleSecondary);
        }
      }
    }
  }

  // ---------------------------------------------------------------------------
  // 9. Nordic Star (8-Point Selbu / Nordic Stars & Diamond Trellises)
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
    final int spacing = cfg.motifSpacing;
    final int strideW = tw + spacing;
    final int strideH = th + spacing;
    final double midR = (h - 1) * 0.5;
    final double midC = (w - 1) * 0.5;
    final double hx = math.max(1.0, tw * 0.5);
    final double hy = math.max(1.0, th * 0.5);
    final int minTile = math.min(tw, th);
    final int variant = rng.nextInt(4);
    final double strokeBoost = (cfg.strokeThickness - 1) * 0.055;
    final bool showTrellis =
        cfg.complexity == PatternComplexity.intricate ||
        (variant == 2 && cfg.complexity != PatternComplexity.simple);
    final bool showCornerCrosses =
        cfg.complexity != PatternComplexity.simple && minTile >= 7;

    for (int r = 0; r < h; r++) {
      for (int c = 0; c < w; c++) {
        final double dcGlobal = c - midC;
        final int tileCol = (dcGlobal / strideW + 1e-6).round();
        final double localC = dcGlobal - tileCol * strideW;

        final double rowShift = (cfg.halfDropOffset && tileCol.abs().isOdd)
            ? (strideH * 0.5)
            : 0.0;
        final double drGlobal = (r - midR) - rowShift;
        final int tileRow = (drGlobal / strideH + 1e-6).round();
        final double localR = drGlobal - tileRow * strideH;

        final double ax = localC.abs();
        final double ay = localR.abs();
        if (ax > hx + 0.5 || ay > hy + 0.5) continue;

        final Color starPrimary = craft.colorAt((tileCol + tileRow).isEven ? 0 : (craft.count > 3 ? 3 : 0));
        final Color starSecondary = craft.colorAt(1 + ((tileCol + tileRow).abs() % math.max(1, craft.count - 1)));
        final Color starAccent = craft.colorAt(2 + ((tileCol * 2 + tileRow).abs() % math.max(1, craft.count)));

        if (minTile <= 4) {
          final double manhBoxes = ax + ay;
          if (ax < 0.6 && ay < 0.6) {
            buf.setInner(r, c, starAccent, _roleAccent);
          } else if (manhBoxes <= math.max(1.1, minTile * 0.45 + strokeBoost * 3)) {
            buf.setInner(r, c, starPrimary, _rolePrimary);
          } else if (cfg.complexity == PatternComplexity.intricate &&
              (ax - hx).abs() < 0.6 &&
              (ay - hy).abs() < 0.6) {
            buf.setInner(r, c, starSecondary, _roleSecondary);
          }
          continue;
        }

        final double nx = ax / hx;
        final double ny = ay / hy;
        final double u = math.min(nx, ny);
        final double v = math.max(nx, ny);
        final double diagDiff = (nx - ny).abs();
        final double manhNorm = nx + ny;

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
            craft.count >= 2 ? starSecondary : starPrimary,
            _roleSecondary,
          );
          continue;
        }
        if (cfg.complexity == PatternComplexity.intricate &&
            cornerDist < 0.45 &&
            craft.count >= 3) {
          buf.setInner(r, c, starAccent, _roleAccent);
          continue;
        }

        if (showTrellis && minTile >= 9) {
          final double trellisDiff = (manhNorm - 0.98).abs();
          if (trellisDiff <= 0.10 + strokeBoost * 0.5) {
            final bool dotted = variant == 2;
            final bool keep =
                !dotted || ((localC.round() + localR.round()).isEven);
            if (keep) {
              buf.setInner(
                r,
                c,
                variant == 2 ? starPrimary : starSecondary,
                variant == 2 ? _rolePrimary : _roleSecondary,
              );
              continue;
            }
          }
        }

        if (minTile <= 8) {
          if (ax < 0.6 && ay < 0.6) {
            if (variant != 0 || craft.count >= 3) {
              buf.setInner(r, c, starAccent, _roleAccent);
            }
          } else if (u < (0.21 + strokeBoost).clamp(0.21, 0.48) && v <= 0.85) {
            buf.setInner(
              r,
              c,
              variant == 1 && craft.count >= 2 ? starSecondary : starPrimary,
              variant == 1 ? _roleSecondary : _rolePrimary,
            );
          } else if (diagDiff <= (0.24 + strokeBoost).clamp(0.24, 0.50) &&
              v >= 0.28 &&
              v <= 0.80 &&
              u >= 0.20) {
            buf.setInner(r, c, starPrimary, _rolePrimary);
          }
          continue;
        }

        final double maxArm = showTrellis ? 0.76 : 0.90;
        final double minAxisGap = math.max(0.5, (minTile >= 14 ? 1.45 : 0.95) - strokeBoost * 2.0);
        final double diagExtent = showTrellis ? 0.44 : maxArm * 0.88;

        final double coreRadius = minTile >= 16 ? 2.2 : 1.2;
        if (ax + ay <= coreRadius) {
          if (ax < 0.6 && ay < 0.6) {
            if (variant != 0 || cfg.complexity == PatternComplexity.intricate) {
              buf.setInner(r, c, starAccent, _roleAccent);
            }
          } else if ((ax + ay - coreRadius).abs() <= 0.65 && variant != 1) {
            buf.setInner(r, c, starPrimary, _rolePrimary);
          }
          continue;
        }

        if (math.min(ax, ay) >= minAxisGap &&
            v <= diagExtent &&
            (!showTrellis || manhNorm <= 0.84)) {
          final double tDiag = ((v - 0.14) / math.max(0.1, diagExtent - 0.14))
              .clamp(0.0, 1.0);
          final double petalProfile =
              (variant == 3
                  ? 0.22 * (1.0 - tDiag * 0.65)
                  : 0.14 + 0.26 * math.sin(tDiag * math.pi)) +
              strokeBoost;
          if (diagDiff <= petalProfile) {
            final bool insideHollow =
                cfg.strokeThickness == 1 &&
                ((variant == 0 &&
                        diagDiff < petalProfile * 0.34 &&
                        tDiag > 0.22 &&
                        tDiag < 0.76 &&
                        minTile >= 13) ||
                    (variant == 1 &&
                        diagDiff < petalProfile * 0.45 &&
                        tDiag > 0.20 &&
                        tDiag < 0.78 &&
                        ((localC.round() + localR.round()).isOdd)));
            if (!insideHollow) {
              buf.setInner(r, c, starPrimary, _rolePrimary);
            } else if (variant == 1 &&
                cfg.complexity == PatternComplexity.intricate &&
                craft.count >= 3 &&
                tDiag > 0.35 &&
                tDiag < 0.60 &&
                diagDiff < 0.08) {
              buf.setInner(r, c, starAccent, _roleAccent);
            }
            continue;
          }
        }

        if (u <= (0.30 + strokeBoost).clamp(0.30, 0.55) &&
            v <= maxArm &&
            (!showTrellis || manhNorm <= 0.84)) {
          final double tCard = v / maxArm;
          if (variant == 1) {
            final Color sprigColor =
                craft.count >= 2 ? starSecondary : starPrimary;
            final double sprigSpan = 0.27 * (1.0 - tCard * 0.72) + strokeBoost;
            final bool onSpine = math.min(ax, ay) < 0.6 + strokeBoost * 2.0;
            final bool onFeather =
                u <= sprigSpan && ((maxBox(ax, ay) + minBox(ax, ay)) % 2 == 0);
            if (onSpine || onFeather) {
              buf.setInner(r, c, sprigColor, _roleSecondary);
            }
          } else {
            final double cardHalfW =
                0.24 * math.sin(tCard * math.pi).clamp(0.18, 1.0) + strokeBoost;
            if (u <= cardHalfW) {
              final bool slit =
                  cfg.strokeThickness == 1 &&
                  math.min(ax, ay) < 0.6 &&
                  tCard > 0.22 &&
                  tCard < 0.74 &&
                  minTile >= 13;
              if (!slit) {
                buf.setInner(r, c, starPrimary, _rolePrimary);
              } else if (cfg.complexity == PatternComplexity.intricate &&
                  craft.count >= 3 &&
                  (tCard - 0.48).abs() < 0.08) {
                buf.setInner(r, c, starAccent, _roleAccent);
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
  // 10. Mandala Medallion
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

    final double avgTile = (cfg.tileWidth + cfg.tileHeight) * 0.5;
    // Continuous ring frequency across the entire 2..64 slider range
    final double bandStep = math.max(1.2, avgTile * 0.22);
    final double ringThickness =
        (1.0 + (cfg.strokeThickness - 1) * 0.45).clamp(1.0, bandStep * 0.9);
    final double aspectBias = cfg.linkTileDimensions
        ? 1.0
        : (cfg.tileWidth / cfg.tileHeight).clamp(0.55, 1.85);
    final int variant = rng.nextInt(4);

    final bool hasInnerFrame =
        math.min(w, h) >= 12 && cfg.complexity != PatternComplexity.simple;
    final double frameMargin = hasInnerFrame ? 2.0 : 0.0;
    final double maxDiamondR = math.max(
      2.0,
      math.min(hx - frameMargin, hy - frameMargin) * 0.94,
    );

    if (hasInnerFrame) {
      final int chamfer = math.max(2, math.min(w, h) ~/ 7);
      final int frameW = math.max(1, (cfg.strokeThickness + 1) ~/ 3);
      for (int r = 0; r < h; r++) {
        for (int c = 0; c < w; c++) {
          final int dr = math.min(r, h - 1 - r);
          final int dc = math.min(c, w - 1 - c);
          final bool onChamfer =
              ((dr + dc - chamfer).abs() < frameW) &&
              dr < chamfer + frameW &&
              dc < chamfer + frameW;
          final bool onEdge =
              ((dr < frameW && dc >= chamfer) || (dc < frameW && dr >= chamfer));
          if (onEdge || onChamfer) {
            buf.setInner(r, c, craft.primary, _rolePrimary);
          } else if (cfg.complexity == PatternComplexity.intricate &&
              ((dr == frameW && dc >= chamfer) ||
                  (dc == frameW && dr >= chamfer) ||
                  (dr + dc == chamfer + frameW &&
                      dr <= chamfer &&
                      dc <= chamfer))) {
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

    for (int r = 0; r < h; r++) {
      for (int c = 0; c < w; c++) {
        final double dx = (c - cx).abs();
        final double dy = (r - cy).abs();
        final double m = dx / aspectBias + dy;
        final double euclid = math.sqrt((dx / aspectBias) * (dx / aspectBias) + dy * dy);
        final double metric = variant == 2 ? euclid : m;

        if (metric <= maxDiamondR) {
          if (metric <= 0.85) {
            buf.setInner(r, c, craft.accent, _roleAccent);
            continue;
          }
          if (metric <= 1.85 && variant != 0) {
            if (dx < 0.6 || dy < 0.6) {
              buf.setInner(r, c, craft.primary, _rolePrimary);
            }
            continue;
          }

          if (variant == 1 && metric >= maxDiamondR * 0.68) {
            final double serration = ((dx - dy).abs() % math.max(2.0, bandStep * 0.9));
            final double limit = maxDiamondR - serration * 0.85;
            if (metric <= limit) {
              buf.setInner(r, c, craft.primary, _rolePrimary);
            }
            continue;
          }

          final int ringIdx = (metric / bandStep).floor();
          if (variant == 2 || variant == 3) {
            final double phase = metric % (bandStep + 1.0);
            if (phase < ringThickness) {
              final Color col = craft.colorAt(ringIdx);
              buf.setInner(r, c, col, (ringIdx % 3) + 1);
            } else if (variant == 3 &&
                cfg.complexity != PatternComplexity.simple &&
                (dx < 0.6 || dy < 0.6 || (dx - dy).abs() < 0.7)) {
              buf.setInner(r, c, craft.accent, _roleAccent);
            }
          } else {
            final int cycleLen = craft.count + 1;
            final int slot = ringIdx % cycleLen;
            final bool leaveGap =
                slot == craft.count ||
                (cfg.complexity == PatternComplexity.simple && ringIdx.isOdd);
            if (!leaveGap) {
              final Color col = craft.colorAt(slot);
              buf.setInner(r, c, col, (slot % 3) + 1);
            }
          }
        } else {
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
              final Color bracketCol = craft.colorAt(cDist);
              buf.setInner(r, c, bracketCol, _roleSecondary);
            }
          } else if (cfg.complexity != PatternComplexity.simple &&
              ((dx < 0.6 && (dy - maxDiamondR - 1.2).abs() < 1.1) ||
                  (dy < 0.6 && (dx - maxDiamondR - 1.2).abs() < 1.1))) {
            buf.setInner(r, c, craft.accent, _roleAccent);
          }

          if (cfg.complexity == PatternComplexity.intricate &&
              metric > maxDiamondR + 3.0) {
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
  // 11. Kilim & Folk Runner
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

    final int unitPeriod = math.max(4, majorTile);
    final double majorMid = (majorLen - 1) * 0.5;
    final double minorMid = (minorLen - 1) * 0.5;
    final double halfMinor = math.max(1.5, minorLen * 0.5);
    final double lateralReach = cfg.linkTileDimensions
        ? math.max(2.5, halfMinor * 0.84)
        : math.min(halfMinor - 0.3, math.max(2.5, minorTile * 0.55));
    final int grammar = rng.nextInt(4);
    final double strokeExt = (cfg.strokeThickness - 1) * 0.45;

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

      final double halfPhase = duGlobal - unitPeriod * 0.5;
      final int halfIdx = (halfPhase / unitPeriod + 1e-6).round();
      final double hu = (halfPhase - halfIdx * unitPeriod).abs();

      for (int v = 0; v < minorLen; v++) {
        final double pv = v - minorMid;
        final double av = pv.abs();
        final Color unitPrimary = craft.colorAt(
          (unitIdx.abs() % 2 == 0) ? 0 : (craft.count > 3 ? 3 : 0),
        );
        final Color unitSecondary = craft.colorAt(
          1 + (unitIdx.abs() % math.max(1, craft.count - 1)),
        );
        final Color unitAccent = craft.colorAt(
          2 + (unitIdx.abs() % math.max(1, craft.count)),
        );

        switch (grammar) {
          case 0:
            final double dR = math.min(
              unitPeriod * 0.40,
              math.max(2.2, lateralReach * 0.72),
            );
            final double manh = ap + av;

            if (manh <= dR + 0.4 + strokeExt && manh >= dR - 0.85 - strokeExt) {
              plot(u, v, unitPrimary, _rolePrimary);
            } else if (manh <= dR * 0.58 + strokeExt * 0.5 &&
                manh >= dR * 0.36 - strokeExt * 0.5 &&
                dR >= 3.2) {
              plot(u, v, unitSecondary, _roleSecondary);
            } else if (manh <= 1.25 && manh >= 0.65) {
              if (ap < 0.6 || av < 0.6) {
                plot(u, v, unitAccent, _roleAccent);
              }
            } else if (cfg.complexity != PatternComplexity.simple &&
                halfMinor >= 4.5 &&
                ap >= dR * 0.45 &&
                ap <= dR * 0.92 &&
                av >= dR * 0.42 &&
                av <= lateralReach * 0.92) {
              final bool stem = (ap - dR * 0.65).abs() < 0.6 + strokeExt * 0.4;
              final bool hookTip = av >= lateralReach * 0.72 && ap <= dR * 0.65;
              final bool innerCurl =
                  (av - lateralReach * 0.72).abs() < 0.6 &&
                  (ap - dR * 0.45).abs() < 0.6;
              if (stem || hookTip || innerCurl) {
                plot(u, v, unitPrimary, _rolePrimary);
              }
            }

            if (cfg.complexity != PatternComplexity.simple &&
                halfMinor >= 5.0) {
              final double starCenterV = halfMinor * 0.72;
              final double distPocket = hu + (av - starCenterV).abs();
              if (distPocket <= 1.5 &&
                  (hu < 0.6 || (av - starCenterV).abs() < 0.6)) {
                plot(
                  u,
                  v,
                  distPocket > 0.7 ? unitAccent : unitSecondary,
                  _roleAccent,
                );
              }
            }

          case 1:
            final int stepPeriod = math.max(3, unitPeriod ~/ 3);
            if (av < 0.6 + strokeExt * 0.5) {
              plot(u, v, craft.primary, _rolePrimary);
              continue;
            }
            if (cfg.complexity != PatternComplexity.simple &&
                av <= 1.25 &&
                hu <= 1.1) {
              plot(u, v, craft.primary, _rolePrimary);
              continue;
            }
            final double diagPhase =
                ((duGlobal - av * 0.9) % stepPeriod + stepPeriod) % stepPeriod;
            final int bandId = ((duGlobal - av * 0.9) / stepPeriod).floor();
            if (av >= 1.2 &&
                av <= halfMinor * 0.68 &&
                diagPhase <
                    math.max(1.2, stepPeriod * 0.56 + strokeExt * 0.5)) {
              final Color featherCol = craft.colorAt(bandId.abs());
              plot(u, v, featherCol, (bandId.abs() % 3) + 1);
            } else if (cfg.complexity != PatternComplexity.simple &&
                halfMinor >= 5.0 &&
                av > halfMinor * 0.68) {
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
            final double trellisR = math.min(
              unitPeriod * 0.46,
              halfMinor * 0.85,
            );
            final double manh = ap + av;
            final bool onTrellis = (manh - trellisR).abs() <= 1.0 + strokeExt;
            final bool inDiamond = manh < trellisR - 1.5 - strokeExt;
            if (onTrellis) {
              plot(u, v, unitPrimary, _rolePrimary);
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
                  manh <= trellisR * 0.45 ? unitSecondary : unitPrimary,
                  _roleSecondary,
                );
              }
            } else if (cfg.complexity != PatternComplexity.simple &&
                av > halfMinor * 0.52) {
              final double sideDist = (halfMinor - av) + hu;
              if (sideDist <= halfMinor * 0.44 &&
                  ((sideDist.round()).isEven || sideDist < 1.2)) {
                plot(u, v, unitSecondary, _roleSecondary);
              }
            }

          default:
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
              plot(u, v, unitAccent, _roleAccent);
            } else if (minN < 0.22 + strokeExt * 0.1 && maxN <= 0.96) {
              plot(u, v, unitSecondary, _roleSecondary);
            } else if (diagDiff <= 0.24 + strokeExt * 0.1 &&
                maxN >= 0.22 &&
                maxN <= 0.88 &&
                minN >= 0.16) {
              final bool hatch =
                  cfg.complexity == PatternComplexity.intricate &&
                  cfg.strokeThickness == 1 &&
                  ((ap.round() + av.round()).isOdd);
              if (!hatch) {
                plot(u, v, unitPrimary, _rolePrimary);
              }
            } else if (cfg.complexity != PatternComplexity.simple &&
                halfMinor >= 4.5 &&
                hu + (av - halfMinor * 0.72).abs() <= 1.25 &&
                (hu < 0.6 || (av - halfMinor * 0.72).abs() < 0.6)) {
              plot(u, v, unitSecondary, _roleAccent);
            }
        }
      }
    }
  }

  // ---------------------------------------------------------------------------
  // 12. Chevron & Zigzag
  // ---------------------------------------------------------------------------

  static void _generateBandedTapestry({
    required _StitchBuffer buf,
    required RandomPatternConfig cfg,
    required _CraftPalette craft,
    required math.Random rng,
  }) {
    final int h = buf.innerRows;
    final int w = buf.innerCols;
    final int tw = math.max(3, cfg.tileWidth);
    final int th = math.max(3, cfg.tileHeight);
    final int variant = rng.nextInt(4);
    final int bandThickness = math.max(1, (cfg.strokeThickness + 1) ~/ 2);
    final int bandGap = cfg.motifSpacing > 0 ? math.min(3, cfg.motifSpacing) : 0;

    if (variant == 1 || h < 10) {
      // Continuous all-over Herringbone / Chevron Zigzag weave
      final int halfPeriod = math.max(2, tw ~/ 2);
      final int rowPeriod = math.max(3, th + bandGap);
      for (int r = 0; r < h; r++) {
        final int bandIdx = r ~/ rowPeriod;
        final int ly = r % rowPeriod;
        if (ly >= th) continue;
        for (int c = 0; c < w; c++) {
          final int wave = _triWave(c, halfPeriod);
          final int shifted = (ly + wave) % rowPeriod;
          final int stripeIdx = shifted ~/ math.max(1, bandThickness);
          if (shifted < th) {
            final bool show =
                cfg.complexity != PatternComplexity.simple || stripeIdx.isEven;
            if (show) {
              buf.setInner(
                r,
                c,
                craft.colorAt(bandIdx + stripeIdx),
                (stripeIdx % 3) + 1,
              );
            }
          }
        }
      }
      return;
    }

    // Classic Banded Tapestry: Top & Bottom Chevron Waves + Central Zigzag / Hero Frieze
    final int bandH = (h * (0.18 + (th / 64.0) * 0.16))
        .round()
        .clamp(3, math.max(3, h ~/ 3));
    final int dividerOffset = (h >= 14 ? 1 : 0) + bandGap;
    final int centerTop = bandH + dividerOffset;
    final int centerBottom = h - 1 - bandH - dividerOffset;

    _drawChevronEdgeBand(
      buf: buf,
      topRow: 0,
      bottomRow: bandH - 1,
      tw: tw,
      bandThickness: bandThickness,
      style: variant % 2,
      complexity: cfg.complexity,
      craft: craft,
      flipped: false,
    );

    _drawChevronEdgeBand(
      buf: buf,
      topRow: h - bandH,
      bottomRow: h - 1,
      tw: tw,
      bandThickness: bandThickness,
      style: variant % 2,
      complexity: cfg.complexity,
      craft: craft,
      flipped: true,
    );

    if (dividerOffset > 0 && cfg.complexity != PatternComplexity.simple) {
      for (int c = 0; c < w; c++) {
        if (c.isEven || cfg.complexity == PatternComplexity.intricate) {
          final Color divCol = craft.colorAt(c.isEven ? 0 : 1);
          buf.setInner(bandH, c, divCol, _roleExtra);
          buf.setInner(h - 1 - bandH, c, divCol, _roleExtra);
        }
      }
    }

    if (centerBottom >= centerTop) {
      _drawChevronHeroBand(
        buf: buf,
        topRow: centerTop,
        bottomRow: centerBottom,
        tw: tw,
        bandThickness: bandThickness,
        heroStyle: variant,
        complexity: cfg.complexity,
        craft: craft,
      );
    }
  }

  static void _drawChevronEdgeBand({
    required _StitchBuffer buf,
    required int topRow,
    required int bottomRow,
    required int tw,
    required int bandThickness,
    required int style,
    required PatternComplexity complexity,
    required _CraftPalette craft,
    required bool flipped,
  }) {
    final int w = buf.innerCols;
    final int bandH = bottomRow - topRow + 1;
    final double midC = (w - 1) * 0.5;
    final double midR = (bandH - 1) * 0.5;
    final int waveAmp = math.max(1, bandH - 1);
    final int halfWaveCols = math.max(2, tw ~/ 2);

    for (int rLocal = 0; rLocal < bandH; rLocal++) {
      final int r = flipped ? (bottomRow - rLocal) : (topRow + rLocal);
      for (int c = 0; c < w; c++) {
        final int symC = ((c - midC).abs() + 0.5).floor();
        final int scaledX = (symC * waveAmp) ~/ math.max(1, halfWaveCols);
        final int wv = _triWave(scaledX, waveAmp);
        if ((rLocal - wv).abs() < bandThickness) {
          buf.setInner(r, c, craft.primary, _rolePrimary);
        } else if (style == 0 &&
            bandH >= 4 &&
            (rLocal - (bandH - 1 - wv)).abs() < bandThickness) {
          buf.setInner(r, c, craft.secondary, _roleSecondary);
        } else if (complexity == PatternComplexity.intricate &&
            (rLocal - midR).abs() < 0.6 &&
            scaledX % (waveAmp * 2) == waveAmp) {
          buf.setInner(r, c, craft.accent, _roleAccent);
        }
      }
    }
  }

  static void _drawChevronHeroBand({
    required _StitchBuffer buf,
    required int topRow,
    required int bottomRow,
    required int tw,
    required int bandThickness,
    required int heroStyle,
    required PatternComplexity complexity,
    required _CraftPalette craft,
  }) {
    final int bandH = bottomRow - topRow + 1;
    final int w = buf.innerCols;
    final double midR = (bandH - 1) * 0.5;
    final double midC = (w - 1) * 0.5;

    if (heroStyle == 3) {
      // Nested chevron frieze across center
      final int halfPeriod = math.max(2, tw ~/ 2);
      final int step = math.max(2, bandThickness + 1);
      for (int rLocal = 0; rLocal < bandH; rLocal++) {
        final int r = topRow + rLocal;
        for (int c = 0; c < w; c++) {
          final int wv = _triWave(c, halfPeriod);
          final int bandVal = (rLocal + wv) ~/ step;
          final int inBand = (rLocal + wv) % step;
          if (inBand < bandThickness &&
              (complexity != PatternComplexity.simple || bandVal.isEven)) {
            buf.setInner(r, c, craft.colorAt(bandVal), (bandVal % 3) + 1);
          }
        }
      }
      return;
    }

    final int cellSpan = math.max(5, tw);
    final double medR = math.max(2.0, math.min(bandH * 0.46, cellSpan * 0.44));

    for (int rLocal = 0; rLocal < bandH; rLocal++) {
      final int r = topRow + rLocal;
      final double dy = (rLocal - midR).abs();
      for (int c = 0; c < w; c++) {
        final double dcGlobal = c - midC;
        final int tileCol = (dcGlobal / cellSpan + 1e-6).round();
        final double dx = (dcGlobal - tileCol * cellSpan).abs();
        final double manh = dx + dy;

        if (heroStyle == 0) {
          final double serration = ((dx - dy).abs() % 3.0) * 0.7;
          if (manh <= 1.2 && (dx < 0.6 || dy < 0.6)) {
            buf.setInner(r, c, craft.accent, _roleAccent);
          } else if (manh <= medR * 0.48) {
            buf.setInner(r, c, craft.colorAt(1 + tileCol.abs()), _roleSecondary);
          } else if (manh <= medR * 0.72) {
            buf.setInner(r, c, craft.accent, _roleAccent);
          } else if (manh <= medR - serration) {
            buf.setInner(r, c, craft.primary, _rolePrimary);
          }
        } else {
          final double nx = dx / medR;
          final double ny = dy / medR;
          final double u = math.min(nx, ny);
          final double v = math.max(nx, ny);
          final double diagD = (nx - ny).abs();
          if (dx < 0.6 && dy < 0.6) {
            buf.setInner(r, c, craft.accent, _roleAccent);
          } else if (u < 0.22 && v <= 0.95) {
            buf.setInner(r, c, craft.colorAt(1 + tileCol.abs()), _roleSecondary);
          } else if (diagD < 0.24 && v >= 0.20 && v <= 0.85 && u >= 0.16) {
            buf.setInner(r, c, craft.primary, _rolePrimary);
          }
        }
      }
    }
  }

  // ---------------------------------------------------------------------------
  // 13. Floral & Botanical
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
    final int spacing = cfg.motifSpacing;
    final int strideW = tw + spacing;
    final int strideH = th + spacing;
    final double midR = (h - 1) * 0.5;
    final double midC = (w - 1) * 0.5;
    final int minTile = math.min(tw, th);
    final double maxR = math.max(1.5, minTile * 0.46);
    final int grammar = rng.nextInt(3);
    final double strokeBoost = (cfg.strokeThickness - 1) * 0.35;

    for (int r = 0; r < h; r++) {
      for (int c = 0; c < w; c++) {
        final double dcGlobal = c - midC;
        final int tileCol = (dcGlobal / strideW + 1e-6).round();
        final double localC = dcGlobal - tileCol * strideW;

        final double rowShift = (cfg.halfDropOffset && tileCol.abs().isOdd)
            ? (strideH * 0.5)
            : 0.0;
        final double drGlobal = (r - midR) - rowShift;
        final int tileRow = (drGlobal / strideH + 1e-6).round();
        final double localR = drGlobal - tileRow * strideH;

        final double ax = localC.abs();
        final double ay = localR.abs();
        if (ax > tw * 0.5 + 0.5 || ay > th * 0.5 + 0.5) continue;

        final Color petalCol = craft.colorAt((tileCol + tileRow).isEven ? 0 : (craft.count > 3 ? 3 : 0));
        final Color leafCol = craft.colorAt(1 + ((tileCol + tileRow).abs() % math.max(1, craft.count - 1)));
        final Color centerCol = craft.colorAt(2 + ((tileCol * 2 + tileRow).abs() % math.max(1, craft.count)));

        if (minTile <= 7) {
          final double manh = ax + ay;
          final bool diag = (ax - ay).abs() < 0.6;
          if (ax < 0.6 && ay < 0.6) {
            buf.setInner(r, c, centerCol, _roleAccent);
          } else if (grammar == 1 && diag && manh <= maxR * 1.1) {
            buf.setInner(r, c, petalCol, _rolePrimary);
          } else if (manh >= 0.9 &&
              manh <= math.max(1.6, maxR * 0.9) &&
              (ax < 0.6 || ay < 0.6)) {
            buf.setInner(r, c, petalCol, _rolePrimary);
          } else if (cfg.complexity != PatternComplexity.simple &&
              (ax - 1.0).abs() < 0.6 &&
              (ay - 1.0).abs() < 0.6 &&
              minTile >= 6) {
            buf.setInner(r, c, leafCol, _roleSecondary);
          }
          continue;
        }

        final double rad = math.sqrt(ax * ax + ay * ay);
        final double ringIn = minTile >= 16 ? maxR * 0.19 : 0.88;
        final double ringOut = ringIn + 1.0 + strokeBoost * 0.5;

        if (rad < ringIn) {
          if (cfg.complexity != PatternComplexity.simple &&
              ax < 0.6 &&
              ay < 0.6) {
            buf.setInner(r, c, centerCol, _roleAccent);
          }
          continue;
        }
        if (rad <= ringOut) {
          buf.setInner(r, c, petalCol, _rolePrimary);
          continue;
        }

        if (grammar == 1) {
          final double u = math.min(ax, ay);
          final double v = math.max(ax, ay);
          final double diagDiff = (ax - ay).abs();

          if (v <= maxR * 0.94 && u <= maxR * 0.44 && u < v * 0.62) {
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
                (u >= widthProfile - (1.15 + strokeBoost) || t > 0.86 || notch);
            if (onWall) {
              buf.setInner(r, c, petalCol, _rolePrimary);
            } else if (cfg.complexity == PatternComplexity.intricate &&
                u < 0.6 &&
                t > 0.22 &&
                t < 0.62) {
              buf.setInner(r, c, centerCol, _roleAccent);
            }
          } else if (u >= 1.2 && v <= maxR * 0.86) {
            final bool onStem = diagDiff < 0.65 + strokeBoost * 0.4;
            final bool onLeaflet =
                diagDiff <= 2.1 + strokeBoost * 0.5 &&
                ((ax.round() + ay.round()).isEven) &&
                v < maxR * 0.78;
            if (onStem ||
                (cfg.complexity != PatternComplexity.simple && onLeaflet)) {
              buf.setInner(r, c, leafCol, _roleSecondary);
            }
          }
          continue;
        }

        if (rad <= maxR) {
          final double theta = math.atan2(math.min(ax, ay), math.max(ax, ay));
          const double eighthPi = math.pi * 0.125;
          final double sectorOffset = (theta - eighthPi).abs() / eighthPi;
          final double petalSpan = math.max(1.0, maxR - ringOut);
          final double t = ((rad - ringOut) / petalSpan).clamp(0.0, 1.0);

          final double wProfile = (0.30 + 0.56 * math.sin(t * math.pi * 0.82))
              .clamp(0.0, 0.88);
          final double tipLimit = t > 0.82 && sectorOffset < 0.26 ? 0.84 : 1.0;

          if (sectorOffset <= wProfile && t <= tipLimit) {
            final double distFromEdge =
                (wProfile - sectorOffset) * rad * eighthPi;
            final double distFromTip = (tipLimit - t) * petalSpan;
            final double wallBoxes =
                (minTile >= 20 ? 1.35 : 1.05) + strokeBoost;
            final bool outerWall =
                distFromEdge <= wallBoxes ||
                distFromTip <= wallBoxes ||
                (t > 0.76 && sectorOffset < 0.26);
            if (outerWall) {
              buf.setInner(r, c, petalCol, _rolePrimary);
            } else if (cfg.complexity == PatternComplexity.intricate &&
                sectorOffset < 0.14 &&
                t > 0.24 &&
                t < 0.62) {
              buf.setInner(r, c, leafCol, _roleSecondary);
            }
          }
        } else if (grammar == 2 &&
            cfg.complexity != PatternComplexity.simple &&
            minTile >= 12) {
          final double cornerGapX = (tw * 0.5 - ax).abs();
          final double cornerGapY = (th * 0.5 - ay).abs();
          if (cornerGapX + cornerGapY <= 2.2 &&
              (cornerGapX < 0.8 || cornerGapY < 0.8)) {
            buf.setInner(
              r,
              c,
              cornerGapX + cornerGapY < 0.7 ? centerCol : leafCol,
              _roleAccent,
            );
          }
        }
      }
    }
  }

  // ---------------------------------------------------------------------------
  // 14. Basketweave (Procedural Woven Draft)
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
    final int spacing = cfg.motifSpacing;
    final int strideW = tileW + spacing;
    final int strideH = tileH + spacing;
    final int ribSize = math.max(1, (cfg.strokeThickness + 1) ~/ 2);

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
      final int ly = r % strideH;
      if (ly >= tileH) continue;
      final int tr = (ly ~/ ribSize) % tileH;
      final int treadleOffset = treadling[tr] * shafts;
      for (int c = 0; c < w; c++) {
        final int lx = c % strideW;
        if (lx >= tileW) continue;
        final int tc = (lx ~/ ribSize) % tileW;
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
  // Inner Symmetry, Organic Jitter & Symmetric Density Thinning
  // ---------------------------------------------------------------------------

  static void _applyPatternJitter(
    _StitchBuffer buf,
    double jitter,
    math.Random rng,
  ) {
    final int h = buf.innerRows;
    final int w = buf.innerCols;
    if (h <= 1 || w <= 1) return;

    final double swapChance = jitter * 0.28;
    for (int r = 0; r < h; r++) {
      for (int c = 0; c < w; c++) {
        if (rng.nextDouble() >= swapChance) continue;
        final int dr = rng.nextBool() ? 1 : -1;
        final int dc = rng.nextBool() ? 1 : -1;
        final int nr = (r + dr).clamp(0, h - 1);
        final int nc = (c + dc).clamp(0, w - 1);
        final int roleA = buf.innerRoleAt(r, c);
        final Color? colorA = buf.innerColorAt(r, c);
        final int roleB = buf.innerRoleAt(nr, nc);
        final Color? colorB = buf.innerColorAt(nr, nc);
        if (roleA != roleB || colorA != colorB) {
          if (roleB == _roleEmpty || colorB == null) {
            buf.clearInner(r, c);
          } else {
            buf.setInner(r, c, colorB, roleB);
          }
          if (roleA == _roleEmpty || colorA == null) {
            buf.clearInner(nr, nc);
          } else {
            buf.setInner(nr, nc, colorA, roleA);
          }
        }
      }
    }
  }

  static void _applyInnerSymmetry(_StitchBuffer buf, PatternSymmetry symmetry) {
    if (symmetry == PatternSymmetry.none || symmetry == PatternSymmetry.auto) {
      return;
    }
    final int h = buf.innerRows;
    final int w = buf.innerCols;
    if (h <= 1 && w <= 1) {
      return;
    }

    switch (symmetry) {
      case PatternSymmetry.auto:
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
    required PatternSymmetry effectiveSymmetry,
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

    final Uint8List bins = Uint8List(total);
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
          symmetry: effectiveSymmetry,
        );
        final double basePrio = switch (buf.roles[idx]) {
          _rolePrimary || _roleBorder => 0.56,
          _roleSecondary => 0.34,
          _roleAccent => 0.18,
          _ => 0.06,
        };
        final double jitter = _hash2D(symCoord.sr, symCoord.sc, hashSeed);
        final double score = (basePrio + 0.44 * jitter).clamp(0.0, 0.999999);
        final int bin = (score * 255.0).floor().clamp(0, 255);
        bins[idx] = bin;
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
        final int bin = bins[idx];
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
            symmetry: effectiveSymmetry,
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
      case PatternSymmetry.auto:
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

  Color colorAt(int index) => colors[index.abs() % colors.length];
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

  int innerRoleAt(int ir, int ic) {
    if (ir < 0 || ir >= innerRows || ic < 0 || ic >= innerCols) return 0;
    return roles[(innerTop + ir) * columns + (innerLeft + ic)];
  }

  Color? innerColorAt(int ir, int ic) {
    if (ir < 0 || ir >= innerRows || ic < 0 || ic >= innerCols) return null;
    return cells[(innerTop + ir) * columns + (innerLeft + ic)];
  }

  void clearInner(int ir, int ic) {
    if (ir < 0 || ir >= innerRows || ic < 0 || ic >= innerCols) return;
    final int idx = (innerTop + ir) * columns + (innerLeft + ic);
    cells[idx] = null;
    roles[idx] = 0;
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
  '"': <int>[0x0A, 0x0A, 0x0A, 0x00, 0x00, 0x00, 0x00],
  '#': <int>[0x0A, 0x0A, 0x1F, 0x0A, 0x1F, 0x0A, 0x0A],
  r'$': <int>[0x04, 0x0F, 0x14, 0x0E, 0x05, 0x1E, 0x04],
  '%': <int>[0x18, 0x19, 0x02, 0x04, 0x08, 0x13, 0x03],
  '&': <int>[0x0C, 0x12, 0x14, 0x08, 0x15, 0x12, 0x0D],
  "'": <int>[0x04, 0x04, 0x08, 0x00, 0x00, 0x00, 0x00],
  '(': <int>[0x02, 0x04, 0x08, 0x08, 0x08, 0x04, 0x02],
  ')': <int>[0x08, 0x04, 0x02, 0x02, 0x02, 0x04, 0x08],
  '*': <int>[0x00, 0x04, 0x15, 0x0E, 0x15, 0x04, 0x00],
  '+': <int>[0x00, 0x04, 0x04, 0x1F, 0x04, 0x04, 0x00],
  ',': <int>[0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x08],
  '-': <int>[0x00, 0x00, 0x00, 0x1F, 0x00, 0x00, 0x00],
  '.': <int>[0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04],
  '/': <int>[0x01, 0x02, 0x02, 0x04, 0x08, 0x08, 0x10],
  ':': <int>[0x00, 0x04, 0x00, 0x00, 0x00, 0x04, 0x00],
  ';': <int>[0x00, 0x04, 0x00, 0x00, 0x00, 0x04, 0x08],
  '<': <int>[0x02, 0x04, 0x08, 0x10, 0x08, 0x04, 0x02],
  '=': <int>[0x00, 0x00, 0x1F, 0x00, 0x1F, 0x00, 0x00],
  '>': <int>[0x08, 0x04, 0x02, 0x01, 0x02, 0x04, 0x08],
  '?': <int>[0x0E, 0x11, 0x01, 0x02, 0x04, 0x00, 0x04],
  '@': <int>[0x0E, 0x11, 0x17, 0x15, 0x17, 0x10, 0x0E],
  '[': <int>[0x0E, 0x08, 0x08, 0x08, 0x08, 0x08, 0x0E],
  r'\': <int>[0x10, 0x08, 0x08, 0x04, 0x02, 0x02, 0x01],
  ']': <int>[0x0E, 0x02, 0x02, 0x02, 0x02, 0x02, 0x0E],
  '^': <int>[0x04, 0x0A, 0x11, 0x00, 0x00, 0x00, 0x00],
  '_': <int>[0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x1F],
  '{': <int>[0x02, 0x04, 0x04, 0x08, 0x04, 0x04, 0x02],
  '|': <int>[0x04, 0x04, 0x04, 0x04, 0x04, 0x04, 0x04],
  '}': <int>[0x08, 0x04, 0x04, 0x02, 0x04, 0x04, 0x08],
  '~': <int>[0x00, 0x00, 0x08, 0x15, 0x02, 0x00, 0x00],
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
      maxCols: cfg.textFitToCanvas || cfg.textRepeatTile
          ? buf.innerCols
          : 100000,
      charW: charW,
      charGap: charGap,
    );
    totalH = lines.isEmpty
        ? 0
        : lines.length * charH + (lines.length - 1) * lineGap;

    if (!cfg.textFitToCanvas) {
      break;
    }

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

  int maxLineW = 0;
  for (final String line in lines) {
    if (line.isEmpty) continue;
    final int lw = line.length * charW + (line.length - 1) * charGap;
    if (lw > maxLineW) maxLineW = lw;
  }
  if (maxLineW <= 0 || totalH <= 0) {
    return;
  }

  final int boldExtra = math.max(0, (cfg.strokeThickness - 1) ~/ 2).clamp(0, 3);

  // Build reusable foreground raster of the text block so decoration (outline / shadow /
  // two-tone) and optional tiling repeat cleanly without clipping or overlap bugs.
  final int blockW = maxLineW + boldExtra;
  final int blockH = totalH + boldExtra;
  final List<Color?> fgBlock = List<Color?>.filled(blockW * blockH, null);

  int wordCounter = 0;
  int letterCounter = 0;

  for (int lineIdx = 0; lineIdx < lines.length; lineIdx++) {
    final String line = lines[lineIdx];
    if (line.isEmpty) continue;
    final int lineW = line.length * charW + (line.length - 1) * charGap;
    final int lineOffsetC = switch (cfg.textAlign) {
      PatternTextAlign.left => 0,
      PatternTextAlign.center => (maxLineW - lineW) ~/ 2,
      PatternTextAlign.right => maxLineW - lineW,
    };
    final int rowBase = lineIdx * (charH + lineGap);

    bool inWord = false;
    for (int chIdx = 0; chIdx < line.length; chIdx++) {
      final String ch = line[chIdx];
      if (ch == ' ') {
        if (inWord) {
          wordCounter++;
          inWord = false;
        }
        continue;
      }
      inWord = true;

      final List<int>? glyph = _font5x7[ch];
      if (glyph == null) {
        letterCounter++;
        continue;
      }

      final int colBase = lineOffsetC + chIdx * (charW + charGap);
      final Color mainColor = switch (cfg.textColorMode) {
        PatternTextColorMode.solid => craft.primary,
        PatternTextColorMode.perLine => craft.colorAt(lineIdx),
        PatternTextColorMode.perWord => craft.colorAt(wordCounter),
        PatternTextColorMode.perLetter => craft.colorAt(letterCounter),
      };
      final Color altColor = craft.count >= 2
          ? craft.colorAt(
              switch (cfg.textColorMode) {
                PatternTextColorMode.solid => 1,
                PatternTextColorMode.perLine => lineIdx + 1,
                PatternTextColorMode.perWord => wordCounter + 1,
                PatternTextColorMode.perLetter => letterCounter + 1,
              },
            )
          : mainColor;

      for (int r = 0; r < baseCharH; r++) {
        final int bits = glyph[r];
        final Color rowColor =
            cfg.textDecoration == PatternTextDecoration.twoTone &&
                r >= (baseCharH ~/ 2)
            ? altColor
            : mainColor;
        for (int c = 0; c < baseCharW; c++) {
          if ((bits & (1 << (baseCharW - 1 - c))) != 0) {
            for (int sy = 0; sy < scale + boldExtra; sy++) {
              for (int sx = 0; sx < scale + boldExtra; sx++) {
                final int br = rowBase + r * scale + sy;
                final int bc = colBase + c * scale + sx;
                if (br >= 0 && br < blockH && bc >= 0 && bc < blockW) {
                  fgBlock[br * blockW + bc] = rowColor;
                }
              }
            }
          }
        }
      }
      letterCounter++;
    }
    if (inWord) {
      wordCounter++;
    }
  }

  // Paint text block (with optional outline / drop shadow) either once or tiled across canvas.
  final int decoPad = cfg.textDecoration == PatternTextDecoration.outline
      ? 1
      : (cfg.textDecoration == PatternTextDecoration.shadow
            ? math.max(1, (scale + 1) ~/ 2)
            : 0);
  final Color decoColor = craft.count >= 2 ? craft.secondary : craft.primary;

  void stampBlockAt(int originR, int originC) {
    if (cfg.textDecoration == PatternTextDecoration.outline) {
      for (int br = 0; br < blockH; br++) {
        for (int bc = 0; bc < blockW; bc++) {
          if (fgBlock[br * blockW + bc] == null) continue;
          for (int dr = -1; dr <= 1; dr++) {
            for (int dc = -1; dc <= 1; dc++) {
              if (dr == 0 && dc == 0) continue;
              final int nr = br + dr;
              final int nc = bc + dc;
              final bool neighborFg =
                  nr >= 0 &&
                  nr < blockH &&
                  nc >= 0 &&
                  nc < blockW &&
                  fgBlock[nr * blockW + nc] != null;
              if (!neighborFg) {
                buf.setInner(
                  originR + br + dr,
                  originC + bc + dc,
                  decoColor,
                  RandomPatternGenerator._roleSecondary,
                );
              }
            }
          }
        }
      }
    } else if (cfg.textDecoration == PatternTextDecoration.shadow) {
      final int sOff = math.max(1, (scale + 1) ~/ 2);
      for (int br = 0; br < blockH; br++) {
        for (int bc = 0; bc < blockW; bc++) {
          if (fgBlock[br * blockW + bc] == null) continue;
          buf.setInner(
            originR + br + sOff,
            originC + bc + sOff,
            decoColor,
            RandomPatternGenerator._roleSecondary,
          );
        }
      }
    }

    for (int br = 0; br < blockH; br++) {
      for (int bc = 0; bc < blockW; bc++) {
        final Color? col = fgBlock[br * blockW + bc];
        if (col != null) {
          buf.setInner(
            originR + br,
            originC + bc,
            col,
            RandomPatternGenerator._rolePrimary,
          );
        }
      }
    }
  }

  if (cfg.textRepeatTile) {
    final int gap = math.max(2, cfg.motifSpacing + 2 + decoPad * 2);
    final int pitchC = blockW + gap;
    final int pitchR = blockH + gap;
    final int halfDrop = cfg.halfDropOffset ? (pitchR ~/ 2) : 0;
    final int numCols = (buf.innerCols / pitchC).ceil() + 2;
    final int numRows = (buf.innerRows / pitchR).ceil() + 2;

    for (int tc = -1; tc < numCols; tc++) {
      final int drop = (tc.abs().isOdd) ? halfDrop : 0;
      for (int tr = -1; tr < numRows; tr++) {
        stampBlockAt(tr * pitchR + drop, tc * pitchC);
      }
    }
    return;
  }

  final int startR = switch (cfg.textVerticalAlign) {
    PatternTextVerticalAlign.top => decoPad,
    PatternTextVerticalAlign.middle => (buf.innerRows - blockH) ~/ 2,
    PatternTextVerticalAlign.bottom => buf.innerRows - blockH - decoPad,
  };
  final int startC = switch (cfg.textAlign) {
    PatternTextAlign.left => decoPad,
    PatternTextAlign.center => (buf.innerCols - blockW) ~/ 2,
    PatternTextAlign.right => buf.innerCols - blockW - decoPad,
  };
  stampBlockAt(startR, startC);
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
