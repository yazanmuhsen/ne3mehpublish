import '../../../core/l10n/digits.dart';
import 'models.dart';

/// Today and the current minute in Asia/Amman (UTC+3 all year), from a UTC instant.
/// The backend is the authority (GR-05); the app uses this only for quick form feedback.
({DateTime today, int minute}) ammanNow(DateTime utc) {
  final a = utc.toUtc().add(const Duration(hours: 3));
  return (today: DateTime(a.year, a.month, a.day), minute: a.hour * 60 + a.minute);
}

bool _before(DateTime a, DateTime b) => DateTime(a.year, a.month, a.day).isBefore(DateTime(b.year, b.month, b.day));
bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// Parses a quantity typed by the user (Eastern digits normalized, BR-BIA-01).
/// Returns (value, code): code is a field code when the text is not a valid quantity for [unit].
({double? value, String? code}) parseQuantity(String text, OfferUnit? unit) {
  final t = normalizeDigits(text).trim();
  if (t.isEmpty) return (value: null, code: 'FIELD_REQUIRED');
  if (!RegExp(r'^\d+(\.\d+)?$').hasMatch(t)) return (value: null, code: 'INVALID_FORMAT');
  final decimals = t.contains('.') ? t.split('.')[1].replaceAll(RegExp(r'0+$'), '').length : 0;
  if (decimals > 2) return (value: null, code: 'INVALID_FORMAT');
  if ((unit?.whole ?? false) && decimals > 0) return (value: null, code: 'INVALID_FORMAT');
  final v = double.parse(t);
  if (v <= 0 || v > 100000) return (value: v, code: 'VALUE_OUT_OF_RANGE');
  return (value: v, code: null);
}

/// FR-DCM-02/03 and Part I §5, field path → field code (docs/contracts/dcm.md, Q-19).
/// [existingWindows] are the stored windows on edit (an unchanged ended window is kept);
/// [storedStart] is the stored availability start (checked against today only when changed).
Map<String, String> validateOffer(
  OfferInput i, {
  required DateTime nowUtc,
  List<OfferWindow> existingWindows = const [],
  DateTime? storedStart,
}) {
  final now = ammanNow(nowUtc);
  final today = now.today;
  final e = <String, String>{};

  final name = i.itemName.trim();
  if (name.isEmpty) {
    e['item_name'] = 'FIELD_REQUIRED';
  } else if (name.length < 2 || name.length > 100) {
    e['item_name'] = 'LENGTH_INVALID';
  }
  if (i.category == null) e['category'] = 'FIELD_REQUIRED';
  if (i.unit == null) e['unit'] = 'FIELD_REQUIRED';
  final q = parseQuantity(i.quantity, i.unit);
  if (q.code != null) e['quantity'] = q.code!;

  final food = i.category?.isFood ?? false;
  if (food) {
    if (i.expiryDate == null) {
      e['expiry_date'] = 'FIELD_REQUIRED';
    } else if (_before(i.expiryDate!, today)) {
      e['expiry_date'] = 'START_IN_PAST';
    }
  }

  final start = i.availabilityStart, end = i.availabilityEnd;
  if (start == null) {
    e['availability_start'] = 'FIELD_REQUIRED';
  } else if ((storedStart == null || !_sameDay(start, storedStart)) && _before(start, today)) {
    e['availability_start'] = 'START_IN_PAST';
  }
  if (end == null) {
    e['availability_end'] = 'FIELD_REQUIRED';
  } else if (start != null && _before(end, start)) {
    e['availability_end'] = 'VALUE_OUT_OF_RANGE'; // end on or after start: same day allowed (FR-DCM-02, Q-20)
  } else if (_before(end, today)) {
    e['availability_end'] = 'START_IN_PAST';
  } else if (food && i.expiryDate != null && _before(i.expiryDate!, end)) {
    e['availability_end'] = 'VALUE_OUT_OF_RANGE'; // food: end on or before expiry (02.9)
  }

  if ((i.notes ?? '').trim().length > 500) e['notes'] = 'LENGTH_INVALID';
  final address = i.pickupAddress.trim();
  if (address.isEmpty) {
    e['pickup_address_text'] = 'FIELD_REQUIRED';
  } else if (address.length > 200) {
    e['pickup_address_text'] = 'LENGTH_INVALID';
  }
  if (i.pickupLatitude == null || i.pickupLongitude == null) e['pickup_latitude'] = 'FIELD_REQUIRED';

  final w = i.windows;
  if (w.isEmpty) {
    e['collection_windows'] = 'FIELD_REQUIRED';
  } else if (w.length > 10) {
    e['collection_windows'] = 'VALUE_OUT_OF_RANGE';
  }
  for (var k = 0; k < w.length && k < 10; k++) {
    final win = w[k];
    final path = 'collection_windows[$k]';
    if (start != null && end != null && (_before(win.date, start) || _before(end, win.date))) {
      e['$path.date'] = 'VALUE_OUT_OF_RANGE';
    }
    if (win.endMinutes <= win.startMinutes) {
      e['$path.end_time'] = 'VALUE_OUT_OF_RANGE';
      continue;
    }
    final unchanged = existingWindows.any((x) => x.sameAs(win));
    final ended = _before(win.date, today) || (_sameDay(win.date, today) && win.endMinutes <= now.minute);
    if (!unchanged && ended) {
      e[path] = 'START_IN_PAST';
      continue;
    }
    for (var j = 0; j < k; j++) {
      final o = w[j];
      if (_sameDay(o.date, win.date) && win.startMinutes < o.endMinutes && o.startMinutes < win.endMinutes) {
        e[path] = 'VALUE_OUT_OF_RANGE'; // overlaps an earlier window (touching is allowed)
        break;
      }
    }
  }
  return e;
}

/// The effective status (GR-09): a stored AVAILABLE past its end date (Amman) is EXPIRED.
OfferStatus effectiveStatus(OfferStatus stored, DateTime availabilityEnd, DateTime nowUtc) =>
    stored == OfferStatus.available && _before(availabilityEnd, ammanNow(nowUtc).today) ? OfferStatus.expired : stored;
