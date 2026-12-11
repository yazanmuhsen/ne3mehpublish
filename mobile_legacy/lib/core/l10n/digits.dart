import 'package:flutter/services.dart';

/// BR-BIA-01: digits are shown in Western form (0–9) in both languages, and typed Eastern
/// Arabic digits are accepted and normalized.
///
/// Arabic-Indic ٠–٩ (U+0660–U+0669) and Extended Arabic-Indic ۰–۹ (U+06F0–U+06F9) map to 0–9.
String normalizeDigits(String input) {
  if (input.isEmpty) return input;
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    if (rune >= 0x0660 && rune <= 0x0669) {
      buffer.writeCharCode(0x30 + rune - 0x0660);
    } else if (rune >= 0x06F0 && rune <= 0x06F9) {
      buffer.writeCharCode(0x30 + rune - 0x06F0);
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}

/// Use on every text field that can contain numbers (quantities, phones, dates).
class DigitNormalizingFormatter extends TextInputFormatter {
  const DigitNormalizingFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final normalized = normalizeDigits(newValue.text);
    if (normalized == newValue.text) return newValue;
    // Each Eastern digit is one UTF-16 unit, like its Western digit, so offsets stay valid.
    return newValue.copyWith(text: normalized);
  }
}
