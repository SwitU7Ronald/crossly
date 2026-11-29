import 'dart:math' as math;

import 'package:flutter/services.dart';

/// Shared text input formatters for Crossly numeric, hex color, and file name fields.
abstract final class AppInputFormatters {
  /// Decimal positive number formatter that normalizes commas to dots, allows
  /// at most one decimal separator, and caps integer/decimal digit counts.
  static TextInputFormatter decimalNumber({
    int maxIntegerDigits = 8,
    int maxDecimalDigits = 4,
  }) {
    return _DecimalNumberInputFormatter(
      maxIntegerDigits: maxIntegerDigits,
      maxDecimalDigits: maxDecimalDigits,
    );
  }

  /// Hex RGB input formatter (`#RRGGBB` or `RRGGBB`) allowing an optional
  /// leading `#` and up to 6 uppercase hexadecimal characters.
  static TextInputFormatter hexColor() => const _HexColorInputFormatter();

  /// File base name formatter stripping path separators and forbidden filename
  /// characters while capping length.
  static TextInputFormatter fileName({int maxLength = 100}) {
    return _FileNameInputFormatter(maxLength: maxLength);
  }
}

class _DecimalNumberInputFormatter extends TextInputFormatter {
  const _DecimalNumberInputFormatter({
    required this.maxIntegerDigits,
    required this.maxDecimalDigits,
  });

  final int maxIntegerDigits;
  final int maxDecimalDigits;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final String raw = newValue.text;
    if (raw.isEmpty) {
      return newValue;
    }

    final int rawSelection = newValue.selection.extentOffset.clamp(
      0,
      raw.length,
    );
    final StringBuffer out = StringBuffer();
    bool hasDot = false;
    int intDigits = 0;
    int decDigits = 0;
    int nextCursor = 0;

    for (int i = 0; i < raw.length; i++) {
      final String ch = raw[i];
      final bool isDigit = ch.codeUnitAt(0) >= 0x30 && ch.codeUnitAt(0) <= 0x39;
      final bool isSeparator = ch == '.' || ch == ',';

      bool accepted = false;
      if (isDigit) {
        if (!hasDot && intDigits < maxIntegerDigits) {
          out.write(ch);
          intDigits++;
          accepted = true;
        } else if (hasDot && decDigits < maxDecimalDigits) {
          out.write(ch);
          decDigits++;
          accepted = true;
        }
      } else if (isSeparator && !hasDot) {
        out.write('.');
        hasDot = true;
        accepted = true;
      }

      if (accepted && i < rawSelection) {
        nextCursor++;
      }
    }

    final String formatted = out.toString();
    final int clampedCursor = math.min(nextCursor, formatted.length);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: clampedCursor),
    );
  }
}

class _HexColorInputFormatter extends TextInputFormatter {
  const _HexColorInputFormatter();

  static bool _isHexChar(int code) {
    return (code >= 0x30 && code <= 0x39) ||
        (code >= 0x41 && code <= 0x46) ||
        (code >= 0x61 && code <= 0x66);
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final String raw = newValue.text;
    if (raw.isEmpty) {
      return newValue;
    }

    final int rawSelection = newValue.selection.extentOffset.clamp(
      0,
      raw.length,
    );
    final StringBuffer out = StringBuffer();
    bool hasHash = false;
    int hexCount = 0;
    int nextCursor = 0;

    for (int i = 0; i < raw.length; i++) {
      final String ch = raw[i];
      final int code = ch.codeUnitAt(0);
      bool accepted = false;

      if (ch == '#' && !hasHash && out.isEmpty) {
        out.write('#');
        hasHash = true;
        accepted = true;
      } else if (_isHexChar(code) && hexCount < 6) {
        out.write(ch.toUpperCase());
        hexCount++;
        accepted = true;
      }

      if (accepted && i < rawSelection) {
        nextCursor++;
      }
    }

    final String formatted = out.toString();
    final int clampedCursor = math.min(nextCursor, formatted.length);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: clampedCursor),
    );
  }
}

class _FileNameInputFormatter extends TextInputFormatter {
  const _FileNameInputFormatter({required this.maxLength});

  final int maxLength;

  static final RegExp _forbiddenChars = RegExp(r'[\\/:*?"<>|\x00-\x1F]');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final String raw = newValue.text;
    if (raw.isEmpty) {
      return newValue;
    }

    final int rawSelection = newValue.selection.extentOffset.clamp(
      0,
      raw.length,
    );
    final StringBuffer out = StringBuffer();
    int nextCursor = 0;

    for (int i = 0; i < raw.length; i++) {
      if (out.length >= maxLength) {
        break;
      }
      final String ch = raw[i];
      if (!_forbiddenChars.hasMatch(ch)) {
        out.write(ch);
        if (i < rawSelection) {
          nextCursor++;
        }
      }
    }

    final String formatted = out.toString();
    final int clampedCursor = math.min(nextCursor, formatted.length);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: clampedCursor),
    );
  }
}
