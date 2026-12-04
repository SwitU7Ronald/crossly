import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Converts uploaded raster images (PNG/JPG/WebP) into solid-color
/// cross-stitch grid cells with configurable palette size.
abstract final class ImagePatternConverter {
  /// Decodes [bytes], samples it into [rows] x [columns], and reduces
  /// the colors to at most [maxColors] dominant solid shades.
  static Future<List<Color?>> convertToCells({
    required Uint8List bytes,
    required int rows,
    required int columns,
    int maxColors = 12,
  }) async {
    if (rows <= 0 || columns <= 0 || bytes.isEmpty) {
      return List<Color?>.empty(growable: false);
    }

    final ui.Codec codec = await ui.instantiateImageCodec(bytes);
    final ui.FrameInfo frame = await codec.getNextFrame();
    final ui.Image image = frame.image;
    try {
      final ByteData? data = await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (data == null) {
        return List<Color?>.filled(rows * columns, null);
      }

      final int imgW = image.width;
      final int imgH = image.height;
      final Uint8List rgba = data.buffer.asUint8List();
      final List<Color?> rawCells = List<Color?>.filled(rows * columns, null);
      final Map<int, int> histogram = <int, int>{};

      // Aspect-ratio-preserving "contain" fit centered inside rows x columns.
      final double imgAspect = imgW / imgH;
      final double gridAspect = columns / rows;
      final int fitCols;
      final int fitRows;
      if (imgAspect > gridAspect) {
        fitCols = columns;
        fitRows = (columns / imgAspect).round().clamp(1, rows);
      } else {
        fitRows = rows;
        fitCols = (rows * imgAspect).round().clamp(1, columns);
      }
      final int rowOffset = (rows - fitRows) ~/ 2;
      final int colOffset = (columns - fitCols) ~/ 2;

      for (int r = 0; r < fitRows; r++) {
        final int y0 = ((r * imgH) / fitRows).floor().clamp(0, imgH - 1);
        final int y1 = (((r + 1) * imgH) / fitRows).ceil().clamp(y0 + 1, imgH);
        final int dstR = r + rowOffset;
        for (int c = 0; c < fitCols; c++) {
          final int x0 = ((c * imgW) / fitCols).floor().clamp(0, imgW - 1);
          final int x1 = (((c + 1) * imgW) / fitCols).ceil().clamp(x0 + 1, imgW);
          final int dstC = c + colOffset;

          int sumR = 0;
          int sumG = 0;
          int sumB = 0;
          int count = 0;
          for (int sy = y0; sy < y1; sy++) {
            final int rowBase = sy * imgW;
            for (int sx = x0; sx < x1; sx++) {
              final int offset = (rowBase + sx) * 4;
              if (rgba[offset + 3] >= 128) {
                sumR += rgba[offset];
                sumG += rgba[offset + 1];
                sumB += rgba[offset + 2];
                count++;
              }
            }
          }
          if (count == 0) {
            continue;
          }

          final int qr = _quantizeChannel((sumR / count).round(), 24);
          final int qg = _quantizeChannel((sumG / count).round(), 24);
          final int qb = _quantizeChannel((sumB / count).round(), 24);
          final int argb = (0xFF << 24) | (qr << 16) | (qg << 8) | qb;
          rawCells[dstR * columns + dstC] = Color(argb);
          histogram[argb] = (histogram[argb] ?? 0) + 1;
        }
      }

      if (histogram.length <= maxColors) {
        return rawCells;
      }

      final List<MapEntry<int, int>> sorted = histogram.entries.toList()
        ..sort((MapEntry<int, int> a, MapEntry<int, int> b) => b.value.compareTo(a.value));
      final int targetCount = maxColors.clamp(2, 32);
      const int minDistinctDistSq = 42 * 42;
      final List<Color> palette = <Color>[];
      for (final MapEntry<int, int> entry in sorted) {
        if (palette.length >= targetCount) break;
        final Color candidate = Color(entry.key);
        final bool tooClose = palette.any(
          (Color existing) => _colorDistSq(candidate, existing) < minDistinctDistSq,
        );
        if (!tooClose) {
          palette.add(candidate);
        }
      }
      if (palette.isEmpty && sorted.isNotEmpty) {
        palette.add(Color(sorted.first.key));
      }

      // 1-step K-Means centroid refinement so final palette colors match
      // the true average shades of the photo rather than quantized buckets.
      final List<int> sumR = List<int>.filled(palette.length, 0);
      final List<int> sumG = List<int>.filled(palette.length, 0);
      final List<int> sumB = List<int>.filled(palette.length, 0);
      final List<int> counts = List<int>.filled(palette.length, 0);
      final List<int> assignments = List<int>.filled(rawCells.length, -1);

      for (int i = 0; i < rawCells.length; i++) {
        final Color? c = rawCells[i];
        if (c == null) continue;
        final int idx = _nearestColorIndex(c, palette);
        assignments[i] = idx;
        sumR[idx] += (c.r * 255.0).round();
        sumG[idx] += (c.g * 255.0).round();
        sumB[idx] += (c.b * 255.0).round();
        counts[idx]++;
      }

      final List<Color> refinedPalette = List<Color>.generate(palette.length, (
        int i,
      ) {
        if (counts[i] == 0) return palette[i];
        return Color.fromARGB(
          255,
          (sumR[i] / counts[i]).round().clamp(0, 255),
          (sumG[i] / counts[i]).round().clamp(0, 255),
          (sumB[i] / counts[i]).round().clamp(0, 255),
        );
      }, growable: false);

      return List<Color?>.generate(
        rawCells.length,
        (int i) => assignments[i] < 0 ? null : refinedPalette[assignments[i]],
        growable: false,
      );
    } finally {
      image.dispose();
      codec.dispose();
    }
  }

  static int _quantizeChannel(int value, int step) {
    final int quantized = ((value + step ~/ 2) ~/ step) * step;
    return quantized.clamp(0, 255);
  }

  static int _colorDistSq(Color a, Color b) {
    final int dr = (a.r * 255.0).round() - (b.r * 255.0).round();
    final int dg = (a.g * 255.0).round() - (b.g * 255.0).round();
    final int db = (a.b * 255.0).round() - (b.b * 255.0).round();
    return dr * dr + dg * dg + db * db;
  }

  static int _nearestColorIndex(Color target, List<Color> palette) {
    int bestIdx = 0;
    int bestDist = 1 << 30;
    for (int i = 0; i < palette.length; i++) {
      final int dist = _colorDistSq(target, palette[i]);
      if (dist < bestDist) {
        bestDist = dist;
        bestIdx = i;
      }
    }
    return bestIdx;
  }
}
