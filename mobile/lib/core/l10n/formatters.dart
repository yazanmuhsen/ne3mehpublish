import 'package:intl/intl.dart';

import 'digits.dart';

/// Dates with localized month names (BR-BIA-01, NFR-LOC-02) and Western digits in both languages.
String formatLongDate(DateTime date, String languageCode) =>
    normalizeDigits(DateFormat.yMMMMd(languageCode).format(date));

String formatShortDate(DateTime date, String languageCode) =>
    normalizeDigits(DateFormat.yMMMd(languageCode).format(date));

/// Times are HH:MM (GR-04) in both languages.
String formatTime(DateTime time) => DateFormat('HH:mm').format(time);

String formatNumber(num value, String languageCode) =>
    normalizeDigits(NumberFormat.decimalPattern(languageCode).format(value));
