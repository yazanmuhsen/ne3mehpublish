import '../../../core/api/api_exception.dart';
import '../../auth/data/models.dart';
import '../../dcm/data/mock_offer_store.dart';
import '../../dcm/data/models.dart';
import '../../dcm/data/offer_rules.dart';
import '../../ovam/data/mock_backend.dart';
import '../../ovam/data/models.dart' show PageResult;
import 'models.dart';

/// In-memory stand-in for module 2.3 (docs/contracts/aidie.md) on the shared [MockBackend].
///
/// The "worker" is simulated: a PROCESSING extraction is processed on the first read at least
/// [processingTime] after it was accepted (tests call [process] directly). The fake extractor
/// understands simple "20 kg rice and 3 boxes of milk expiring 2026-12-01" style text, enough
/// for the demo; the real extraction is the backend's.
class MockExtractionStore {
  MockExtractionStore(this.backend, this.offers, {bool seed = true, this.processingTime = const Duration(seconds: 1)}) {
    if (seed) _seed();
  }

  final MockBackend backend;
  final MockOfferStore offers;
  final Duration processingTime;
  final Map<String, _Ex> _ex = {};
  final Map<String, _Draft> _drafts = {};
  int _ids = 1;

  /// Test hook: the next processing fails with this code.
  FailureCode? nextFailure;

  String _id(String p) => 'mock-$p-${_ids++}';

  Account _donor() {
    final me = backend.me();
    if (me.isAdmin || me.orgType != OrgType.donator) throw const ApiException('FORBIDDEN', statusCode: 403);
    if (me.status != AccountStatus.approved) throw const ApiException('ACCOUNT_NOT_APPROVED', statusCode: 403);
    return me;
  }

  _Ex _ownedEx(String id) {
    final me = _donor();
    final e = _ex[id];
    if (e == null || e.ownerId != me.id) throw const ApiException('NOT_FOUND', statusCode: 404);
    _maybeProcess(e);
    return e;
  }

  _Draft _ownedDraft(String id) {
    final me = _donor();
    final d = _drafts[id];
    if (d == null || _ex[d.extractionId]?.ownerId != me.id) throw const ApiException('NOT_FOUND', statusCode: 404);
    return d;
  }

  void _maybeProcess(_Ex e) {
    if (e.status == ExtractionStatus.processing && !backend.now.isBefore(e.startedAt.add(processingTime))) process(e.id);
  }

  Extraction _view(_Ex e) => Extraction(id: e.id, status: e.status, failureCode: e.failure, attempts: e.attempts,
      moreItemsFound: e.more, draftsCount: _drafts.values.where((d) => d.extractionId == e.id).length, createdAt: e.createdAt);

  Draft _draftView(_Draft d) => Draft(
    id: d.id, version: d.version, aiSourceId: d.extractionId, position: d.position, itemName: d.input.itemName.isEmpty ? null : d.input.itemName,
    category: d.input.category, quantity: d.input.quantity.isEmpty ? null : d.input.quantity, unit: d.input.unit,
    expiryDate: d.input.expiryDate, availabilityStart: d.input.availabilityStart, availabilityEnd: d.input.availabilityEnd,
    notes: d.input.notes, pickupAddress: d.input.pickupAddress.isEmpty ? null : d.input.pickupAddress,
    pickupLatitude: d.input.pickupLatitude, pickupLongitude: d.input.pickupLongitude, handling: d.input.handling,
    windows: d.input.windows, hints: Map.of(d.hints),
  );

  // ---------------------------------------------------------------------------------------- endpoints

  Extraction submit(String description, String clientRequestId) {
    final me = _donor();
    final repeat = _ex.values.where((e) => e.ownerId == me.id && e.crid == clientRequestId).firstOrNull;
    if (repeat != null) return _view(repeat);
    if (description.trim().isEmpty) {
      throw const ApiException('VALIDATION_ERROR', statusCode: 400, fields: [FieldError('description', 'DESCRIPTION_REQUIRED')]);
    }
    if (description.length > 1000) {
      throw const ApiException('VALIDATION_ERROR', statusCode: 400, fields: [FieldError('description', 'DESCRIPTION_TOO_LONG')]);
    }
    final e = _Ex(id: _id('extraction'), ownerId: me.id, crid: clientRequestId, text: description, createdAt: backend.now);
    _ex[e.id] = e;
    return _view(e);
  }

  PageResult<AttentionItem> attention({ExtractionStatus? status, int page = 1}) {
    final me = _donor();
    _ex.values.where((e) => e.ownerId == me.id).toList().forEach(_maybeProcess);
    final rows = _ex.values
        .where((e) => e.ownerId == me.id && e.status != ExtractionStatus.completed && (status == null || e.status == status))
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return PageResult(
      items: [
        for (final e in rows.skip((page - 1) * 20).take(20))
          AttentionItem(id: e.id, status: e.status, failureCode: e.failure, attempts: e.attempts,
              preview: e.text.length > 100 ? e.text.substring(0, 100) : e.text, createdAt: e.createdAt),
      ],
      page: page,
      total: rows.length,
    );
  }

  ExtractionDetail extraction(String id) {
    final e = _ownedEx(id);
    final ds = _drafts.values.where((d) => d.extractionId == id).toList()..sort((a, b) => a.position.compareTo(b.position));
    return ExtractionDetail(
      extraction: _view(e),
      description: e.text,
      drafts: [for (final d in ds) _summary(d)],
      offers: [for (final o in e.offerIds) PublishedOffer(id: o, itemName: offers.offer(o).itemName, status: offers.offer(o).status)],
    );
  }

  void discard(String id) {
    final e = _ownedEx(id);
    if (e.status != ExtractionStatus.failed && e.status != ExtractionStatus.noItems) {
      throw ApiException('INVALID_STATUS', statusCode: 409, currentStatus: e.status.api);
    }
    _ex.remove(id);
  }

  Extraction retry(String id) {
    final e = _ownedEx(id);
    if (e.status != ExtractionStatus.failed) throw ApiException('INVALID_STATUS', statusCode: 409, currentStatus: e.status.api);
    e
      ..status = ExtractionStatus.processing
      ..failure = null
      ..attempts += 1
      ..startedAt = backend.now;
    return _view(e);
  }

  PageResult<DraftSummary> drafts({int page = 1}) {
    final me = _donor();
    _ex.values.where((e) => e.ownerId == me.id).toList().forEach(_maybeProcess);
    final rows = _drafts.values.where((d) => _ex[d.extractionId]?.ownerId == me.id).toList()
      ..sort((a, b) {
        final c = _ex[b.extractionId]!.createdAt.compareTo(_ex[a.extractionId]!.createdAt);
        return c != 0 ? c : a.position.compareTo(b.position);
      });
    return PageResult(items: [for (final d in rows.skip((page - 1) * 20).take(20)) _summary(d)], page: page, total: rows.length);
  }

  DraftDetail draft(String id) {
    final d = _ownedDraft(id);
    final e = _ex[d.extractionId]!;
    return DraftDetail(draft: _draftView(d), description: e.text, moreItemsFound: e.more);
  }

  Draft save(String id, int expectedVersion, OfferInput input) {
    final d = _ownedDraft(id);
    if (expectedVersion != d.version) throw ApiException('OFFER_CHANGED', statusCode: 409, currentVersion: d.version);
    final errors = <FieldError>[
      if (input.itemName.trim().isNotEmpty && input.itemName.trim().length < 2) const FieldError('item_name', 'LENGTH_INVALID'),
      if (input.quantity.trim().isNotEmpty && double.tryParse(input.quantity.trim()) == null) const FieldError('quantity', 'INVALID_FORMAT'),
      if ((input.notes ?? '').trim().length > 500) const FieldError('notes', 'LENGTH_INVALID'),
    ];
    if (errors.isNotEmpty) throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: errors);
    final before = _draftView(d);
    d.input = input;
    final after = _draftView(d);
    final changed = <String>{
      if (before.itemName != after.itemName) 'item_name',
      if (before.quantity != after.quantity) 'quantity',
      if (before.unit != after.unit) 'unit',
      if (before.category != after.category) 'category',
      if (before.expiryDate != after.expiryDate) 'expiry_date',
      if (before.notes != after.notes) 'notes',
    };
    d.hints.removeWhere((k, _) => changed.contains(k)); // "Suggested by AI" until changed
    if (input.toJson().toString() != before.toInputJson()) d.version++;
    return _draftView(d);
  }

  bool deleteDraft(String id) {
    final d = _ownedDraft(id);
    _drafts.remove(id);
    final e = _ex[d.extractionId]!;
    final last = !_drafts.values.any((x) => x.extractionId == e.id);
    if (last && e.offerIds.isEmpty) {
      _ex.remove(e.id); // FR-AIDIE-05: the description goes with the last Draft when no offer exists
      return true;
    }
    return false;
  }

  Offer confirm(String id, int expectedVersion, OfferInput input) {
    final d = _ownedDraft(id);
    if (expectedVersion != d.version) throw ApiException('OFFER_CHANGED', statusCode: 409, currentVersion: d.version);
    final offer = offers.publishDraft(id, input); // all 2.2 creation rules; throws with field errors, Draft unchanged
    _drafts.remove(id);
    _ex[d.extractionId]!.offerIds.add(id);
    return offer;
  }

  // ---------------------------------------------------------------------------------------- the simulated worker

  /// Processes one extraction now (the fake AI). Test hook.
  void process(String id) {
    final e = _ex[id]!;
    if (e.status != ExtractionStatus.processing) return;
    final failure = nextFailure;
    if (failure != null) {
      nextFailure = null;
      e
        ..status = ExtractionStatus.failed
        ..failure = failure;
      return;
    }
    final items = fakeExtract(e.text);
    if (items.isEmpty) {
      e.status = ExtractionStatus.noItems;
      return;
    }
    e.more = items.length > 10;
    var position = 1;
    for (final item in items.take(10)) {
      final d = _Draft(id: _id('draft'), extractionId: e.id, position: position++, input: item.$1)..hints.addAll(item.$2);
      _drafts[d.id] = d;
    }
    e.status = ExtractionStatus.completed;
  }

  DraftSummary _summary(_Draft d) {
    final v = _draftView(d);
    final incomplete = validateOffer(d.input, nowUtc: backend.now).isNotEmpty;
    return DraftSummary(id: d.id, itemName: v.itemName, quantity: v.quantity, unit: v.unit, category: v.category,
        position: d.position, aiSourceId: d.extractionId, incomplete: incomplete, createdAt: _ex[d.extractionId]!.createdAt);
  }

  static final _unitWords = <OfferUnit, RegExp>{
    OfferUnit.kg: RegExp(r'^(kg|kgs|kilo|kilos|kilograms?|كغ|كيلو|كيلوغرام)$', caseSensitive: false),
    OfferUnit.boxes: RegExp(r'^(box|boxes|علبة|علب|كرتونة|كراتين)$', caseSensitive: false),
    OfferUnit.pieces: RegExp(r'^(pieces?|pcs|حبة|حبات|قطعة|قطع)$', caseSensitive: false),
    OfferUnit.litres: RegExp(r'^(l|litres?|liters?|لتر|لترات)$', caseSensitive: false),
  };

  static final _food = RegExp(r'rice|milk|bread|meal|أرز|حليب|خبز|وجب', caseSensitive: false);

  /// A tiny deterministic extractor for the mock: `number unit [of] name [expiring YYYY-MM-DD]`.
  static List<(OfferInput, Map<String, FieldHint>)> fakeExtract(String text) {
    final out = <(OfferInput, Map<String, FieldHint>)>[];
    for (final raw in text.split(RegExp(r'\s+and\s+|[,،]|\s+و(?=\s*\d)', caseSensitive: false))) {
      final part = raw.trim();
      final m = RegExp(r'(\d+(?:\.\d{1,2})?)\s+(\S+)\s+(?:of\s+)?(.+)$').firstMatch(part);
      if (m == null) continue;
      final unit = _unitWords.entries.where((u) => u.value.hasMatch(m.group(2)!)).firstOrNull?.key;
      final date = RegExp(r'(\d{4})-(\d{2})-(\d{2})').firstMatch(part);
      final name = m.group(3)!.replaceAll(RegExp(r'\s*(expiring|expires|ينتهي|تنتهي).*$', caseSensitive: false), '').trim();
      if (name.length < 2) continue;
      final food = _food.hasMatch(name);
      out.add((
        OfferInput(
          itemName: name, category: food ? OfferCategory.packagedFood : null, quantity: m.group(1)!, unit: unit,
          expiryDate: date == null ? null : DateTime(int.parse(date.group(1)!), int.parse(date.group(2)!), int.parse(date.group(3)!)),
          availabilityStart: null, availabilityEnd: null, pickupAddress: '', pickupLatitude: null, pickupLongitude: null, windows: const [],
        ),
        {
          'item_name': FieldHint.aiFilled,
          'quantity': FieldHint.aiFilled,
          'unit': unit == null ? FieldHint.notStated : FieldHint.aiFilled,
          'category': food ? FieldHint.aiFilled : FieldHint.notStated,
          'expiry_date': date == null ? FieldHint.notStated : FieldHint.aiFilled,
          'notes': FieldHint.notStated,
        },
      ));
    }
    return out;
  }

  // ---------------------------------------------------------------------------------------- seeds and hooks

  Extraction ex(String id) => _view(_ex[id]!);

  bool exists(String id) => _ex.containsKey(id);

  /// Test hook: a COMPLETED extraction of the signed-in donor with the given Drafts; returns its id.
  String seedCompleted(String text, List<(OfferInput, Map<String, FieldHint>)> items, {bool more = false}) {
    final me = _donor();
    final e = _Ex(id: _id('extraction'), ownerId: me.id, crid: _id('crid'), text: text, createdAt: backend.now)
      ..status = ExtractionStatus.completed
      ..more = more;
    _ex[e.id] = e;
    var position = 1;
    for (final item in items) {
      final d = _Draft(id: _id('draft'), extractionId: e.id, position: position++, input: item.$1)..hints.addAll(item.$2);
      _drafts[d.id] = d;
    }
    return e.id;
  }

  List<String> draftIdsOf(String extractionId) =>
      (_drafts.values.where((d) => d.extractionId == extractionId).toList()..sort((a, b) => a.position.compareTo(b.position)))
          .map((d) => d.id)
          .toList();

  bool draftExists(String id) => _drafts.containsKey(id);

  void _seed() {
    const donor = 'mock-2';
    final t = backend.now;
    _Ex add(String id, String text, Duration age) => _ex[id] = _Ex(id: id, ownerId: donor, crid: 'seed-$id', text: text, createdAt: t.subtract(age));
    add('mock-extraction-1', 'عندنا 15 كيلو أرز و 4 علب حليب أطفال', const Duration(hours: 3));
    process('mock-extraction-1');
    add('mock-extraction-2', 'Leftover sandwiches from tonight, around 30 or 40', const Duration(hours: 1))
      ..status = ExtractionStatus.failed
      ..failure = FailureCode.aiTimeout;
    add('mock-extraction-3', 'شكراً لكم على جهودكم', const Duration(minutes: 30)).status = ExtractionStatus.noItems;
  }
}

class _Ex {
  _Ex({required this.id, required this.ownerId, required this.crid, required this.text, required this.createdAt}) : startedAt = createdAt;

  final String id;
  final String ownerId;
  final String crid;
  final String text;
  final DateTime createdAt;
  DateTime startedAt;
  ExtractionStatus status = ExtractionStatus.processing;
  FailureCode? failure;
  int attempts = 1;
  bool more = false;
  final List<String> offerIds = [];
}

class _Draft {
  _Draft({required this.id, required this.extractionId, required this.position, required this.input});

  final String id;
  final String extractionId;
  final int position;
  OfferInput input;
  int version = 1;
  final Map<String, FieldHint> hints = {};
}

extension on Draft {
  String toInputJson() => OfferInput(
    itemName: itemName ?? '', category: category, quantity: quantity ?? '', unit: unit, expiryDate: expiryDate,
    availabilityStart: availabilityStart, availabilityEnd: availabilityEnd, notes: notes, pickupAddress: pickupAddress ?? '',
    pickupLatitude: pickupLatitude, pickupLongitude: pickupLongitude, handling: handling, windows: windows,
  ).toJson().toString();
}
