/// Module 2.3 models (docs/contracts/aidie.md). Quantities travel as decimal strings (C1).
library;

import '../../dcm/data/models.dart';

enum ExtractionStatus {
  processing('PROCESSING'),
  completed('COMPLETED'),
  noItems('NO_ITEMS'),
  failed('FAILED');

  const ExtractionStatus(this.api);
  final String api;

  static ExtractionStatus parse(Object? v) => values.firstWhere((s) => s.api == v, orElse: () => processing);
}

/// FR-AIDIE-06 failure codes.
enum FailureCode {
  aiUnavailable('AI_UNAVAILABLE'),
  aiTimeout('AI_TIMEOUT'),
  aiResponseInvalid('AI_RESPONSE_INVALID'),
  saveFailed('SAVE_FAILED'),
  interrupted('INTERRUPTED');

  const FailureCode(this.api);
  final String api;

  static FailureCode? parse(Object? v) => values.where((c) => c.api == v).firstOrNull;
}

/// Per AI field: filled by the AI ("Suggested by AI"), not stated, or ambiguous (C3).
enum FieldHint {
  aiFilled('AI_FILLED'),
  notStated('NOT_STATED'),
  ambiguous('AMBIGUOUS');

  const FieldHint(this.api);
  final String api;

  static FieldHint? parse(Object? v) => values.where((h) => h.api == v).firstOrNull;
}

/// The six fields the AI may fill (FR-AIDIE-02).
const aiFields = ['item_name', 'quantity', 'unit', 'category', 'expiry_date', 'notes'];

class Extraction {
  const Extraction({
    required this.id,
    required this.status,
    this.failureCode,
    required this.attempts,
    this.moreItemsFound = false,
    this.draftsCount = 0,
    required this.createdAt,
  });

  final String id;
  final ExtractionStatus status;
  final FailureCode? failureCode;
  final int attempts;
  final bool moreItemsFound;
  final int draftsCount;
  final DateTime createdAt;

  factory Extraction.fromJson(Map<String, dynamic> j) => Extraction(
    id: j['id'] as String,
    status: ExtractionStatus.parse(j['status']),
    failureCode: FailureCode.parse(j['failure_code']),
    attempts: j['attempts'] as int,
    moreItemsFound: j['more_items_found'] as bool? ?? false,
    draftsCount: j['drafts_count'] as int? ?? 0,
    createdAt: DateTime.parse(j['created_at'] as String),
  );
}

/// A row of "Needs attention".
class AttentionItem {
  const AttentionItem({required this.id, required this.status, this.failureCode, required this.attempts,
      required this.preview, required this.createdAt});

  final String id;
  final ExtractionStatus status;
  final FailureCode? failureCode;
  final int attempts;
  final String preview;
  final DateTime createdAt;

  factory AttentionItem.fromJson(Map<String, dynamic> j) => AttentionItem(
    id: j['id'] as String,
    status: ExtractionStatus.parse(j['status']),
    failureCode: FailureCode.parse(j['failure_code']),
    attempts: j['attempts'] as int,
    preview: j['description_preview'] as String,
    createdAt: DateTime.parse(j['created_at'] as String),
  );
}

/// A Draft in a list (My drafts, extraction detail).
class DraftSummary {
  const DraftSummary({required this.id, this.itemName, this.quantity, this.unit, this.category,
      required this.position, this.aiSourceId, this.incomplete = true, this.createdAt});

  final String id;
  final String? itemName;
  final String? quantity;
  final OfferUnit? unit;
  final OfferCategory? category;
  final int position;
  final String? aiSourceId;
  final bool incomplete;
  final DateTime? createdAt;

  factory DraftSummary.fromJson(Map<String, dynamic> j) => DraftSummary(
    id: j['id'] as String,
    itemName: j['item_name'] as String?,
    quantity: j['quantity'] == null ? null : '${j['quantity']}',
    unit: j['unit'] == null ? null : OfferUnit.parse(j['unit']),
    category: j['category'] == null ? null : OfferCategory.parse(j['category']),
    position: j['position'] as int,
    aiSourceId: j['ai_source_id'] as String?,
    incomplete: j['incomplete'] as bool? ?? false,
    createdAt: j['created_at'] == null ? null : DateTime.parse(j['created_at'] as String),
  );
}

/// An offer published from an extraction.
class PublishedOffer {
  const PublishedOffer({required this.id, required this.itemName, required this.status});

  final String id;
  final String itemName;
  final OfferStatus status;

  factory PublishedOffer.fromJson(Map<String, dynamic> j) =>
      PublishedOffer(id: j['id'] as String, itemName: j['item_name'] as String, status: OfferStatus.parse(j['status']));
}

class ExtractionDetail {
  const ExtractionDetail({required this.extraction, required this.description, required this.drafts, required this.offers});

  final Extraction extraction;
  final String description;
  final List<DraftSummary> drafts;
  final List<PublishedOffer> offers;

  factory ExtractionDetail.fromJson(Map<String, dynamic> j) => ExtractionDetail(
    extraction: Extraction.fromJson(j['extraction'] as Map<String, dynamic>),
    description: j['description_text'] as String,
    drafts: [for (final d in j['drafts'] as List) DraftSummary.fromJson(d as Map<String, dynamic>)],
    offers: [for (final o in j['offers'] as List) PublishedOffer.fromJson(o as Map<String, dynamic>)],
  );
}

/// A Draft offer (owner only); any field may be empty.
class Draft {
  const Draft({
    required this.id,
    required this.version,
    required this.aiSourceId,
    required this.position,
    this.itemName,
    this.category,
    this.quantity,
    this.unit,
    this.expiryDate,
    this.availabilityStart,
    this.availabilityEnd,
    this.notes,
    this.pickupAddress,
    this.pickupLatitude,
    this.pickupLongitude,
    this.handling = const OfferHandling(),
    this.windows = const [],
    this.hints = const {},
  });

  final String id;
  final int version;
  final String aiSourceId;
  final int position;
  final String? itemName;
  final OfferCategory? category;
  final String? quantity;
  final OfferUnit? unit;
  final DateTime? expiryDate;
  final DateTime? availabilityStart;
  final DateTime? availabilityEnd;
  final String? notes;
  final String? pickupAddress;
  final double? pickupLatitude;
  final double? pickupLongitude;
  final OfferHandling handling;
  final List<OfferWindow> windows;
  final Map<String, FieldHint> hints;

  factory Draft.fromJson(Map<String, dynamic> j) => Draft(
    id: j['id'] as String,
    version: j['version'] as int,
    aiSourceId: j['ai_source_id'] as String,
    position: j['position'] as int,
    itemName: j['item_name'] as String?,
    category: j['category'] == null ? null : OfferCategory.parse(j['category']),
    quantity: j['quantity'] == null ? null : '${j['quantity']}',
    unit: j['unit'] == null ? null : OfferUnit.parse(j['unit']),
    expiryDate: j['expiry_date'] == null ? null : parseDate(j['expiry_date'] as String),
    availabilityStart: j['availability_start'] == null ? null : parseDate(j['availability_start'] as String),
    availabilityEnd: j['availability_end'] == null ? null : parseDate(j['availability_end'] as String),
    notes: j['notes'] as String?,
    pickupAddress: j['pickup_address_text'] as String?,
    pickupLatitude: (j['pickup_latitude'] as num?)?.toDouble(),
    pickupLongitude: (j['pickup_longitude'] as num?)?.toDouble(),
    handling: OfferHandling.fromJson(j['handling'] as Map<String, dynamic>?),
    windows: [for (final w in (j['collection_windows'] as List? ?? const [])) OfferWindow.fromJson(w as Map<String, dynamic>)],
    hints: {
      for (final e in ((j['field_hints'] as Map<String, dynamic>?) ?? const {}).entries)
        if (FieldHint.parse(e.value) != null) e.key: FieldHint.parse(e.value)!,
    },
  );
}

class DraftDetail {
  const DraftDetail({required this.draft, required this.description, required this.moreItemsFound});

  final Draft draft;
  final String description;
  final bool moreItemsFound;

  factory DraftDetail.fromJson(Map<String, dynamic> j) => DraftDetail(
    draft: Draft.fromJson(j['draft'] as Map<String, dynamic>),
    description: j['description_text'] as String,
    moreItemsFound: j['more_items_found'] as bool? ?? false,
  );
}

/// What the Draft form sends (save = format checks only; confirm = all 2.2 creation rules).
/// Empty values are left out, so a save can keep a field empty.
Map<String, Object?> draftPatchJson(OfferInput i, int expectedVersion) {
  final full = i.toJson();
  return {
    'expected_version': expectedVersion,
    for (final e in full.entries)
      if (e.value != null && e.value != '' && !(e.key == 'collection_windows' && (e.value as List).isEmpty)) e.key: e.value,
  };
}
