/// Module 2.4 models (docs/contracts/cnm.md). Quantities travel as decimal strings.
library;

import '../../dcm/data/models.dart';

enum Urgency {
  low('LOW'),
  medium('MEDIUM'),
  high('HIGH');

  const Urgency(this.api);
  final String api;

  static Urgency parse(Object? v) => values.firstWhere((u) => u.api == v, orElse: () => low);
}

/// Effective request status (GR-09: a stored OPEN past open_until is EXPIRED).
enum RequestStatus {
  open('OPEN'),
  matched('MATCHED'),
  fulfilled('FULFILLED'),
  closed('CLOSED'),
  expired('EXPIRED');

  const RequestStatus(this.api);
  final String api;

  bool get isFinal => this == fulfilled || this == closed || this == expired;

  static RequestStatus parse(Object? v) => values.firstWhere((s) => s.api == v, orElse: () => open);
}

enum RequestAction {
  edit('EDIT'),
  close('CLOSE');

  const RequestAction(this.api);
  final String api;

  static RequestAction? parse(Object? v) => values.where((a) => a.api == v).firstOrNull;
}

/// Required handling conditions (default not required); met only by an offer's explicit Yes.
class HandlingRequired {
  const HandlingRequired({this.refrigerated = false, this.sealedPackaging = false, this.fitsPassengerCar = false});

  final bool refrigerated;
  final bool sealedPackaging;
  final bool fitsPassengerCar;

  Map<String, Object?> toJson() =>
      {'refrigerated': refrigerated, 'sealed_packaging': sealedPackaging, 'fits_passenger_car': fitsPassengerCar};

  factory HandlingRequired.fromJson(Map<String, dynamic>? j) => HandlingRequired(
    refrigerated: j?['refrigerated'] as bool? ?? false,
    sealedPackaging: j?['sealed_packaging'] as bool? ?? false,
    fitsPassengerCar: j?['fits_passenger_car'] as bool? ?? false,
  );

  @override
  bool operator ==(Object other) =>
      other is HandlingRequired && other.refrigerated == refrigerated && other.sealedPackaging == sealedPackaging && other.fitsPassengerCar == fitsPassengerCar;

  @override
  int get hashCode => Object.hash(refrigerated, sealedPackaging, fitsPassengerCar);
}

/// One confirmed match counted on the request (the quantity ledger, FR-CNM-05).
class LedgerEntry {
  const LedgerEntry({
    required this.matchId,
    required this.offerId,
    this.offerQuantity,
    this.offerUnit,
    required this.counted,
    required this.state,
  });

  final String matchId;
  final String offerId;
  final String? offerQuantity;
  final OfferUnit? offerUnit;
  final String counted;
  final String state; // CONFIRMED / COMPLETED / RELEASED

  factory LedgerEntry.fromJson(Map<String, dynamic> j) => LedgerEntry(
    matchId: j['match_id'] as String,
    offerId: j['offer_id'] as String,
    offerQuantity: j['offer_quantity'] == null ? null : '${j['offer_quantity']}',
    offerUnit: j['offer_unit'] == null ? null : OfferUnit.parse(j['offer_unit']),
    counted: '${j['counted_quantity']}',
    state: j['state'] as String,
  );
}

class RequestInput {
  const RequestInput({
    this.itemName,
    required this.category,
    required this.quantity,
    required this.unit,
    this.urgency = Urgency.low,
    this.neededBy,
    required this.openUntil,
    this.notes,
    required this.address,
    required this.latitude,
    required this.longitude,
    this.handling = const HandlingRequired(),
    required this.windows,
  });

  final String? itemName;
  final OfferCategory? category;
  final String quantity;
  final OfferUnit? unit;
  final Urgency urgency;
  final DateTime? neededBy;
  final DateTime? openUntil;
  final String? notes;
  final String address;
  final double? latitude;
  final double? longitude;
  final HandlingRequired handling;
  final List<OfferWindow> windows;

  Map<String, Object?> toJson() => {
    'item_name': (itemName ?? '').trim().isEmpty ? null : itemName!.trim(),
    'category': category?.api,
    'quantity': quantity.trim(),
    'unit': unit?.api,
    'urgency': urgency.api,
    'needed_by': neededBy == null ? null : formatApiDate(neededBy!),
    'open_until': openUntil == null ? null : formatApiDate(openUntil!),
    'notes': (notes ?? '').trim().isEmpty ? null : notes!.trim(),
    'address_text': address.trim(),
    'latitude': latitude,
    'longitude': longitude,
    'handling_required': handling.toJson(),
    'collection_windows': [for (final w in windows) w.toJson()],
  };
}

/// Owner / administrator view of a request.
class DonationRequest {
  const DonationRequest({
    required this.id,
    required this.ownerId,
    required this.status,
    required this.version,
    this.itemName,
    required this.category,
    required this.quantity,
    required this.unit,
    required this.matched,
    required this.remaining,
    required this.urgency,
    this.neededBy,
    required this.openUntil,
    this.notes,
    this.address,
    this.latitude,
    this.longitude,
    this.handling = const HandlingRequired(),
    required this.windows,
    this.matches = const [],
    this.pendingProposals,
    this.allowedActions = const {},
    required this.createdAt,
  });

  final String id;
  final String ownerId;
  final RequestStatus status;
  final int version;
  final String? itemName;
  final OfferCategory category;
  final String quantity;
  final OfferUnit unit;
  final String matched;
  final String remaining;
  final Urgency urgency;
  final DateTime? neededBy;
  final DateTime openUntil;
  final String? notes;
  final String? address;
  final double? latitude;
  final double? longitude;
  final HandlingRequired handling;
  final List<OfferWindow> windows;
  final List<LedgerEntry> matches;
  final int? pendingProposals;
  final Set<RequestAction> allowedActions;
  final DateTime createdAt;

  bool can(RequestAction a) => allowedActions.contains(a);

  /// A confirmed match exists: item name, category and unit are locked (FIELD_LOCKED).
  bool get hasConfirmedMatch => matches.any((m) => m.state == 'CONFIRMED' || m.state == 'COMPLETED');

  RequestInput toInput() => RequestInput(
    itemName: itemName,
    category: category,
    quantity: quantity,
    unit: unit,
    urgency: urgency,
    neededBy: neededBy,
    openUntil: openUntil,
    notes: notes,
    address: address ?? '',
    latitude: latitude,
    longitude: longitude,
    handling: handling,
    windows: windows,
  );

  factory DonationRequest.fromJson(Map<String, dynamic> j) => DonationRequest(
    id: j['id'] as String,
    ownerId: j['owner_id'] as String,
    status: RequestStatus.parse(j['status']),
    version: j['version'] as int,
    itemName: j['item_name'] as String?,
    category: OfferCategory.parse(j['category']),
    quantity: '${j['quantity']}',
    unit: OfferUnit.parse(j['unit']),
    matched: '${j['matched_quantity']}',
    remaining: '${j['remaining_quantity']}',
    urgency: Urgency.parse(j['urgency']),
    neededBy: j['needed_by'] == null ? null : parseDate(j['needed_by'] as String),
    openUntil: parseDate(j['open_until'] as String),
    notes: j['notes'] as String?,
    address: j['address_text'] as String?,
    latitude: (j['latitude'] as num?)?.toDouble(),
    longitude: (j['longitude'] as num?)?.toDouble(),
    handling: HandlingRequired.fromJson(j['handling_required'] as Map<String, dynamic>?),
    windows: [for (final w in (j['collection_windows'] as List? ?? const [])) OfferWindow.fromJson(w as Map<String, dynamic>)],
    matches: [for (final m in (j['matches'] as List? ?? const [])) LedgerEntry.fromJson(m as Map<String, dynamic>)],
    pendingProposals: j['pending_proposals_count'] as int?,
    allowedActions: {for (final a in (j['allowed_actions'] as List? ?? const [])) ?RequestAction.parse(a)},
    createdAt: DateTime.parse(j['created_at'] as String),
  );
}

class RequestListItem {
  const RequestListItem({
    required this.id,
    this.itemName,
    required this.category,
    required this.quantity,
    required this.remaining,
    required this.unit,
    required this.urgency,
    required this.status,
    required this.openUntil,
    required this.createdAt,
  });

  final String id;
  final String? itemName;
  final OfferCategory category;
  final String quantity;
  final String remaining;
  final OfferUnit unit;
  final Urgency urgency;
  final RequestStatus status;
  final DateTime openUntil;
  final DateTime createdAt;

  factory RequestListItem.fromJson(Map<String, dynamic> j) => RequestListItem(
    id: j['id'] as String,
    itemName: j['item_name'] as String?,
    category: OfferCategory.parse(j['category']),
    quantity: '${j['quantity']}',
    remaining: '${j['remaining_quantity']}',
    unit: OfferUnit.parse(j['unit']),
    urgency: Urgency.parse(j['urgency']),
    status: RequestStatus.parse(j['status']),
    openUntil: parseDate(j['open_until'] as String),
    createdAt: DateTime.parse(j['created_at'] as String),
  );
}

class RequestChange {
  const RequestChange({required this.request, this.cancelledProposals = 0});

  final DonationRequest request;
  final int cancelledProposals;
}
