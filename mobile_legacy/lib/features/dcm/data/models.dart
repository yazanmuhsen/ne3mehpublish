/// Module 2.2 models (docs/contracts/dcm.md). Quantities travel as decimal strings (C1).
library;

import '../../ovam/data/models.dart' show StatusHistoryEntry;

/// The 9 fixed categories (DR Part I §5). Food = the first three.
enum OfferCategory {
  cookedFood('COOKED_FOOD', true),
  packagedFood('PACKAGED_FOOD', true),
  freshProduce('FRESH_PRODUCE', true),
  clothing('CLOTHING', false),
  cleaningSupplies('CLEANING_SUPPLIES', false),
  furniture('FURNITURE', false),
  schoolSupplies('SCHOOL_SUPPLIES', false),
  hygieneProducts('HYGIENE_PRODUCTS', false),
  other('OTHER', false);

  const OfferCategory(this.api, this.isFood);
  final String api;
  final bool isFood;

  static OfferCategory parse(Object? v) => values.firstWhere((c) => c.api == v, orElse: () => other);
}

/// The 4 fixed units. Pieces and boxes are whole numbers; kg and litres take up to 2 decimals.
enum OfferUnit {
  kg('KG', false),
  pieces('PIECES', true),
  boxes('BOXES', true),
  litres('LITRES', false);

  const OfferUnit(this.api, this.whole);
  final String api;
  final bool whole;

  static OfferUnit parse(Object? v) => values.firstWhere((u) => u.api == v, orElse: () => kg);
}

/// Effective offer status (GR-09: a stored AVAILABLE past its end date is EXPIRED).
enum OfferStatus {
  draft('DRAFT'),
  available('AVAILABLE'),
  matched('MATCHED'),
  collected('COLLECTED'),
  underReview('UNDER_REVIEW'),
  completed('COMPLETED'),
  cancelled('CANCELLED'),
  expired('EXPIRED');

  const OfferStatus(this.api);
  final String api;

  bool get isFinal => this == completed || this == cancelled || this == expired;

  static OfferStatus parse(Object? v) => values.firstWhere((s) => s.api == v, orElse: () => available);
}

enum OfferAction {
  edit('EDIT'),
  cancel('CANCEL'),
  addPhoto('ADD_PHOTO'),
  removePhoto('REMOVE_PHOTO');

  const OfferAction(this.api);
  final String api;

  static OfferAction? parse(Object? v) => values.where((a) => a.api == v).firstOrNull;
}

String _d(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// A calendar date (no time) as the API sends it.
DateTime parseDate(String s) {
  final p = s.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

String formatApiDate(DateTime d) => _d(d);

/// A collection window: one date, start and end time (HH:MM, Asia/Amman), end after start.
class OfferWindow {
  const OfferWindow({this.id, required this.date, required this.start, required this.end});

  final String? id;
  final DateTime date;
  final String start;
  final String end;

  /// Minutes since midnight.
  static int minutes(String hhmm) {
    final p = hhmm.split(':');
    return int.parse(p[0]) * 60 + int.parse(p[1]);
  }

  int get startMinutes => minutes(start);
  int get endMinutes => minutes(end);

  bool sameAs(OfferWindow o) => _d(date) == _d(o.date) && start == o.start && end == o.end;

  Map<String, Object?> toJson() => {'date': _d(date), 'start_time': start, 'end_time': end};

  factory OfferWindow.fromJson(Map<String, dynamic> j) => OfferWindow(
    id: j['id'] as String?,
    date: parseDate(j['date'] as String),
    start: j['start_time'] as String,
    end: j['end_time'] as String,
  );

  OfferWindow withId(String id) => OfferWindow(id: id, date: date, start: start, end: end);
}

/// Three optional Yes/No answers (CR-082); null = unanswered = No for matching.
class OfferHandling {
  const OfferHandling({this.refrigerated, this.sealedPackaging, this.fitsPassengerCar});

  final bool? refrigerated;
  final bool? sealedPackaging;
  final bool? fitsPassengerCar;

  Map<String, Object?> toJson() => {
    'refrigerated': refrigerated,
    'sealed_packaging': sealedPackaging,
    'fits_passenger_car': fitsPassengerCar,
  };

  factory OfferHandling.fromJson(Map<String, dynamic>? j) => OfferHandling(
    refrigerated: j?['refrigerated'] as bool?,
    sealedPackaging: j?['sealed_packaging'] as bool?,
    fitsPassengerCar: j?['fits_passenger_car'] as bool?,
  );

  @override
  bool operator ==(Object other) =>
      other is OfferHandling &&
      other.refrigerated == refrigerated &&
      other.sealedPackaging == sealedPackaging &&
      other.fitsPassengerCar == fitsPassengerCar;

  @override
  int get hashCode => Object.hash(refrigerated, sealedPackaging, fitsPassengerCar);
}

class OfferPhoto {
  const OfferPhoto({required this.id, required this.url});

  final String id;
  final String url;

  factory OfferPhoto.fromJson(Map<String, dynamic> j) => OfferPhoto(id: j['id'] as String, url: j['url'] as String);
}

/// What the donor fills in (create and edit).
class OfferInput {
  const OfferInput({
    required this.itemName,
    required this.category,
    required this.quantity,
    required this.unit,
    this.expiryDate,
    required this.availabilityStart,
    required this.availabilityEnd,
    this.notes,
    required this.pickupAddress,
    required this.pickupLatitude,
    required this.pickupLongitude,
    this.handling = const OfferHandling(),
    required this.windows,
  });

  final String itemName;
  final OfferCategory? category;
  final String quantity;
  final OfferUnit? unit;
  final DateTime? expiryDate;
  final DateTime? availabilityStart;
  final DateTime? availabilityEnd;
  final String? notes;
  final String pickupAddress;
  final double? pickupLatitude;
  final double? pickupLongitude;
  final OfferHandling handling;
  final List<OfferWindow> windows;

  Map<String, Object?> toJson() => {
    'item_name': itemName.trim(),
    'category': category?.api,
    'quantity': quantity.trim(),
    'unit': unit?.api,
    'expiry_date': (category?.isFood ?? false) && expiryDate != null ? _d(expiryDate!) : null,
    'availability_start': availabilityStart == null ? null : _d(availabilityStart!),
    'availability_end': availabilityEnd == null ? null : _d(availabilityEnd!),
    'notes': (notes ?? '').trim().isEmpty ? null : notes!.trim(),
    'pickup_address_text': pickupAddress.trim(),
    'pickup_latitude': pickupLatitude,
    'pickup_longitude': pickupLongitude,
    'handling': handling.toJson(),
    'collection_windows': [for (final w in windows) w.toJson()],
  };
}

/// Owner / administrator view of an offer.
class Offer {
  const Offer({
    required this.id,
    required this.ownerId,
    required this.status,
    required this.origin,
    required this.version,
    required this.itemName,
    required this.category,
    required this.quantity,
    required this.unit,
    this.expiryDate,
    required this.availabilityStart,
    required this.availabilityEnd,
    this.notes,
    this.pickupAddress,
    this.pickupLatitude,
    this.pickupLongitude,
    this.handling = const OfferHandling(),
    required this.windows,
    this.photos = const [],
    this.pendingProposals,
    this.matchId,
    this.allowedActions = const {},
    required this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String ownerId;
  final OfferStatus status;
  final String origin;
  final int version;
  final String itemName;
  final OfferCategory category;
  final String quantity;
  final OfferUnit unit;
  final DateTime? expiryDate;
  final DateTime availabilityStart;
  final DateTime availabilityEnd;
  final String? notes;
  final String? pickupAddress;
  final double? pickupLatitude;
  final double? pickupLongitude;
  final OfferHandling handling;
  final List<OfferWindow> windows;
  final List<OfferPhoto> photos;
  final int? pendingProposals;
  final String? matchId;
  final Set<OfferAction> allowedActions;
  final DateTime createdAt;
  final DateTime? updatedAt;

  bool can(OfferAction a) => allowedActions.contains(a);

  OfferInput toInput() => OfferInput(
    itemName: itemName,
    category: category,
    quantity: quantity,
    unit: unit,
    expiryDate: expiryDate,
    availabilityStart: availabilityStart,
    availabilityEnd: availabilityEnd,
    notes: notes,
    pickupAddress: pickupAddress ?? '',
    pickupLatitude: pickupLatitude,
    pickupLongitude: pickupLongitude,
    handling: handling,
    windows: windows,
  );

  factory Offer.fromJson(Map<String, dynamic> j) => Offer(
    id: j['id'] as String,
    ownerId: j['owner_id'] as String,
    status: OfferStatus.parse(j['status']),
    origin: j['origin'] as String? ?? 'MANUAL',
    version: j['version'] as int,
    itemName: j['item_name'] as String,
    category: OfferCategory.parse(j['category']),
    quantity: '${j['quantity']}',
    unit: OfferUnit.parse(j['unit']),
    expiryDate: j['expiry_date'] == null ? null : parseDate(j['expiry_date'] as String),
    availabilityStart: parseDate(j['availability_start'] as String),
    availabilityEnd: parseDate(j['availability_end'] as String),
    notes: j['notes'] as String?,
    pickupAddress: j['pickup_address_text'] as String?,
    pickupLatitude: (j['pickup_latitude'] as num?)?.toDouble(),
    pickupLongitude: (j['pickup_longitude'] as num?)?.toDouble(),
    handling: OfferHandling.fromJson(j['handling'] as Map<String, dynamic>?),
    windows: [for (final w in (j['collection_windows'] as List? ?? const [])) OfferWindow.fromJson(w as Map<String, dynamic>)],
    photos: [for (final p in (j['photos'] as List? ?? const [])) OfferPhoto.fromJson(p as Map<String, dynamic>)],
    pendingProposals: j['pending_proposals_count'] as int?,
    matchId: j['match_id'] as String?,
    allowedActions: {for (final a in (j['allowed_actions'] as List? ?? const [])) ?OfferAction.parse(a)},
    createdAt: DateTime.parse(j['created_at'] as String),
    updatedAt: j['updated_at'] == null ? null : DateTime.parse(j['updated_at'] as String),
  );
}

class OfferListItem {
  const OfferListItem({
    required this.id,
    required this.itemName,
    required this.quantity,
    required this.unit,
    required this.category,
    required this.status,
    required this.availabilityEnd,
    this.firstPhotoUrl,
    required this.createdAt,
  });

  final String id;
  final String itemName;
  final String quantity;
  final OfferUnit unit;
  final OfferCategory category;
  final OfferStatus status;
  final DateTime availabilityEnd;
  final String? firstPhotoUrl;
  final DateTime createdAt;

  factory OfferListItem.fromJson(Map<String, dynamic> j) => OfferListItem(
    id: j['id'] as String,
    itemName: j['item_name'] as String,
    quantity: '${j['quantity']}',
    unit: OfferUnit.parse(j['unit']),
    category: OfferCategory.parse(j['category']),
    status: OfferStatus.parse(j['status']),
    availabilityEnd: parseDate(j['availability_end'] as String),
    firstPhotoUrl: j['first_photo_url'] as String?,
    createdAt: DateTime.parse(j['created_at'] as String),
  );
}

/// Result of an edit or a cancellation.
class OfferChange {
  const OfferChange({required this.offer, this.cancelledProposals = 0, this.matchCancelled = false});

  final Offer offer;
  final int cancelledProposals;
  final bool matchCancelled;
}

class FieldChange {
  const FieldChange({required this.field, this.oldValue, this.newValue});

  final String field;
  final String? oldValue;
  final String? newValue;

  factory FieldChange.fromJson(Map<String, dynamic> j) =>
      FieldChange(field: j['field'] as String, oldValue: j['old_value'] as String?, newValue: j['new_value'] as String?);
}

class EditEntry {
  const EditEntry({required this.at, required this.actorType, required this.actorName, required this.changes});

  final DateTime at;
  final String actorType;
  final String actorName;
  final List<FieldChange> changes;

  factory EditEntry.fromJson(Map<String, dynamic> j) => EditEntry(
    at: DateTime.parse(j['at'] as String),
    actorType: j['actor_type'] as String,
    actorName: j['actor_name'] as String,
    changes: [for (final c in j['changes'] as List) FieldChange.fromJson(c as Map<String, dynamic>)],
  );
}

class OfferHistory {
  const OfferHistory({required this.statusHistory, required this.editHistory});

  final List<StatusHistoryEntry> statusHistory;
  final List<EditEntry> editHistory;

  factory OfferHistory.fromJson(Map<String, dynamic> j) => OfferHistory(
    statusHistory: [for (final s in j['status_history'] as List) StatusHistoryEntry.fromJson(s as Map<String, dynamic>)],
    editHistory: [for (final e in j['edit_history'] as List) EditEntry.fromJson(e as Map<String, dynamic>)],
  );
}
