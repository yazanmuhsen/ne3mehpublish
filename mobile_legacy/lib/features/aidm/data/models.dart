/// Module 2.5 models (docs/contracts/aidm.md). Quantities travel as decimal strings; score and
/// components as numbers.
library;

import '../../cnm/data/models.dart' show HandlingRequired, Urgency;
import '../../dcm/data/models.dart';
import '../../ovam/data/models.dart' show PublicOrganization;

/// Effective match status (C7: an open proposal past its closing time is EXPIRED or CANCELLED).
enum MatchStatus {
  pending('PENDING'),
  donorAccepted('DONOR_ACCEPTED'),
  receiverAccepted('RECEIVER_ACCEPTED'),
  confirmed('CONFIRMED'),
  completed('COMPLETED'),
  rejected('REJECTED'),
  expired('EXPIRED'),
  cancelled('CANCELLED');

  const MatchStatus(this.api);
  final String api;

  bool get isOpen => this == pending || this == donorAccepted || this == receiverAccepted;

  static MatchStatus parse(Object? v) => values.firstWhere((s) => s.api == v, orElse: () => pending);
}

enum MatchSide {
  donor('DONOR'),
  receiver('RECEIVER');

  const MatchSide(this.api);
  final String api;

  static MatchSide parse(Object? v) => v == 'RECEIVER' ? receiver : donor;
}

enum QuantityFit {
  partial('PARTIAL'),
  full('FULL'),
  oversized('OVERSIZED'),
  differentUnit('DIFFERENT_UNIT');

  const QuantityFit(this.api);
  final String api;

  static QuantityFit parse(Object? v) => values.firstWhere((f) => f.api == v, orElse: () => partial);
}

enum SuitabilitySource {
  ai('AI'),
  categoryOnly('CATEGORY_ONLY'),
  fallback('FALLBACK');

  const SuitabilitySource(this.api);
  final String api;

  static SuitabilitySource parse(Object? v) => values.firstWhere((s) => s.api == v, orElse: () => fallback);
}

/// Inbox filters (C9).
enum InboxFilter {
  needsResponse('NEEDS_RESPONSE'),
  waiting('WAITING'),
  confirmed('CONFIRMED'),
  closed('CLOSED');

  const InboxFilter(this.api);
  final String api;
}

/// The 12 cancel reasons (DR §2.5).
const matchCancelReasons = [
  'OFFER_EDITED', 'OFFER_CANCELLED', 'OFFER_EXPIRED', 'REQUEST_EDITED', 'REQUEST_CLOSED', 'REQUEST_EXPIRED',
  'ACCOUNT_RESTRICTED', 'COMPETING_OFFER_MATCHED', 'REQUEST_FULLY_COVERED', 'COLLECTION_WINDOW_ENDED',
  'CANCELLED_BY_DONOR', 'CANCELLED_BY_ADMIN',
];

DateTime? _ts(Object? v) => v == null ? null : DateTime.parse(v as String);
double _num(Object? v) => (v as num).toDouble();

/// The five components S, Q, L, A, U (0..1, 4 decimals).
class ScoreComponents {
  const ScoreComponents({required this.s, required this.q, required this.l, required this.a, required this.u});

  final double s, q, l, a, u;

  factory ScoreComponents.fromJson(Map<String, dynamic> j) => ScoreComponents(
    s: _num(j['suitability']), q: _num(j['quantity']), l: _num(j['location']), a: _num(j['availability']), u: _num(j['urgency']),
  );

  List<double> get list => [s, q, l, a, u];
}

/// Whole-number weights totalling 100.
class MatchWeights {
  const MatchWeights({required this.s, required this.q, required this.l, required this.a, required this.u});

  final int s, q, l, a, u;

  int get total => s + q + l + a + u;
  List<int> get list => [s, q, l, a, u];

  factory MatchWeights.fromJson(Map<String, dynamic> j) => MatchWeights(
    s: j['suitability'] as int, q: j['quantity'] as int, l: j['location'] as int, a: j['availability'] as int, u: j['urgency'] as int,
  );

  Map<String, dynamic> toJson() => {'suitability': s, 'quantity': q, 'location': l, 'availability': a, 'urgency': u};

  static const defaults = MatchWeights(s: 30, q: 20, l: 20, a: 15, u: 15);
}

class OrgRef {
  const OrgRef({required this.id, required this.name});

  final String id;
  final String name;

  factory OrgRef.fromJson(Map<String, dynamic> j) => OrgRef(id: j['id'] as String, name: j['name'] as String);
}

class MatchOfferRef {
  const MatchOfferRef({required this.id, required this.itemName, required this.category, required this.quantity, required this.unit});

  final String id;
  final String itemName;
  final OfferCategory category;
  final String quantity;
  final OfferUnit unit;

  factory MatchOfferRef.fromJson(Map<String, dynamic> j) => MatchOfferRef(
    id: j['id'] as String, itemName: j['item_name'] as String, category: OfferCategory.parse(j['category']),
    quantity: '${j['quantity']}', unit: OfferUnit.parse(j['unit']),
  );
}

class MatchRequestRef {
  const MatchRequestRef({
    required this.id,
    required this.itemName,
    required this.category,
    required this.remaining,
    required this.unit,
    required this.urgency,
    this.neededBy,
  });

  final String id;
  final String? itemName;
  final OfferCategory category;
  final String remaining;
  final OfferUnit unit;
  final Urgency urgency;
  final DateTime? neededBy;

  factory MatchRequestRef.fromJson(Map<String, dynamic> j) => MatchRequestRef(
    id: j['id'] as String, itemName: j['item_name'] as String?, category: OfferCategory.parse(j['category']),
    remaining: '${j['remaining_quantity']}', unit: OfferUnit.parse(j['unit']), urgency: Urgency.parse(j['urgency']),
    neededBy: j['needed_by'] == null ? null : parseDate(j['needed_by'] as String),
  );
}

/// One row of the inbox, the ranked lists and the administrator list.
class MatchSummary {
  const MatchSummary({
    required this.id,
    required this.status,
    required this.mySide,
    required this.needsMyResponse,
    required this.score,
    required this.fit,
    required this.offer,
    required this.request,
    required this.counterparty,
    required this.createdAt,
    this.expiresAt,
    this.closesAt,
    this.closesBecauseWindows = false,
    this.timeLeftSeconds,
  });

  final String id;
  final MatchStatus status;
  final MatchSide mySide;
  final bool needsMyResponse;
  final double score;
  final QuantityFit fit;
  final MatchOfferRef offer;
  final MatchRequestRef request;
  final OrgRef counterparty;
  final DateTime? expiresAt;
  final DateTime? closesAt;
  final bool closesBecauseWindows;
  final int? timeLeftSeconds;
  final DateTime createdAt;

  factory MatchSummary.fromJson(Map<String, dynamic> j) => MatchSummary(
    id: j['id'] as String,
    status: MatchStatus.parse(j['status']),
    mySide: MatchSide.parse(j['my_side']),
    needsMyResponse: j['needs_my_response'] as bool? ?? false,
    score: _num(j['score']),
    fit: QuantityFit.parse(j['quantity_fit']),
    offer: MatchOfferRef.fromJson(j['offer'] as Map<String, dynamic>),
    request: MatchRequestRef.fromJson(j['request'] as Map<String, dynamic>),
    counterparty: OrgRef.fromJson(j['counterparty'] as Map<String, dynamic>),
    expiresAt: _ts(j['expires_at']),
    closesAt: _ts(j['closes_at']),
    closesBecauseWindows: j['closes_because'] == 'WINDOWS',
    timeLeftSeconds: j['time_left_seconds'] as int?,
    createdAt: DateTime.parse(j['created_at'] as String),
  );
}

/// The public fields of the offer side (OfferPublic, PFR-DCM-02): no pickup text or pin.
class PublicOffer {
  const PublicOffer({
    required this.id,
    required this.itemName,
    required this.category,
    required this.quantity,
    required this.unit,
    required this.handling,
    required this.windows,
    this.expiryDate,
    this.availabilityStart,
    this.availabilityEnd,
    this.notes,
  });

  final String id;
  final String itemName;
  final OfferCategory category;
  final String quantity;
  final OfferUnit unit;
  final DateTime? expiryDate;
  final DateTime? availabilityStart;
  final DateTime? availabilityEnd;
  final String? notes;
  final OfferHandling handling;
  final List<OfferWindow> windows;

  factory PublicOffer.fromJson(Map<String, dynamic> j) => PublicOffer(
    id: j['id'] as String,
    itemName: j['item_name'] as String,
    category: OfferCategory.parse(j['category']),
    quantity: '${j['quantity']}',
    unit: OfferUnit.parse(j['unit']),
    expiryDate: j['expiry_date'] == null ? null : parseDate(j['expiry_date'] as String),
    availabilityStart: j['availability_start'] == null ? null : parseDate(j['availability_start'] as String),
    availabilityEnd: j['availability_end'] == null ? null : parseDate(j['availability_end'] as String),
    notes: j['notes'] as String?,
    handling: OfferHandling.fromJson(j['handling'] as Map<String, dynamic>?),
    windows: [for (final w in (j['collection_windows'] as List? ?? const [])) OfferWindow.fromJson(w as Map<String, dynamic>)],
  );
}

/// The public fields of the request side (RequestPublic, PFR-CNM-02): no address text or pin.
class PublicRequest {
  const PublicRequest({
    required this.id,
    required this.category,
    required this.quantity,
    required this.remaining,
    required this.unit,
    required this.urgency,
    required this.handling,
    required this.windows,
    this.itemName,
    this.neededBy,
    this.notes,
  });

  final String id;
  final String? itemName;
  final OfferCategory category;
  final String quantity;
  final String remaining;
  final OfferUnit unit;
  final Urgency urgency;
  final DateTime? neededBy;
  final String? notes;
  final HandlingRequired handling;
  final List<OfferWindow> windows;

  factory PublicRequest.fromJson(Map<String, dynamic> j) => PublicRequest(
    id: j['id'] as String,
    itemName: j['item_name'] as String?,
    category: OfferCategory.parse(j['category']),
    quantity: '${j['quantity']}',
    remaining: '${j['remaining_quantity']}',
    unit: OfferUnit.parse(j['unit']),
    urgency: Urgency.parse(j['urgency']),
    neededBy: j['needed_by'] == null ? null : parseDate(j['needed_by'] as String),
    notes: j['notes'] as String?,
    handling: HandlingRequired.fromJson(j['handling_required'] as Map<String, dynamic>?),
    windows: [for (final w in (j['collection_windows'] as List? ?? const [])) OfferWindow.fromJson(w as Map<String, dynamic>)],
  );
}

class MatchLocation {
  const MatchLocation({required this.address, required this.latitude, required this.longitude});

  final String address;
  final double latitude;
  final double longitude;

  factory MatchLocation.fromJson(Map<String, dynamic> j) => MatchLocation(
    address: j['address_text'] as String, latitude: _num(j['latitude']), longitude: _num(j['longitude']),
  );
}

/// The display-only explanation (C5): AI texts, or null texts = the app's template.
class MatchExplanation {
  const MatchExplanation({required this.ai, this.textEn, this.textAr});

  final bool ai;
  final String? textEn;
  final String? textAr;

  String? textFor(String languageCode) => !ai ? null : (languageCode == 'ar' ? textAr : textEn);

  factory MatchExplanation.fromJson(Map<String, dynamic>? j) =>
      MatchExplanation(ai: j?['source'] == 'AI', textEn: j?['text_en'] as String?, textAr: j?['text_ar'] as String?);
}

class MatchHistoryEntry {
  const MatchHistoryEntry({required this.event, required this.toStatus, required this.actorName, required this.at, this.reason, this.cancelReason});

  final String event;
  final MatchStatus toStatus;
  final String actorName;
  final String? reason;
  final String? cancelReason;
  final DateTime at;

  factory MatchHistoryEntry.fromJson(Map<String, dynamic> j) => MatchHistoryEntry(
    event: j['event'] as String,
    toStatus: MatchStatus.parse(j['to_status']),
    actorName: j['actor_name'] as String,
    reason: j['reason'] as String?,
    cancelReason: j['cancel_reason'] as String?,
    at: DateTime.parse(j['at'] as String),
  );
}

class MatchDetail {
  const MatchDetail({
    required this.id,
    required this.status,
    required this.mySide,
    required this.score,
    required this.components,
    required this.weights,
    required this.fit,
    required this.source,
    required this.explanation,
    required this.offer,
    required this.request,
    required this.counterparty,
    required this.canAccept,
    required this.canReject,
    required this.history,
    required this.createdAt,
    this.currentRemaining,
    this.currentWouldCount,
    this.approxKm,
    this.counterpartyLocation,
    this.cancelReason,
    this.rejectReason,
    this.expiresAt,
    this.closesAt,
    this.timeLeftSeconds,
    this.confirmedAt,
    this.counted,
  });

  final String id;
  final MatchStatus status;
  final MatchSide mySide;
  final double score;
  final ScoreComponents components;
  final MatchWeights weights;
  final QuantityFit fit;
  final SuitabilitySource source;
  final String? currentRemaining;
  final String? currentWouldCount;
  final MatchExplanation explanation;
  final int? approxKm;
  final PublicOffer offer;
  final PublicRequest request;
  final PublicOrganization counterparty;
  final MatchLocation? counterpartyLocation;
  final bool canAccept;
  final bool canReject;
  final String? cancelReason;
  final String? rejectReason;
  final DateTime? expiresAt;
  final DateTime? closesAt;
  final int? timeLeftSeconds;
  final DateTime? confirmedAt;
  final String? counted;
  final List<MatchHistoryEntry> history;
  final DateTime createdAt;

  factory MatchDetail.fromJson(Map<String, dynamic> j) {
    final fit = j['current_fit'] as Map<String, dynamic>?;
    final loc = j['counterparty_location'];
    return MatchDetail(
      id: j['id'] as String,
      status: MatchStatus.parse(j['status']),
      mySide: MatchSide.parse(j['my_side']),
      score: _num(j['score']),
      components: ScoreComponents.fromJson(j['components'] as Map<String, dynamic>),
      weights: MatchWeights.fromJson(j['weights'] as Map<String, dynamic>),
      fit: QuantityFit.parse(j['quantity_fit']),
      source: SuitabilitySource.parse(j['suitability_source']),
      currentRemaining: fit == null ? null : '${fit['remaining_quantity']}',
      currentWouldCount: fit == null ? null : '${fit['would_count']}',
      explanation: MatchExplanation.fromJson(j['explanation'] as Map<String, dynamic>?),
      approxKm: j['approx_distance_km'] as int?,
      offer: PublicOffer.fromJson(j['offer'] as Map<String, dynamic>),
      request: PublicRequest.fromJson(j['request'] as Map<String, dynamic>),
      counterparty: PublicOrganization.fromJson(j['counterparty'] as Map<String, dynamic>),
      counterpartyLocation: loc is Map<String, dynamic> ? MatchLocation.fromJson(loc) : null,
      canAccept: j['can_accept'] as bool? ?? false,
      canReject: j['can_reject'] as bool? ?? false,
      cancelReason: j['cancel_reason'] as String?,
      rejectReason: j['reject_reason'] as String?,
      expiresAt: _ts(j['expires_at']),
      closesAt: _ts(j['closes_at']),
      timeLeftSeconds: j['time_left_seconds'] as int?,
      confirmedAt: _ts(j['confirmed_at']),
      counted: j['counted_quantity'] == null ? null : '${j['counted_quantity']}',
      history: [for (final h in (j['status_history'] as List? ?? const [])) MatchHistoryEntry.fromJson(h as Map<String, dynamic>)],
      createdAt: DateTime.parse(j['created_at'] as String),
    );
  }
}

class AcceptResult {
  const AcceptResult({required this.match, required this.confirmed, this.counted, this.remaining, this.cancelledCompeting = 0});

  final MatchDetail match;
  final bool confirmed;
  final String? counted;
  final String? remaining;
  final int cancelledCompeting;

  factory AcceptResult.fromJson(Map<String, dynamic> j) => AcceptResult(
    match: MatchDetail.fromJson(j['match'] as Map<String, dynamic>),
    confirmed: j['confirmed'] as bool,
    counted: j['counted_quantity'] == null ? null : '${j['counted_quantity']}',
    remaining: j['remaining_quantity'] == null ? null : '${j['remaining_quantity']}',
    cancelledCompeting: j['cancelled_competing_count'] as int? ?? 0,
  );
}

/// One Available offer in the Receiver's browse list (PFR-AIDM-03).
class BrowseOffer {
  const BrowseOffer({
    required this.id,
    required this.itemName,
    required this.category,
    required this.quantity,
    required this.unit,
    required this.donor,
    required this.createdAt,
    this.expiryDate,
    this.availabilityEnd,
    this.approxKm,
    this.hasProposalWithMe = false,
  });

  final String id;
  final String itemName;
  final OfferCategory category;
  final String quantity;
  final OfferUnit unit;
  final DateTime? expiryDate;
  final DateTime? availabilityEnd;
  final int? approxKm;
  final PublicOrganization donor;
  final bool hasProposalWithMe;
  final DateTime createdAt;

  factory BrowseOffer.fromJson(Map<String, dynamic> j) {
    final d = j['donor'] as Map<String, dynamic>;
    return BrowseOffer(
      id: j['id'] as String,
      itemName: j['item_name'] as String,
      category: OfferCategory.parse(j['category']),
      quantity: '${j['quantity']}',
      unit: OfferUnit.parse(j['unit']),
      expiryDate: j['expiry_date'] == null ? null : parseDate(j['expiry_date'] as String),
      availabilityEnd: j['availability_end'] == null ? null : parseDate(j['availability_end'] as String),
      approxKm: j['approx_distance_km'] as int?,
      donor: PublicOrganization.fromJson({'org_type': 'DONATOR', ...d}),
      hasProposalWithMe: j['has_proposal_with_me'] as bool? ?? false,
      createdAt: DateTime.parse(j['created_at'] as String),
    );
  }
}

class BrowsePage {
  const BrowsePage({required this.items, required this.page, required this.total, this.featured = const []});

  final List<BrowseOffer> items;
  final int page;
  final int total;
  final List<Map<String, dynamic>> featured; // the placement slot (2.14)

  bool get hasMore => page * 20 < total;
}

class BrowseOfferDetail {
  const BrowseOfferDetail({required this.offer, required this.donor, this.approxKm, this.myMatchId});

  final PublicOffer offer;
  final PublicOrganization donor;
  final int? approxKm;
  final String? myMatchId;

  factory BrowseOfferDetail.fromJson(Map<String, dynamic> j) => BrowseOfferDetail(
    offer: PublicOffer.fromJson(j['offer'] as Map<String, dynamic>),
    donor: PublicOrganization.fromJson(j['donor'] as Map<String, dynamic>),
    approxKm: j['approx_distance_km'] as int?,
    myMatchId: j['my_match_id'] as String?,
  );
}

/// Part I §6 matching settings (PFR-AIDM-04).
class MatchingSettings {
  const MatchingSettings({
    required this.weights,
    required this.nearKm,
    required this.maxKm,
    required this.minHandoffMinutes,
    required this.minScore,
    required this.responseHours,
    this.version = 1,
    this.updatedAt,
  });

  final MatchWeights weights;
  final int nearKm;
  final int maxKm;
  final int minHandoffMinutes;
  final int minScore;
  final int responseHours;
  final int version;
  final DateTime? updatedAt;

  factory MatchingSettings.fromJson(Map<String, dynamic> j) => MatchingSettings(
    weights: MatchWeights.fromJson(j['weights'] as Map<String, dynamic>),
    nearKm: j['near_distance_km'] as int,
    maxKm: j['max_distance_km'] as int,
    minHandoffMinutes: j['min_handoff_minutes'] as int,
    minScore: j['min_score'] as int,
    responseHours: j['response_window_hours'] as int,
    version: j['version'] as int,
    updatedAt: _ts(j['updated_at']),
  );

  Map<String, dynamic> toJson() => {
    'weights': weights.toJson(), 'near_distance_km': nearKm, 'max_distance_km': maxKm,
    'min_handoff_minutes': minHandoffMinutes, 'min_score': minScore, 'response_window_hours': responseHours,
  };
}

class SettingChange {
  const SettingChange({required this.at, required this.actorName, required this.versionAfter, required this.changes});

  final DateTime at;
  final String actorName;
  final int versionAfter;
  final List<(String field, String? oldValue, String? newValue)> changes;

  factory SettingChange.fromJson(Map<String, dynamic> j) => SettingChange(
    at: DateTime.parse(j['at'] as String),
    actorName: j['actor_name'] as String,
    versionAfter: j['version_after'] as int,
    changes: [
      for (final c in j['changes'] as List)
        ('${(c as Map)['field']}', c['old_value'] as String?, c['new_value'] as String?),
    ],
  );
}

/// PFR-AIDM-05: what administrators see besides the detail.
class AdminMatchDetail {
  const AdminMatchDetail({
    required this.match,
    required this.donor,
    required this.receiver,
    required this.offerPickup,
    required this.requestAddress,
    required this.source,
    required this.explanationAi,
    this.aiReason,
    this.minScoreUsed,
    this.distanceKm,
    this.bestOverlap,
  });

  final MatchDetail match;
  final OrgRef donor;
  final OrgRef receiver;
  final MatchLocation offerPickup;
  final MatchLocation requestAddress;
  final String? aiReason;
  final SuitabilitySource source;
  final bool explanationAi;
  final int? minScoreUsed;
  final double? distanceKm;
  final String? bestOverlap; // "2026-12-01 10:00–12:00 (120 min)"

  factory AdminMatchDetail.fromJson(Map<String, dynamic> j) {
    final o = j['best_overlap'] as Map<String, dynamic>?;
    return AdminMatchDetail(
      match: MatchDetail.fromJson(j['match'] as Map<String, dynamic>),
      donor: OrgRef.fromJson(j['donor'] as Map<String, dynamic>),
      receiver: OrgRef.fromJson(j['receiver'] as Map<String, dynamic>),
      offerPickup: MatchLocation.fromJson(j['offer_pickup'] as Map<String, dynamic>),
      requestAddress: MatchLocation.fromJson(j['request_address'] as Map<String, dynamic>),
      aiReason: j['ai_reason'] as String?,
      source: SuitabilitySource.parse(j['suitability_source']),
      explanationAi: j['explanation_source'] == 'AI',
      minScoreUsed: j['min_score_used'] as int?,
      distanceKm: j['distance_km'] == null ? null : _num(j['distance_km']),
      bestOverlap: o == null ? null : '${o['date']} ${o['start_time']}–${o['end_time']} (${o['minutes']})',
    );
  }
}
