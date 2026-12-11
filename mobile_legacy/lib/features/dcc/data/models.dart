/// Module 2.6 models (docs/contracts/dcc.md). A donation is a match with confirmed_at (D-19).
library;

import '../../aidm/data/models.dart' show MatchLocation, MatchSide, MatchStatus, OrgRef, PublicOffer, PublicRequest;
import '../../dcm/data/models.dart';

enum DonationView {
  active('ACTIVE'),
  completed('COMPLETED'),
  cancelled('CANCELLED');

  const DonationView(this.api);
  final String api;

  static DonationView parse(Object? v) => values.firstWhere((x) => x.api == v, orElse: () => active);
}

enum TransportMethod {
  donorDelivers('DONOR_DELIVERS'),
  charityCollects('CHARITY_COLLECTS'),
  other('OTHER');

  const TransportMethod(this.api);
  final String api;

  static TransportMethod parse(Object? v) => values.firstWhere((x) => x.api == v, orElse: () => other);
}

enum ArrangementStatus {
  proposed('PROPOSED'),
  agreed('AGREED'),
  rejected('REJECTED');

  const ArrangementStatus(this.api);
  final String api;

  static ArrangementStatus parse(Object? v) => values.firstWhere((x) => x.api == v, orElse: () => proposed);
}

enum ProblemType {
  noShow('NO_SHOW'),
  itemMismatch('ITEM_MISMATCH'),
  qualityIssue('QUALITY_ISSUE'),
  conduct('CONDUCT'),
  other('OTHER');

  const ProblemType(this.api);
  final String api;
}

/// The 2.6 part of allowed_actions (C13).
enum DonationAction {
  propose('PROPOSE_ARRANGEMENT'),
  accept('ACCEPT_ARRANGEMENT'),
  reject('REJECT_ARRANGEMENT'),
  editContact('EDIT_CONTACT'),
  report('REPORT_PROBLEM'),
  cancelOffer('CANCEL_OFFER'),
  confirmHandedOver('CONFIRM_HANDED_OVER'),
  confirmReceived('CONFIRM_RECEIVED'),
  confirmDidNotHappen('CONFIRM_DID_NOT_HAPPEN'),
  review('REVIEW'),
  adminMoveUnderReview('ADMIN_MOVE_UNDER_REVIEW'),
  adminExtend('ADMIN_EXTEND'),
  adminComplete('ADMIN_COMPLETE'),
  adminCancel('ADMIN_CANCEL');

  const DonationAction(this.api);
  final String api;

  static DonationAction? parse(Object? v) => values.where((x) => x.api == v).firstOrNull;
}

class DonationSummary {
  const DonationSummary({
    required this.id,
    required this.view,
    required this.offerStatus,
    required this.itemName,
    required this.category,
    required this.quantity,
    required this.unit,
    required this.counterparty,
    required this.confirmedAt,
    this.underReviewAgeHours,
    this.highlight = false,
  });

  final String id;
  final DonationView view;
  final OfferStatus offerStatus;
  final int? underReviewAgeHours;
  final bool highlight;
  final String itemName;
  final OfferCategory category;
  final String quantity;
  final OfferUnit unit;
  final OrgRef counterparty;
  final DateTime confirmedAt;

  factory DonationSummary.fromJson(Map<String, dynamic> j) => DonationSummary(
    id: j['id'] as String,
    view: DonationView.parse(j['view']),
    offerStatus: OfferStatus.parse(j['offer_status']),
    itemName: j['item_name'] as String,
    category: OfferCategory.parse(j['category']),
    quantity: '${j['offer_quantity']}',
    unit: OfferUnit.parse(j['unit']),
    counterparty: OrgRef.fromJson(j['counterparty'] as Map<String, dynamic>),
    confirmedAt: DateTime.parse(j['confirmed_at'] as String),
    underReviewAgeHours: j['under_review_age_hours'] as int?,
    highlight: j['highlight'] as bool? ?? false,
  );
}

/// Transport method, date, start time, location and notes (one proposal or the agreed values).
class ArrangementValues {
  const ArrangementValues({required this.method, required this.date, required this.startTime, required this.location, this.notes});

  final TransportMethod method;
  final DateTime date;
  final String startTime;
  final String location;
  final String? notes;

  factory ArrangementValues.fromJson(Map<String, dynamic> j) => ArrangementValues(
    method: TransportMethod.parse(j['transport_method']),
    date: parseDate(j['date'] as String),
    startTime: j['start_time'] as String,
    location: j['location_text'] as String,
    notes: j['notes'] as String?,
  );

  Map<String, Object?> toJson() => {
    'transport_method': method.api, 'date': formatApiDate(date), 'start_time': startTime, 'location_text': location,
    'notes': (notes ?? '').trim().isEmpty ? null : notes!.trim(),
  };
}

class Arrangement {
  const Arrangement({
    required this.status,
    required this.version,
    required this.canAccept,
    required this.canReject,
    this.proposedBy,
    this.proposal,
    this.agreed,
    this.agreedAt,
  });

  final ArrangementStatus status;
  final int version;
  final MatchSide? proposedBy;
  final ArrangementValues? proposal;
  final ArrangementValues? agreed;
  final DateTime? agreedAt;
  final bool canAccept;
  final bool canReject;

  factory Arrangement.fromJson(Map<String, dynamic> j) => Arrangement(
    status: ArrangementStatus.parse(j['status']),
    version: j['version'] as int,
    proposedBy: j['proposed_by_side'] == null ? null : MatchSide.parse(j['proposed_by_side']),
    proposal: j['proposal'] is Map<String, dynamic> ? ArrangementValues.fromJson(j['proposal'] as Map<String, dynamic>) : null,
    agreed: j['agreed'] is Map<String, dynamic> ? ArrangementValues.fromJson(j['agreed'] as Map<String, dynamic>) : null,
    agreedAt: j['agreed_at'] == null ? null : DateTime.parse(j['agreed_at'] as String),
    canAccept: j['can_accept'] as bool? ?? false,
    canReject: j['can_reject'] as bool? ?? false,
  );
}

class HandoffContact {
  const HandoffContact({required this.side, required this.name, required this.phone});

  final MatchSide side;
  final String name;
  final String phone;

  factory HandoffContact.fromJson(Map<String, dynamic> j) =>
      HandoffContact(side: MatchSide.parse(j['side']), name: j['name'] as String, phone: j['phone'] as String);
}

class ArrangementPrefill {
  const ArrangementPrefill({this.date, this.startTime, this.locations = const {}});

  final DateTime? date;
  final String? startTime;
  final Map<TransportMethod, String> locations;

  factory ArrangementPrefill.fromJson(Map<String, dynamic>? j) => ArrangementPrefill(
    date: j?['date'] == null ? null : parseDate(j!['date'] as String),
    startTime: j?['start_time'] as String?,
    locations: {
      for (final e in ((j?['locations'] as Map<String, dynamic>?) ?? const {}).entries) TransportMethod.parse(e.key): '${e.value}',
    },
  );
}

class TimelineEntry {
  const TimelineEntry({required this.at, required this.source, required this.event, required this.actorName, this.detail});

  final DateTime at;
  final String source;
  final String event;
  final String actorName;
  final String? detail;

  factory TimelineEntry.fromJson(Map<String, dynamic> j) => TimelineEntry(
    at: DateTime.parse(j['at'] as String), source: j['source'] as String, event: j['event'] as String,
    actorName: j['actor_name'] as String, detail: j['detail'] as String?,
  );
}

class ReportRef {
  const ReportRef({required this.id, required this.status, required this.createdAt});

  final String id;
  final String status;
  final DateTime createdAt;

  factory ReportRef.fromJson(Map<String, dynamic> j) =>
      ReportRef(id: j['id'] as String, status: j['status'] as String, createdAt: DateTime.parse(j['created_at'] as String));
}

class Donation {
  const Donation({
    required this.id,
    required this.view,
    required this.offerStatus,
    required this.matchStatus,
    required this.offer,
    required this.request,
    required this.donor,
    required this.receiver,
    required this.contacts,
    required this.canRead,
    required this.canPost,
    required this.actions,
    required this.timeline,
    required this.confirmedAt,
    required this.prefill,
    this.mySide,
    this.counted,
    this.pickup,
    this.requestLocation,
    this.arrangement,
    this.myOpenReport,
    this.confirmations = const [],
    this.outcome,
    this.underReview,
    this.received,
  });

  final String id;
  final DonationView view;
  final MatchSide? mySide; // null for administrators
  final OfferStatus offerStatus;
  final MatchStatus matchStatus;
  final PublicOffer offer;
  final PublicRequest request;
  final String? counted;
  final OrgRef donor;
  final OrgRef receiver;
  final MatchLocation? pickup;
  final MatchLocation? requestLocation;
  final Arrangement? arrangement;
  final ArrangementPrefill prefill;
  final List<HandoffContact> contacts;
  final bool canRead;
  final bool canPost;
  final ReportRef? myOpenReport;
  final Set<DonationAction> actions;
  final List<TimelineEntry> timeline;
  final DateTime confirmedAt;
  final List<HandoffConfirmation> confirmations;
  final DonationOutcome? outcome;
  final UnderReview? underReview;
  final String? received;

  HandoffConfirmation? confirmationOf(MatchSide side) => confirmations.where((c) => c.side == side).firstOrNull;
  bool can(DonationAction a) => actions.contains(a);
  HandoffContact? contactOf(MatchSide side) => contacts.where((c) => c.side == side).firstOrNull;
  OrgRef get counterparty => mySide == MatchSide.receiver ? donor : receiver;

  factory Donation.fromJson(Map<String, dynamic> j) => Donation(
    id: j['id'] as String,
    view: DonationView.parse(j['view']),
    mySide: j['my_side'] == null ? null : MatchSide.parse(j['my_side']),
    offerStatus: OfferStatus.parse(j['offer_status']),
    matchStatus: MatchStatus.parse(j['match_status']),
    offer: PublicOffer.fromJson(j['offer'] as Map<String, dynamic>),
    request: PublicRequest.fromJson(j['request'] as Map<String, dynamic>),
    counted: j['counted_quantity'] == null ? null : '${j['counted_quantity']}',
    donor: OrgRef.fromJson(j['donor'] as Map<String, dynamic>),
    receiver: OrgRef.fromJson(j['receiver'] as Map<String, dynamic>),
    pickup: j['pickup_location'] is Map<String, dynamic> ? MatchLocation.fromJson(j['pickup_location'] as Map<String, dynamic>) : null,
    requestLocation:
        j['request_location'] is Map<String, dynamic> ? MatchLocation.fromJson(j['request_location'] as Map<String, dynamic>) : null,
    arrangement: j['arrangement'] is Map<String, dynamic> ? Arrangement.fromJson(j['arrangement'] as Map<String, dynamic>) : null,
    prefill: ArrangementPrefill.fromJson(j['arrangement_prefill'] as Map<String, dynamic>?),
    contacts: [for (final c in (j['handoff_contacts'] as List? ?? const [])) HandoffContact.fromJson(c as Map<String, dynamic>)],
    canRead: (j['conversation'] as Map?)?['can_read'] as bool? ?? false,
    canPost: (j['conversation'] as Map?)?['can_post'] as bool? ?? false,
    myOpenReport: j['my_open_report'] is Map<String, dynamic> ? ReportRef.fromJson(j['my_open_report'] as Map<String, dynamic>) : null,
    actions: {for (final a in (j['allowed_actions'] as List? ?? const [])) ?DonationAction.parse(a)},
    timeline: [for (final t in (j['timeline'] as List? ?? const [])) TimelineEntry.fromJson(t as Map<String, dynamic>)],
    confirmedAt: DateTime.parse(j['confirmed_at'] as String),
    confirmations: [for (final c in (j['confirmations'] as List? ?? const [])) HandoffConfirmation.fromJson(c as Map<String, dynamic>)],
    outcome: j['outcome'] is Map<String, dynamic> ? DonationOutcome.fromJson(j['outcome'] as Map<String, dynamic>) : null,
    underReview: j['under_review'] is Map<String, dynamic> ? UnderReview.fromJson(j['under_review'] as Map<String, dynamic>) : null,
    received: j['received_quantity'] == null ? null : '${j['received_quantity']}',
  );
}

class Message {
  const Message({required this.id, required this.fromAdmin, required this.senderName, required this.mine, required this.body, required this.at});

  final String id;
  final bool fromAdmin;
  final String senderName;
  final bool mine;
  final String body;
  final DateTime at;

  factory Message.fromJson(Map<String, dynamic> j) => Message(
    id: j['id'] as String,
    fromAdmin: j['sender_type'] == 'ADMIN',
    senderName: j['sender_name'] as String,
    mine: j['mine'] as bool? ?? false,
    body: j['body'] as String,
    at: DateTime.parse(j['created_at'] as String),
  );
}

/// FR-THC-04 answers.
enum ConfirmationAnswer {
  handedOver('HANDED_OVER'),
  received('RECEIVED'),
  didNotHappen('DID_NOT_HAPPEN');

  const ConfirmationAnswer(this.api);
  final String api;

  static ConfirmationAnswer parse(Object? v) => values.firstWhere((x) => x.api == v, orElse: () => didNotHappen);
}

class HandoffConfirmation {
  const HandoffConfirmation({required this.side, required this.answer, required this.at, this.receivedQuantity, this.note, this.reason});

  final MatchSide side;
  final ConfirmationAnswer answer;
  final String? receivedQuantity;
  final String? note;
  final String? reason;
  final DateTime at;

  factory HandoffConfirmation.fromJson(Map<String, dynamic> j) => HandoffConfirmation(
    side: MatchSide.parse(j['side']),
    answer: ConfirmationAnswer.parse(j['answer']),
    receivedQuantity: j['received_quantity'] == null ? null : '${j['received_quantity']}',
    note: j['note'] as String?,
    reason: j['reason'] as String?,
    at: DateTime.parse(j['at'] as String),
  );
}

/// FR-THC-05: one per donation.
class DonationOutcome {
  const DonationOutcome({required this.outcome, required this.actorType, required this.at, this.reason});

  final String outcome; // COMPLETED / FAILED_COLLECTION / CANCELLED
  final String actorType;
  final String? reason;
  final DateTime at;

  factory DonationOutcome.fromJson(Map<String, dynamic> j) => DonationOutcome(
    outcome: j['outcome'] as String, actorType: j['actor_type'] as String, reason: j['reason'] as String?, at: DateTime.parse(j['at'] as String),
  );
}

class UnderReview {
  const UnderReview({required this.since, required this.route, required this.ageHours, this.deadline});

  final DateTime since;
  final String route;
  final DateTime? deadline;
  final int ageHours;

  factory UnderReview.fromJson(Map<String, dynamic> j) => UnderReview(
    since: DateTime.parse(j['since'] as String),
    route: j['route'] as String,
    deadline: j['review_deadline_at'] == null ? null : DateTime.parse(j['review_deadline_at'] as String),
    ageHours: j['age_hours'] as int? ?? 0,
  );
}

/// FR-DHT-04: combinable history filters and the sort (docs/contracts/dht.md).
class HistoryFilters {
  const HistoryFilters({this.view = DonationView.active, this.category, this.from, this.to, this.ascending = false});

  final DonationView view;
  final OfferCategory? category;
  final DateTime? from;
  final DateTime? to;
  final bool ascending;

  HistoryFilters copyWith({DonationView? view, OfferCategory? Function()? category, DateTime? Function()? from, DateTime? Function()? to,
      bool? ascending}) =>
      HistoryFilters(
        view: view ?? this.view,
        category: category != null ? category() : this.category,
        from: from != null ? from() : this.from,
        to: to != null ? to() : this.to,
        ascending: ascending ?? this.ascending,
      );

  Map<String, Object?> toQuery() => {
    'view': view.api,
    if (category != null) 'category': category!.api,
    if (from != null) 'from': formatApiDate(from!),
    if (to != null) 'to': formatApiDate(to!),
    'sort': ascending ? 'confirmed_at_asc' : 'confirmed_at_desc',
  };

  @override
  bool operator ==(Object other) =>
      other is HistoryFilters && other.view == view && other.category == category && other.from == from && other.to == to && other.ascending == ascending;

  @override
  int get hashCode => Object.hash(view, category, from, to, ascending);
}
