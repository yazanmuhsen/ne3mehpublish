import '../../../core/api/api_exception.dart';
import '../../../core/validation.dart';
import '../../auth/data/models.dart';
import '../../dcm/data/models.dart';
import '../../dcm/data/offer_rules.dart' show ammanNow;
import '../../ovam/data/mock_backend.dart';
import '../../ovam/data/models.dart' show PageResult, StatusHistoryEntry;
import 'models.dart';
import 'request_rules.dart';

/// In-memory stand-in for the module 2.4 backend (docs/contracts/cnm.md), on the shared [MockBackend].
class MockRequestStore {
  MockRequestStore(this.backend, {bool seed = true}) {
    if (seed) _seed();
  }

  final MockBackend backend;
  final Map<String, _Req> _requests = {};
  int _ids = 1;

  String _id(String p) => 'mock-$p-${_ids++}';

  Account _receiver() {
    final me = backend.me();
    if (me.isAdmin || me.orgType != OrgType.receiver) throw const ApiException('FORBIDDEN', statusCode: 403);
    if (me.status != AccountStatus.approved) throw const ApiException('ACCOUNT_NOT_APPROVED', statusCode: 403);
    return me;
  }

  _Req _owned(String id) {
    final me = _receiver();
    final r = _requests[id];
    if (r == null || r.ownerId != me.id) throw const ApiException('NOT_FOUND', statusCode: 404);
    return r;
  }

  _Req _readable(String id) {
    final me = backend.me();
    if (me.isAdmin) return _requests[id] ?? (throw const ApiException('NOT_FOUND', statusCode: 404));
    return _owned(id);
  }

  RequestStatus _effective(_Req r) => effectiveRequestStatus(r.status, r.input.openUntil!, backend.now);

  static double _n(String s) => double.tryParse(s.trim()) ?? 0;
  static String _q(double v) => v.toStringAsFixed(2);

  double _matched(_Req r) => r.ledger.where((e) => e.state != 'RELEASED').fold(0.0, (a, e) => a + _n(e.counted));

  DonationRequest _view(_Req r, {required bool owner}) {
    final status = _effective(r);
    final q = _n(r.input.quantity);
    final m = _matched(r);
    return DonationRequest(
      id: r.id,
      ownerId: r.ownerId,
      status: status,
      version: r.version,
      itemName: (r.input.itemName ?? '').trim().isEmpty ? null : r.input.itemName!.trim(),
      category: r.input.category!,
      quantity: _q(q),
      unit: r.input.unit!,
      matched: _q(m),
      remaining: _q(q - m),
      urgency: r.input.urgency,
      neededBy: r.input.neededBy,
      openUntil: r.input.openUntil!,
      notes: (r.input.notes ?? '').trim().isEmpty ? null : r.input.notes!.trim(),
      address: r.input.address.trim(),
      latitude: r.input.latitude,
      longitude: r.input.longitude,
      handling: r.input.handling,
      windows: r.windows,
      matches: r.ledger.reversed.toList(),
      pendingProposals: 0, // P6 until module 2.5
      allowedActions: owner
          ? {
              if (status == RequestStatus.open) RequestAction.edit,
              if (status == RequestStatus.open || status == RequestStatus.matched) RequestAction.close,
            }
          : const {},
      createdAt: r.createdAt,
    );
  }

  void _validate(RequestInput input, {DonationRequest? stored}) {
    final errors = validateRequest(input, nowUtc: backend.now, stored: stored);
    if (errors.isNotEmpty) {
      throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: [for (final e in errors.entries) FieldError(e.key, e.value)]);
    }
  }

  // ---------------------------------------------------------------------------------------- endpoints

  DonationRequest create(RequestInput input, String clientRequestId) {
    final me = _receiver();
    final repeat = _requests.values.where((r) => r.ownerId == me.id && r.crid == clientRequestId).firstOrNull;
    if (repeat != null) return _view(repeat, owner: true);
    _validate(input);
    final r = _Req(id: _id('request'), ownerId: me.id, crid: clientRequestId, input: input,
        windows: [for (final w in input.windows) w.withId(_id('win'))], createdAt: backend.now);
    r.statusLog.add(StatusHistoryEntry(event: 'CREATED', toStatus: 'OPEN', actorType: 'ORGANIZATION', actorName: me.name, at: backend.now));
    _requests[r.id] = r;
    return _view(r, owner: true);
  }

  PageResult<RequestListItem> mine({RequestStatus? status, int page = 1}) {
    final me = _receiver();
    final rows = _requests.values.where((r) => r.ownerId == me.id).where((r) => status == null || _effective(r) == status).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final items = [
      for (final r in rows.skip((page - 1) * 20).take(20))
        () {
          final v = _view(r, owner: true);
          return RequestListItem(id: v.id, itemName: v.itemName, category: v.category, quantity: v.quantity, remaining: v.remaining,
              unit: v.unit, urgency: v.urgency, status: v.status, openUntil: v.openUntil, createdAt: v.createdAt);
        }(),
    ];
    return PageResult(items: items, page: page, total: rows.length);
  }

  DonationRequest get(String id) {
    final r = _readable(id);
    return _view(r, owner: r.ownerId == backend.currentId);
  }

  RequestChange update(String id, int expectedVersion, RequestInput input) {
    final me = _receiver();
    final r = _owned(id);
    final status = _effective(r);
    if (status != RequestStatus.open) throw ApiException('INVALID_STATUS', statusCode: 409, currentStatus: status.api);
    if (expectedVersion != r.version) throw ApiException('REQUEST_CHANGED', statusCode: 409, currentVersion: r.version);
    final before = _view(r, owner: true);
    _validate(input, stored: before);
    final changes = _diff(before, input);
    if (changes.isEmpty) return RequestChange(request: before);
    r.input = input;
    r.windows = [for (final w in input.windows) r.windows.where((x) => x.sameAs(w)).firstOrNull ?? w.withId(_id('win'))];
    r.version++;
    r.editLog.add(EditEntry(at: backend.now, actorType: 'ORGANIZATION', actorName: me.name, changes: changes));
    final m = _matched(r);
    if (m > 0 && (_n(input.quantity) - m).abs() < 0.001) {
      r.status = RequestStatus.matched; // T3: quantity edited down to matched
      r.statusLog.add(StatusHistoryEntry(event: 'QUANTITY_EDITED_TO_MATCHED', fromStatus: 'OPEN', toStatus: 'MATCHED',
          actorType: 'ORGANIZATION', actorName: me.name, at: backend.now));
    }
    return RequestChange(request: _view(r, owner: true));
  }

  RequestChange close(String id, String? reason) {
    final me = _receiver();
    final r = _owned(id);
    final status = _effective(r);
    if (status != RequestStatus.open && status != RequestStatus.matched) {
      throw ApiException('INVALID_STATUS', statusCode: 409, currentStatus: status.api);
    }
    final code = Validators.optionalReason(reason);
    if (code != null) throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: [FieldError('reason', code)]);
    final trimmed = (reason ?? '').trim().isEmpty ? null : reason!.trim();
    r.status = RequestStatus.closed;
    r.statusLog.add(StatusHistoryEntry(event: 'CLOSED', fromStatus: status.api, toStatus: 'CLOSED', actorType: 'ORGANIZATION',
        actorName: me.name, reason: trimmed, at: backend.now));
    return RequestChange(request: _view(r, owner: true));
  }

  OfferHistory history(String id) {
    final r = _readable(id);
    return OfferHistory(statusHistory: r.statusLog.reversed.toList(), editHistory: r.editLog.reversed.toList());
  }

  // ---------------------------------------------------------------------------------------- test hooks

  DonationRequest request(String id) => _view(_requests[id]!, owner: true);

  // ---------------------------------------------------------------------------------------- helpers

  static String _windowsText(List<OfferWindow> ws) => ws.map((w) => '${formatApiDate(w.date)} ${w.start}–${w.end}').join('; ');

  List<FieldChange> _diff(DonationRequest b, RequestInput a) {
    String? d(DateTime? x) => x == null ? null : formatApiDate(x);
    final pairs = <String, (String?, String?)>{
      'item_name': (b.itemName, (a.itemName ?? '').trim().isEmpty ? null : a.itemName!.trim()),
      'category': (b.category.api, a.category?.api),
      'quantity': (b.quantity, _q(_n(a.quantity))),
      'unit': (b.unit.api, a.unit?.api),
      'urgency': (b.urgency.api, a.urgency.api),
      'needed_by': (d(b.neededBy), d(a.neededBy)),
      'open_until': (d(b.openUntil), d(a.openUntil)),
      'notes': (b.notes, (a.notes ?? '').trim().isEmpty ? null : a.notes!.trim()),
      'address_text': (b.address, a.address.trim()),
      'latitude': ('${b.latitude}', '${a.latitude}'),
      'longitude': ('${b.longitude}', '${a.longitude}'),
      'handling_required': ('${b.handling.toJson()}', '${a.handling.toJson()}'),
      'collection_windows': (_windowsText(b.windows), _windowsText(a.windows)),
    };
    return [for (final e in pairs.entries) if (e.value.$1 != e.value.$2) FieldChange(field: e.key, oldValue: e.value.$1, newValue: e.value.$2)];
  }

  void _seed() {
    final today = ammanNow(backend.now).today;
    DateTime day(int n) => today.add(Duration(days: n));
    const address = 'شارع الجامعة 45، عمّان';
    _Req add(String id, RequestInput input, RequestStatus status, int ageDays, {List<LedgerEntry> ledger = const [], String? closeReason}) {
      final created = backend.now.subtract(Duration(days: ageDays));
      final owner = backend.view('mock-3');
      final r = _Req(id: id, ownerId: 'mock-3', crid: 'seed-$id', input: input,
          windows: [for (var k = 0; k < input.windows.length; k++) input.windows[k].withId('$id-w$k')], createdAt: created)
        ..status = status
        ..ledger.addAll(ledger);
      r.statusLog.add(StatusHistoryEntry(event: 'CREATED', toStatus: 'OPEN', actorType: 'ORGANIZATION', actorName: owner.name, at: created));
      if (status == RequestStatus.matched) {
        r.statusLog.add(StatusHistoryEntry(event: 'FULLY_MATCHED', fromStatus: 'OPEN', toStatus: 'MATCHED', actorType: 'ORGANIZATION',
            actorName: 'مطعم الياسمين', at: created.add(const Duration(hours: 4))));
      }
      if (status == RequestStatus.closed) {
        r.statusLog.add(StatusHistoryEntry(event: 'CLOSED', fromStatus: 'OPEN', toStatus: 'CLOSED', actorType: 'ORGANIZATION',
            actorName: owner.name, reason: closeReason, at: created.add(const Duration(hours: 6))));
      }
      _requests[id] = r;
      return r;
    }

    add('mock-request-1', RequestInput(
      itemName: 'أرز', category: OfferCategory.packagedFood, quantity: '8', unit: OfferUnit.kg, urgency: Urgency.high,
      neededBy: day(5), openUntil: day(3), address: address, latitude: 32.0136, longitude: 35.8711,
      handling: const HandlingRequired(sealedPackaging: true),
      windows: [OfferWindow(date: day(2), start: '10:00', end: '12:00')],
    ), RequestStatus.open, 1, ledger: const [
      LedgerEntry(matchId: 'mock-match-9', offerId: 'mock-offer-9', offerQuantity: '6.00', offerUnit: OfferUnit.kg, counted: '6.00', state: 'CONFIRMED'),
    ]);
    add('mock-request-2', RequestInput(
      itemName: 'بطانيات', category: OfferCategory.clothing, quantity: '25', unit: OfferUnit.pieces, urgency: Urgency.medium,
      openUntil: day(6), address: address, latitude: 32.0136, longitude: 35.8711,
      windows: [OfferWindow(date: day(3), start: '13:00', end: '15:00')],
    ), RequestStatus.matched, 2, ledger: const [
      LedgerEntry(matchId: 'mock-match-3', offerId: 'mock-offer-3', offerQuantity: '25.00', offerUnit: OfferUnit.pieces, counted: '25.00', state: 'CONFIRMED'),
    ]);
    add('mock-request-3', RequestInput(
      itemName: 'حليب أطفال', category: OfferCategory.packagedFood, quantity: '20', unit: OfferUnit.boxes,
      openUntil: day(8), address: address, latitude: 32.0136, longitude: 35.8711,
      windows: [OfferWindow(date: day(4), start: '09:00', end: '10:00')],
    ), RequestStatus.closed, 5, closeReason: 'وصلنا تبرع مباشر');
    add('mock-request-4', RequestInput(
      itemName: 'خضار طازجة', category: OfferCategory.freshProduce, quantity: '30', unit: OfferUnit.kg,
      openUntil: day(-1), address: address, latitude: 32.0136, longitude: 35.8711,
      windows: [OfferWindow(date: day(-2), start: '09:00', end: '11:00')],
    ), RequestStatus.open, 4); // stored OPEN, effectively EXPIRED
  }
}

class _Req {
  _Req({required this.id, required this.ownerId, required this.crid, required this.input, required this.windows, required this.createdAt});

  final String id;
  final String ownerId;
  final String crid;
  RequestInput input;
  List<OfferWindow> windows;
  RequestStatus status = RequestStatus.open;
  int version = 1;
  final DateTime createdAt;
  final List<LedgerEntry> ledger = [];
  final List<StatusHistoryEntry> statusLog = [];
  final List<EditEntry> editLog = [];
}
