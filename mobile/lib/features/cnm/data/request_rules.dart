import '../../dcm/data/models.dart';
import '../../dcm/data/offer_rules.dart' show ammanNow, parseQuantity;
import 'models.dart';

bool _before(DateTime a, DateTime b) => DateTime(a.year, a.month, a.day).isBefore(DateTime(b.year, b.month, b.day));
bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// FR-CNM-02/03/06, PFR-CNM-03 and Part I §5, field path → field code (docs/contracts/cnm.md).
/// [stored] is the stored request on edit (locks, matched quantity, unchanged dates and windows).
Map<String, String> validateRequest(RequestInput i, {required DateTime nowUtc, DonationRequest? stored}) {
  final now = ammanNow(nowUtc);
  final today = now.today;
  final e = <String, String>{};

  final name = (i.itemName ?? '').trim();
  if (name.isNotEmpty && (name.length < 2 || name.length > 100)) e['item_name'] = 'LENGTH_INVALID';
  if (i.category == null) e['category'] = 'FIELD_REQUIRED';
  if (i.unit == null) e['unit'] = 'FIELD_REQUIRED';
  final q = parseQuantity(i.quantity, i.unit);
  if (q.code != null) e['quantity'] = q.code!;

  if (stored != null && stored.hasConfirmedMatch) {
    if (name != (stored.itemName ?? '')) e['item_name'] = 'FIELD_LOCKED';
    if (i.category != stored.category) e['category'] = 'FIELD_LOCKED';
    if (i.unit != stored.unit) e['unit'] = 'FIELD_LOCKED';
    final matched = double.tryParse(stored.matched) ?? 0;
    if (q.code == null && q.value! < matched) e['quantity'] = 'QUANTITY_BELOW_MATCHED';
  }

  final needed = i.neededBy;
  if (needed == null) {
    if (i.urgency == Urgency.high) e['needed_by'] = 'FIELD_REQUIRED';
  } else if (!(stored != null && stored.neededBy != null && _sameDay(stored.neededBy!, needed)) && _before(needed, today)) {
    e['needed_by'] = 'START_IN_PAST';
  }
  final until = i.openUntil;
  if (until == null) {
    e['open_until'] = 'FIELD_REQUIRED';
  } else if (!(stored != null && _sameDay(stored.openUntil, until)) && _before(until, today)) {
    e['open_until'] = 'START_IN_PAST';
  } else if (needed != null && _before(needed, until)) {
    e['open_until'] = 'VALUE_OUT_OF_RANGE'; // on or before the needed-by date (FR-CNM-06)
  }

  if ((i.notes ?? '').trim().length > 500) e['notes'] = 'LENGTH_INVALID';
  final address = i.address.trim();
  if (address.isEmpty) {
    e['address_text'] = 'FIELD_REQUIRED';
  } else if (address.length > 200) {
    e['address_text'] = 'LENGTH_INVALID';
  }
  if (i.latitude == null || i.longitude == null) e['latitude'] = 'FIELD_REQUIRED';

  final w = i.windows;
  if (w.isEmpty) {
    e['collection_windows'] = 'FIELD_REQUIRED';
  } else if (w.length > 10) {
    e['collection_windows'] = 'VALUE_OUT_OF_RANGE';
  }
  final existing = stored?.windows ?? const <OfferWindow>[];
  for (var k = 0; k < w.length && k < 10; k++) {
    final win = w[k];
    final path = 'collection_windows[$k]';
    if (needed != null && _before(needed, win.date)) e['$path.date'] = 'VALUE_OUT_OF_RANGE'; // none after needed-by
    if (win.endMinutes <= win.startMinutes) {
      e['$path.end_time'] = 'VALUE_OUT_OF_RANGE';
      continue;
    }
    final unchanged = existing.any((x) => x.sameAs(win));
    final ended = _before(win.date, today) || (_sameDay(win.date, today) && win.endMinutes <= now.minute);
    if (!unchanged && ended) {
      e[path] = 'START_IN_PAST';
      continue;
    }
    for (var j = 0; j < k; j++) {
      final o = w[j];
      if (_sameDay(o.date, win.date) && win.startMinutes < o.endMinutes && o.startMinutes < win.endMinutes) {
        e[path] = 'VALUE_OUT_OF_RANGE';
        break;
      }
    }
  }
  return e;
}

/// GR-09: a stored OPEN request past its open-until date (Amman) is EXPIRED.
RequestStatus effectiveRequestStatus(RequestStatus stored, DateTime openUntil, DateTime nowUtc) =>
    stored == RequestStatus.open && _before(openUntil, ammanNow(nowUtc).today) ? RequestStatus.expired : stored;
