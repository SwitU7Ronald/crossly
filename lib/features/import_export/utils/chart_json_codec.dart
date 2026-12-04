import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/models/measurement_unit.dart';
import '../../../core/utils/color_utils.dart';
import '../../chart_canvas/models/cell_count_mode.dart';
import '../../chart_canvas/models/chart_view_settings.dart';
import '../../chart_canvas/models/major_grid_interval.dart';
import '../../dimensions/models/chart_dimensions.dart';
import '../../dimensions/models/chart_orientation.dart';
import '../models/export_settings.dart';
import '../models/imported_chart_data.dart';

/// Pure JSON encoder and parser for Crossly `.crossly` project data.
abstract final class ChartJsonCodec {
  static String serialize({
    required ChartDimensions dimensions,
    required ChartViewSettings viewSettings,
    required List<Color> customColors,
    required int rows,
    required int columns,
    required Color? Function(int row, int col) cellAt,
    required ExportSettings settings,
  }) {
    final Map<String, Object?> payload = <String, Object?>{
      'format': AppConstants.chartFileFormatId,
      'version': AppConstants.chartFileFormatVersion,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
    };

    if (settings.includeDimensions) {
      payload['dimensions'] = <String, Object?>{
        'width': dimensions.width,
        'height': dimensions.height,
        'boxSize': dimensions.boxSize,
        'unit': dimensions.unit.name,
        'orientation': dimensions.orientation.name,
      };
    }

    if (settings.includeGridSettings) {
      payload['gridSettings'] = <String, Object?>{
        'majorGridInterval': viewSettings.majorGridInterval.name,
        'showMajorNumbers': viewSettings.showMajorNumbers,
        'showSingleNumbers': viewSettings.showSingleNumbers,
        'showGridBorders': viewSettings.showGridBorders,
        'cellCountMode': viewSettings.cellCountMode.name,
      };
    }

    if (settings.includeCustomPalette && customColors.isNotEmpty) {
      payload['customPalette'] = customColors
          .map(ColorUtils.toArgbHex)
          .toList(growable: false);
    }

    final List<Map<String, Object?>> cells = <Map<String, Object?>>[];
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < columns; c++) {
        final Color? color = cellAt(r, c);
        if (color != null) {
          cells.add(<String, Object?>{
            'r': r,
            'c': c,
            'color': ColorUtils.toArgbHex(color),
          });
        }
      }
    }
    payload['cells'] = cells;

    if (settings.prettyPrint) {
      return const JsonEncoder.withIndent('  ').convert(payload);
    }
    return jsonEncode(payload);
  }

  static ImportedChartData parse(String rawJson) {
    final Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } on FormatException catch (e) {
      throw FormatException('Invalid JSON file: ${e.message}');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('File root must be a JSON object.');
    }

    final Object? format = decoded['format'];
    if (format != AppConstants.chartFileFormatId) {
      throw const FormatException(
        'Unrecognized file format. Expected a Crossly (${AppConstants.chartFileExtension}) file.',
      );
    }

    final int version = (decoded['version'] as num?)?.toInt() ?? 1;
    final String? exportedAt = decoded['exportedAt'] as String?;

    ChartDimensions? dimensions;
    final Object? rawDims = decoded['dimensions'];
    if (rawDims is Map<String, dynamic>) {
      final double width =
          (rawDims['width'] as num?)?.toDouble() ??
          ChartDimensions.defaultWidth;
      final double height =
          (rawDims['height'] as num?)?.toDouble() ??
          ChartDimensions.defaultHeight;
      final double boxSize =
          (rawDims['boxSize'] as num?)?.toDouble() ??
          ChartDimensions.defaultBoxSize;
      final MeasurementUnit unit = _parseUnit(rawDims['unit'] as String?);
      final ChartOrientation orientation = _parseOrientation(
        rawDims['orientation'] as String?,
      );

      if (!width.isFinite ||
          !height.isFinite ||
          !boxSize.isFinite ||
          width <= 0 ||
          height <= 0 ||
          boxSize <= 0) {
        throw const FormatException(
          'Chart dimensions and box size must be positive finite numbers.',
        );
      }

      dimensions = ChartDimensions(
        width: width,
        height: height,
        boxSize: boxSize,
        unit: unit,
        orientation: orientation,
      );
    }

    MajorGridInterval? majorGridInterval;
    bool? showMajorNumbers;
    bool? showSingleNumbers;
    bool? showGridBorders;
    CellCountMode? cellCountMode;
    final Object? rawGrid = decoded['gridSettings'];
    if (rawGrid is Map<String, dynamic>) {
      majorGridInterval = _parseMajorGridInterval(
        rawGrid['majorGridInterval'] as String?,
      );
      final Object? rawMajorNums = rawGrid['showMajorNumbers'];
      if (rawMajorNums is bool) {
        showMajorNumbers = rawMajorNums;
      }
      final Object? rawSingleNums = rawGrid['showSingleNumbers'];
      if (rawSingleNums is bool) {
        showSingleNumbers = rawSingleNums;
      }
      final Object? rawGridBorders = rawGrid['showGridBorders'];
      if (rawGridBorders is bool) {
        showGridBorders = rawGridBorders;
      }
      final Object? rawCellCountMode = rawGrid['cellCountMode'];
      if (rawCellCountMode is String) {
        cellCountMode = _parseCellCountMode(rawCellCountMode);
      }
    }

    final List<Color> customColors = <Color>[];
    final Object? rawPalette = decoded['customPalette'];
    if (rawPalette is List<dynamic>) {
      for (final Object? entry in rawPalette) {
        if (entry is String) {
          final Color? parsed = ColorUtils.tryParseFlexibleHex(entry);
          if (parsed != null) {
            customColors.add(parsed);
          }
        }
      }
    }

    final List<ImportedCell> cells = <ImportedCell>[];
    final Object? rawCells = decoded['cells'];
    if (rawCells is List<dynamic>) {
      for (final Object? entry in rawCells) {
        if (entry is Map<String, dynamic>) {
          final num? rawR = entry['r'] as num?;
          final num? rawC = entry['c'] as num?;
          final String? hex = entry['color'] as String?;
          if (rawR != null &&
              rawR.isFinite &&
              rawC != null &&
              rawC.isFinite &&
              hex != null) {
            final int r = rawR.toInt();
            final int c = rawC.toInt();
            final Color? color = ColorUtils.tryParseFlexibleHex(hex);
            if (color != null) {
              cells.add((row: r, col: c, color: color));
            }
          }
        }
      }
    }

    return ImportedChartData(
      version: version,
      exportedAt: exportedAt,
      dimensions: dimensions,
      majorGridInterval: majorGridInterval,
      showMajorNumbers: showMajorNumbers,
      showSingleNumbers: showSingleNumbers,
      showGridBorders: showGridBorders,
      cellCountMode: cellCountMode,
      customColors: customColors,
      cells: cells,
    );
  }

  static MeasurementUnit _parseUnit(String? value) {
    return MeasurementUnit.values.firstWhere(
      (MeasurementUnit u) => u.name == value,
      orElse: () => MeasurementUnit.inches,
    );
  }

  static ChartOrientation _parseOrientation(String? value) {
    return ChartOrientation.values.firstWhere(
      (ChartOrientation o) => o.name == value,
      orElse: () => ChartOrientation.portrait,
    );
  }

  static MajorGridInterval _parseMajorGridInterval(String? value) {
    return MajorGridInterval.values.firstWhere(
      (MajorGridInterval m) => m.name == value,
      orElse: () => MajorGridInterval.none,
    );
  }

  static CellCountMode _parseCellCountMode(String? value) {
    return CellCountMode.values.firstWhere(
      (CellCountMode m) => m.name == value,
      orElse: () => CellCountMode.off,
    );
  }
}
