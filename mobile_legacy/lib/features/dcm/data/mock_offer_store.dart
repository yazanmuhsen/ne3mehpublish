import '../../../core/api/api_exception.dart';
import '../../../core/validation.dart';
import '../../auth/data/models.dart';
import '../../ovam/data/mock_backend.dart';
import '../../ovam/data/models.dart' show DownloadedFile, PageResult, PickedFile, StatusHistoryEntry;
import 'models.dart';
import 'offer_rules.dart';

/// In-memory stand-in for the module 2.2 backend (docs/contracts/dcm.md), on top of the shared
/// [MockBackend] (session, accounts, clock). Same rules as the server: effective expiry (GR-09),
/// idempotent create, expected_version, no-op edits, photo limit, history.
class MockOfferStore {
  MockOfferStore(this.backend, {bool seed = true}) {
    if (seed) _seed();
  }

  final MockBackend backend;
  final Map<String, _OfferRecord> _offers = {};
  final Map<String, DownloadedFile> _photoFiles = {};
  int _ids = 1;

  String _id(String prefix) => 'mock-$prefix-${_ids++}';

  // ---------------------------------------------------------------------------------------- access

  Account _donor() {
    final me = backend.me();
    if (me.isAdmin || me.orgType != OrgType.donator) throw const ApiException('FORBIDDEN', statusCode: 403);
    if (me.status != AccountStatus.approved) throw const ApiException('ACCOUNT_NOT_APPROVED', statusCode: 403);
    return me;
  }

  _OfferRecord _owned(String id) {
    final me = _donor();
    final r = _offers[id];
    if (r == null || r.ownerId != me.id || r.status == OfferStatus.draft) throw const ApiException('NOT_FOUND', statusCode: 404);
    return r;
  }

  _OfferRecord _readable(String id) {
    final me = backend.me();
    if (me.isAdmin) {
      final r = _offers[id];
      if (r == null || r.status == OfferStatus.draft) throw const ApiException('NOT_FOUND', statusCode: 404);
      return r;
    }
    return _owned(id);
  }

  OfferStatus _effective(_OfferRecord r) => effectiveStatus(r.status, r.availabilityEnd, backend.now);

  Never _invalid(OfferStatus current) => throw ApiException('INVALID_STATUS', statusCode: 409, currentStatus: current.api);

  void _validate(OfferInput input, {List<OfferWindow> existing = const [], DateTime? storedStart}) {
    final errors = validateOffer(input, nowUtc: backend.now, existingWindows: existing, storedStart: storedStart);
    if (errors.isNotEmpty) {
      throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: [for (final e in errors.entries) FieldError(e.key, e.value)]);
    }
  }

  Offer _view(_OfferRecord r, {required bool owner}) {
    final status = _effective(r);
    final available = status == OfferStatus.available;
    return Offer(
      id: r.id,
      ownerId: r.ownerId,
      status: status,
      origin: r.origin,
      version: r.version,
      itemName: r.input.itemName.trim(),
      category: r.input.category!,
      quantity: _qty(r.input.quantity),
      unit: r.input.unit!,
      expiryDate: r.input.category!.isFood ? r.input.expiryDate : null,
      availabilityStart: r.input.availabilityStart!,
      availabilityEnd: r.availabilityEnd,
      notes: (r.input.notes ?? '').trim().isEmpty ? null : r.input.notes!.trim(),
      pickupAddress: r.input.pickupAddress.trim(),
      pickupLatitude: r.input.pickupLatitude,
      pickupLongitude: r.input.pickupLongitude,
      handling: r.input.handling,
      windows: r.windows,
      photos: [for (final p in r.photos) OfferPhoto(id: p, url: 'mock://offer-photo/$p')],
      pendingProposals: 0, // P6 until module 2.5
      allowedActions: owner
          ? {
              if (available) ...[OfferAction.edit, OfferAction.addPhoto, OfferAction.removePhoto],
              if (available || status == OfferStatus.matched) OfferAction.cancel,
            }
          : const {},
      createdAt: r.createdAt,
      updatedAt: r.updatedAt,
    );
  }

  static String _qty(String text) {
    final v = double.parse(text.trim().isEmpty ? '0' : text.trim());
    return v.toStringAsFixed(2);
  }

  // ---------------------------------------------------------------------------------------- endpoints

  Offer create(OfferInput input, String clientRequestId) {
    final me = _donor();
    final repeat = _offers.values.where((r) => r.ownerId == me.id && r.clientRequestId == clientRequestId).firstOrNull;
    if (repeat != null) return _view(repeat, owner: true); // GR-08
    _validate(input);
    final id = _id('offer');
    final r = _OfferRecord(
      id: id,
      ownerId: me.id,
      clientRequestId: clientRequestId,
      input: input,
      windows: [for (final w in input.windows) w.withId(_id('win'))],
      createdAt: backend.now,
    );
    r.statusLog.add(StatusHistoryEntry(event: 'CREATED', toStatus: 'AVAILABLE', actorType: 'ORGANIZATION', actorName: me.name, at: backend.now));
    _offers[id] = r;
    return _view(r, owner: true);
  }

  PageResult<OfferListItem> mine({OfferStatus? status, int page = 1}) {
    final me = _donor();
    final rows = _offers.values.where((r) => r.ownerId == me.id && r.status != OfferStatus.draft)
        .where((r) => status == null || _effective(r) == status).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final items = [
      for (final r in rows.skip((page - 1) * 20).take(20))
        OfferListItem(
          id: r.id,
          itemName: r.input.itemName.trim(),
          quantity: _qty(r.input.quantity),
          unit: r.input.unit!,
          category: r.input.category!,
          status: _effective(r),
          availabilityEnd: r.availabilityEnd,
          firstPhotoUrl: r.photos.isEmpty ? null : 'mock://offer-photo/${r.photos.first}',
          createdAt: r.createdAt,
        ),
    ];
    return PageResult(items: items, page: page, total: rows.length);
  }

  Offer get(String id) {
    final r = _readable(id);
    return _view(r, owner: r.ownerId == backend.currentId);
  }

  OfferChange update(String id, int expectedVersion, OfferInput input) {
    final me = _donor();
    final r = _owned(id);
    final status = _effective(r);
    if (status != OfferStatus.available) _invalid(status);
    if (expectedVersion != r.version) {
      throw ApiException('OFFER_CHANGED', statusCode: 409, currentVersion: r.version);
    }
    _validate(input, existing: r.windows, storedStart: r.input.availabilityStart);
    final before = _view(r, owner: true);
    final changes = _diff(before, input);
    if (changes.isEmpty) return OfferChange(offer: before); // GR-08: a no-op changes nothing
    r.input = input;
    r.windows = [
      for (final w in input.windows) r.windows.where((x) => x.sameAs(w)).firstOrNull ?? w.withId(_id('win')),
    ];
    r.version++;
    r.updatedAt = backend.now;
    r.editLog.add(EditEntry(at: backend.now, actorType: 'ORGANIZATION', actorName: me.name, changes: changes));
    return OfferChange(offer: _view(r, owner: true)); // P2 cancels nothing until module 2.5
  }

  OfferChange cancel(String id, String? reason) {
    final me = _donor();
    final r = _owned(id);
    final status = _effective(r);
    if (status != OfferStatus.available && status != OfferStatus.matched) _invalid(status);
    final code = Validators.optionalReason(reason);
    if (code != null) throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: [FieldError('reason', code)]);
    final trimmed = (reason ?? '').trim().isEmpty ? null : reason!.trim();
    r.status = OfferStatus.cancelled;
    r.updatedAt = backend.now;
    r.statusLog.add(StatusHistoryEntry(
      event: 'CANCELLED', fromStatus: status.api, toStatus: 'CANCELLED', actorType: 'ORGANIZATION', actorName: me.name,
      reason: trimmed, at: backend.now,
    ));
    return OfferChange(offer: _view(r, owner: true), matchCancelled: status == OfferStatus.matched);
  }

  OfferPhoto addPhoto(String id, PickedFile file) {
    final me = _donor();
    final r = _owned(id);
    final status = _effective(r);
    if (status != OfferStatus.available) _invalid(status);
    if (r.photos.length >= 5) throw const ApiException('PHOTO_LIMIT_REACHED', statusCode: 409);
    final type = FileRules.sniff(file.bytes.take(8).toList());
    if (file.size > FileRules.maxBytes) throw const ApiException('FILE_TOO_LARGE', statusCode: 413);
    if (type != 'image/jpeg' && type != 'image/png') throw const ApiException('FILE_TYPE_NOT_ALLOWED', statusCode: 415);
    final pid = _id('photo');
    r.photos.add(pid);
    _photoFiles[pid] = DownloadedFile(bytes: file.bytes, contentType: type!);
    r.editLog.add(EditEntry(at: backend.now, actorType: 'ORGANIZATION', actorName: me.name,
        changes: [FieldChange(field: 'photo', newValue: pid)]));
    return OfferPhoto(id: pid, url: 'mock://offer-photo/$pid');
  }

  void removePhoto(String id, String photoId) {
    final me = _donor();
    final r = _owned(id);
    if (!r.photos.contains(photoId)) throw const ApiException('NOT_FOUND', statusCode: 404);
    final status = _effective(r);
    if (status != OfferStatus.available) _invalid(status);
    r.photos.remove(photoId);
    r.editLog.add(EditEntry(at: backend.now, actorType: 'ORGANIZATION', actorName: me.name,
        changes: [FieldChange(field: 'photo', oldValue: photoId)]));
  }

  DownloadedFile photo(String url) {
    backend.me();
    return _photoFiles[url.split('/').last] ?? (throw const ApiException('NOT_FOUND', statusCode: 404));
  }

  OfferHistory history(String id) {
    final r = _readable(id);
    return OfferHistory(statusHistory: r.statusLog.reversed.toList(), editHistory: r.editLog.reversed.toList());
  }

  /// Module 2.3 confirmDraft (T3): the Draft becomes an AVAILABLE offer with the same id. The caller
  /// (MockExtractionStore) has already checked ownership and version; the creation rules run here.
  Offer publishDraft(String id, OfferInput input) {
    final me = _donor();
    _validate(input);
    final r = _OfferRecord(
      id: id,
      ownerId: me.id,
      clientRequestId: 'draft-$id',
      input: input,
      windows: [for (final w in input.windows) w.withId(_id('win'))],
      createdAt: backend.now,
    )..origin = 'AI';
    r.statusLog.add(StatusHistoryEntry(event: 'CONFIRMED_FROM_DRAFT', fromStatus: 'DRAFT', toStatus: 'AVAILABLE',
        actorType: 'ORGANIZATION', actorName: me.name, at: backend.now));
    _offers[id] = r;
    return _view(r, owner: true);
  }

  // ---------------------------------------------------------------------------------------- test / demo hooks

  Offer offer(String id) => _view(_offers[id]!, owner: true);

  /// Simulates module 2.5 matching the offer (T5).
  void markMatched(String id) => _offers[id]!.status = OfferStatus.matched;

  // ---------------------------------------------------------------------------------------- helpers

  static String _windowsText(List<OfferWindow> ws) =>
      ws.map((w) => '${formatApiDate(w.date)} ${w.start}–${w.end}').join('; ');

  List<FieldChange> _diff(Offer before, OfferInput after) {
    final b = before.toInput();
    final pairs = <String, (String?, String?)>{
      'item_name': (b.itemName, after.itemName.trim()),
      'category': (b.category?.api, after.category?.api),
      'quantity': (_qty(b.quantity), _qty(after.quantity)),
      'unit': (b.unit?.api, after.unit?.api),
      'expiry_date': (
        b.expiryDate == null ? null : formatApiDate(b.expiryDate!),
        (after.category?.isFood ?? false) && after.expiryDate != null ? formatApiDate(after.expiryDate!) : null,
      ),
      'availability_start': (formatApiDate(b.availabilityStart!), formatApiDate(after.availabilityStart!)),
      'availability_end': (formatApiDate(b.availabilityEnd!), formatApiDate(after.availabilityEnd!)),
      'notes': (b.notes, (after.notes ?? '').trim().isEmpty ? null : after.notes!.trim()),
      'pickup_address_text': (b.pickupAddress, after.pickupAddress.trim()),
      'pickup_latitude': ('${b.pickupLatitude}', '${after.pickupLatitude}'),
      'pickup_longitude': ('${b.pickupLongitude}', '${after.pickupLongitude}'),
      'handling': ('${b.handling.toJson()}', '${after.handling.toJson()}'),
      'collection_windows': (_windowsText(b.windows), _windowsText(after.windows)),
    };
    return [
      for (final e in pairs.entries)
        if (e.value.$1 != e.value.$2) FieldChange(field: e.key, oldValue: e.value.$1, newValue: e.value.$2),
    ];
  }

  void _seed() {
    final today = ammanNow(backend.now).today;
    DateTime day(int n) => today.add(Duration(days: n));
    _OfferRecord add(String id, String owner, OfferInput input, OfferStatus status, int ageDays, {String? cancelReason}) {
      final created = backend.now.subtract(Duration(days: ageDays));
      final r = _OfferRecord(
        id: id, ownerId: owner, clientRequestId: 'seed-$id', input: input,
        windows: [for (var k = 0; k < input.windows.length; k++) input.windows[k].withId('$id-w$k')], createdAt: created,
      )..status = status;
      final owner_ = backend.view(owner);
      r.statusLog.add(StatusHistoryEntry(event: 'CREATED', toStatus: 'AVAILABLE', actorType: 'ORGANIZATION', actorName: owner_.name, at: created));
      if (status == OfferStatus.cancelled) {
        r.statusLog.add(StatusHistoryEntry(event: 'CANCELLED', fromStatus: 'AVAILABLE', toStatus: 'CANCELLED', actorType: 'ORGANIZATION',
            actorName: owner_.name, reason: cancelReason, at: created.add(const Duration(hours: 5))));
      }
      if (status == OfferStatus.matched) {
        r.statusLog.add(StatusHistoryEntry(event: 'MATCHED', fromStatus: 'AVAILABLE', toStatus: 'MATCHED', actorType: 'ORGANIZATION',
            actorName: 'جمعية الخير الخيرية', at: created.add(const Duration(hours: 3))));
      }
      _offers[id] = r;
      return r;
    }

    const pickup = 'شارع الرينبو 12، جبل عمّان';
    add('mock-offer-1', 'mock-2', OfferInput(
      itemName: 'وجبات أرز ودجاج', category: OfferCategory.cookedFood, quantity: '40', unit: OfferUnit.pieces,
      expiryDate: day(3), availabilityStart: day(0), availabilityEnd: day(2), notes: 'معبأة في علب من 10',
      pickupAddress: pickup, pickupLatitude: 31.9515, pickupLongitude: 35.9239,
      handling: const OfferHandling(refrigerated: true, fitsPassengerCar: true),
      windows: [OfferWindow(date: day(1), start: '10:00', end: '12:00'), OfferWindow(date: day(2), start: '16:00', end: '18:30')],
    ), OfferStatus.available, 0);
    add('mock-offer-2', 'mock-2', OfferInput(
      itemName: 'خبز عربي', category: OfferCategory.packagedFood, quantity: '12.5', unit: OfferUnit.kg,
      expiryDate: day(-1), availabilityStart: day(-3), availabilityEnd: day(-1),
      pickupAddress: pickup, pickupLatitude: 31.9515, pickupLongitude: 35.9239,
      windows: [OfferWindow(date: day(-2), start: '09:00', end: '11:00')],
    ), OfferStatus.available, 3); // stored AVAILABLE, effectively EXPIRED (GR-09)
    add('mock-offer-3', 'mock-2', OfferInput(
      itemName: 'بطانيات شتوية', category: OfferCategory.clothing, quantity: '25', unit: OfferUnit.pieces,
      availabilityStart: day(0), availabilityEnd: day(5),
      pickupAddress: pickup, pickupLatitude: 31.9515, pickupLongitude: 35.9239,
      windows: [OfferWindow(date: day(3), start: '13:00', end: '15:00')],
    ), OfferStatus.matched, 2);
    add('mock-offer-4', 'mock-2', OfferInput(
      itemName: 'معلبات حمص', category: OfferCategory.packagedFood, quantity: '30', unit: OfferUnit.boxes,
      expiryDate: day(60), availabilityStart: day(0), availabilityEnd: day(10),
      pickupAddress: pickup, pickupLatitude: 31.9515, pickupLongitude: 35.9239,
      windows: [OfferWindow(date: day(4), start: '10:00', end: '11:00')],
    ), OfferStatus.cancelled, 6, cancelReason: 'تم التبرع بها مباشرة لجمعية قريبة');
  }
}

class _OfferRecord {
  _OfferRecord({
    required this.id,
    required this.ownerId,
    required this.clientRequestId,
    required this.input,
    required this.windows,
    required this.createdAt,
  });

  final String id;
  final String ownerId;
  final String clientRequestId;
  OfferInput input;
  List<OfferWindow> windows;
  OfferStatus status = OfferStatus.available;
  String origin = 'MANUAL';
  int version = 1;
  final DateTime createdAt;
  DateTime? updatedAt;
  final List<String> photos = [];
  final List<StatusHistoryEntry> statusLog = [];
  final List<EditEntry> editLog = [];

  DateTime get availabilityEnd => input.availabilityEnd!;
}
