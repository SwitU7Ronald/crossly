import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import '../controllers/chart_controller.dart';
import '../models/chart_models.dart';

/// User-configurable options when exporting a chart file.
class ExportSettings {
  const ExportSettings({
    this.fileName = 'stitch-weave-chart',
    this.includeDimensions = true,
    this.includeGridSettings = true,
    this.includeCustomPalette = true,
    this.prettyPrint = true,
  });

  final String fileName;
  final bool includeDimensions;
  final bool includeGridSettings;
  final bool includeCustomPalette;
  final bool prettyPrint;

  ExportSettings copyWith({
    String? fileName,
    bool? includeDimensions,
    bool? includeGridSettings,
    bool? includeCustomPalette,
    bool? prettyPrint,
  }) {
    return ExportSettings(
      fileName: fileName ?? this.fileName,
      includeDimensions: includeDimensions ?? this.includeDimensions,
      includeGridSettings: includeGridSettings ?? this.includeGridSettings,
      includeCustomPalette: includeCustomPalette ?? this.includeCustomPalette,
      prettyPrint: prettyPrint ?? this.prettyPrint,
    );
  }
}

/// User-configurable options when importing a chart file.
class ImportSettings {
  const ImportSettings({
    this.applyDimensions = true,
    this.applyGridSettings = true,
    this.importCustomPalette = true,
    this.replaceExistingCells = true,
  });

  final bool applyDimensions;
  final bool applyGridSettings;
  final bool importCustomPalette;
  final bool replaceExistingCells;

  ImportSettings copyWith({
    bool? applyDimensions,
    bool? applyGridSettings,
    bool? importCustomPalette,
    bool? replaceExistingCells,
  }) {
    return ImportSettings(
      applyDimensions: applyDimensions ?? this.applyDimensions,
      applyGridSettings: applyGridSettings ?? this.applyGridSettings,
      importCustomPalette: importCustomPalette ?? this.importCustomPalette,
      replaceExistingCells: replaceExistingCells ?? this.replaceExistingCells,
    );
  }
}

/// A single painted cell coordinate and color parsed from an app file.
class ImportedCell {
  const ImportedCell({
    required this.row,
    required this.col,
    required this.color,
  });

  final int row;
  final int col;
  final Color color;
}

/// Parsed and validated representation of an exported Crossly chart file.
class ImportedChartData {
  const ImportedChartData({
    required this.version,
    this.exportedAt,
    this.dimensions,
    this.majorGridInterval,
    this.customColors = const <Color>[],
    this.cells = const <ImportedCell>[],
  });

  final int version;
  final String? exportedAt;
  final ChartDimensions? dimensions;
  final MajorGridInterval? majorGridInterval;
  final List<Color> customColors;
  final List<ImportedCell> cells;
}

/// Handles serialization, parsing, and browser file I/O for Crossly chart files.
class ChartFileService {
  ChartFileService._();

  static const String formatId = 'stitch_weave_studio';
  static const int currentVersion = 1;
  static const String fileExtension = '.sws.json';

  static String serialize(ChartController controller, ExportSettings settings) {
    final Map<String, Object?> payload = <String, Object?>{
      'format': formatId,
      'version': currentVersion,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
    };

    if (settings.includeDimensions) {
      final ChartDimensions dims = controller.dimensions;
      payload['dimensions'] = <String, Object?>{
        'width': dims.width,
        'height': dims.height,
        'boxSize': dims.boxSize,
        'unit': dims.unit.name,
        'orientation': dims.orientation.name,
      };
    }

    if (settings.includeGridSettings) {
      payload['gridSettings'] = <String, Object?>{
        'majorGridInterval': controller.majorGridInterval.name,
      };
    }

    if (settings.includeCustomPalette && controller.customColors.isNotEmpty) {
      payload['customPalette'] = controller.customColors
          .map(_colorToHex)
          .toList(growable: false);
    }

    final List<Map<String, Object?>> cells = <Map<String, Object?>>[];
    for (int r = 0; r < controller.rows; r++) {
      for (int c = 0; c < controller.columns; c++) {
        final Color? color = controller.cellAt(r, c);
        if (color != null) {
          cells.add(<String, Object?>{
            'r': r,
            'c': c,
            'color': _colorToHex(color),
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
    if (format != formatId) {
      throw const FormatException(
        'Unrecognized file format. Expected a Crossly (.sws.json) file.',
      );
    }

    final int version = (decoded['version'] as num?)?.toInt() ?? 1;
    final String? exportedAt = decoded['exportedAt'] as String?;

    ChartDimensions? dimensions;
    final Object? rawDims = decoded['dimensions'];
    if (rawDims is Map<String, dynamic>) {
      final double width =
          (rawDims['width'] as num?)?.toDouble() ?? ChartDimensions.defaultWidth;
      final double height =
          (rawDims['height'] as num?)?.toDouble() ?? ChartDimensions.defaultHeight;
      final double boxSize =
          (rawDims['boxSize'] as num?)?.toDouble() ?? ChartDimensions.defaultBoxSize;
      final MeasurementUnit unit = _parseUnit(rawDims['unit'] as String?);
      final ChartOrientation orientation =
          _parseOrientation(rawDims['orientation'] as String?);

      if (width <= 0 || height <= 0 || boxSize <= 0) {
        throw const FormatException(
          'Chart dimensions and box size must be positive numbers.',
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
    final Object? rawGrid = decoded['gridSettings'];
    if (rawGrid is Map<String, dynamic>) {
      majorGridInterval = _parseMajorGridInterval(
        rawGrid['majorGridInterval'] as String?,
      );
    }

    final List<Color> customColors = <Color>[];
    final Object? rawPalette = decoded['customPalette'];
    if (rawPalette is List<dynamic>) {
      for (final Object? entry in rawPalette) {
        if (entry is String) {
          final Color? parsed = _hexToColor(entry);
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
          final int? r = (entry['r'] as num?)?.toInt();
          final int? c = (entry['c'] as num?)?.toInt();
          final String? hex = entry['color'] as String?;
          if (r != null && c != null && hex != null) {
            final Color? color = _hexToColor(hex);
            if (color != null) {
              cells.add(ImportedCell(row: r, col: c, color: color));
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
      customColors: customColors,
      cells: cells,
    );
  }

  static void downloadTextFile(String content, String rawFileName) {
    final String trimmed = rawFileName.trim().isEmpty
        ? 'stitch-weave-chart'
        : rawFileName.trim();
    final String fileName = trimmed.endsWith('.json')
        ? trimmed
        : '$trimmed$fileExtension';

    final web.Blob blob = web.Blob(
      <JSString>[content.toJS].toJS,
      web.BlobPropertyBag(type: 'application/json'),
    );
    final String url = web.URL.createObjectURL(blob);
    final web.HTMLAnchorElement anchor =
        (web.document.createElement('a') as web.HTMLAnchorElement)
          ..href = url
          ..setAttribute('download', fileName)
          ..style.display = 'none';
    web.document.body?.appendChild(anchor);
    anchor.click();
    anchor.remove();
    web.URL.revokeObjectURL(url);
  }

  static Future<({String name, String content})?> pickTextFile() {
    final Completer<({String name, String content})?> completer =
        Completer<({String name, String content})?>();

    final web.HTMLInputElement input =
        (web.document.createElement('input') as web.HTMLInputElement)
          ..type = 'file'
          ..accept = '.json,.sws,.sws.json,application/json'
          ..style.display = 'none';

    web.document.body?.appendChild(input);

    void onChange(web.Event _) {
      final web.FileList? files = input.files;
      if (files == null || files.length == 0) {
        input.remove();
        if (!completer.isCompleted) {
          completer.complete(null);
        }
        return;
      }

      final web.File? file = files.item(0);
      if (file == null) {
        input.remove();
        if (!completer.isCompleted) {
          completer.complete(null);
        }
        return;
      }

      final web.FileReader reader = web.FileReader();
      reader.onloadend = (web.ProgressEvent _) {
        input.remove();
        final JSAny? result = reader.result;
        if (result != null && result.isA<JSString>()) {
          if (!completer.isCompleted) {
            completer.complete((
              name: file.name,
              content: (result as JSString).toDart,
            ));
          }
        } else {
          if (!completer.isCompleted) {
            completer.completeError(
              const FormatException('Could not read file contents as text.'),
            );
          }
        }
      }.toJS;
      reader.onerror = (web.ProgressEvent _) {
        input.remove();
        if (!completer.isCompleted) {
          completer.completeError(
            const FormatException('Failed to read the selected file.'),
          );
        }
      }.toJS;
      reader.readAsText(file);
    }

    input.onchange = onChange.toJS;
    input.click();
    return completer.future;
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

  static String _colorToHex(Color color) {
    final int argb = color.toARGB32();
    return '#${argb.toRadixString(16).padLeft(8, '0').toUpperCase()}';
  }

  static Color? _hexToColor(String hex) {
    final String cleaned = hex.trim().replaceFirst('#', '');
    if (cleaned.length == 6) {
      final int? rgb = int.tryParse(cleaned, radix: 16);
      if (rgb == null) {
        return null;
      }
      return Color(0xFF000000 | rgb);
    }
    if (cleaned.length == 8) {
      final int? argb = int.tryParse(cleaned, radix: 16);
      if (argb == null) {
        return null;
      }
      return ChartPalette.forceOpaque(Color(argb));
    }
    return null;
  }
}
