import '../../aidm/data/models.dart' show OrgRef;
import '../../ovam/data/models.dart' show PageResult, Rating;

/// Module 2.13 (docs/contracts/orr.md).
enum ReviewDirection {
  receiverReviewsDonor('RECEIVER_REVIEWS_DONOR'),
  donorReviewsReceiver('DONOR_REVIEWS_RECEIVER');

  const ReviewDirection(this.api);
  final String api;

  static ReviewDirection parse(Object? v) => values.firstWhere((x) => x.api == v);
}

enum ReviewVisibility {
  visible('VISIBLE'),
  removed('REMOVED');

  const ReviewVisibility(this.api);
  final String api;

  static ReviewVisibility parse(Object? v) => values.firstWhere((x) => x.api == v, orElse: () => visible);
}

/// The ratings a review carries, per direction (FR-ORR-01…03).
enum RatingField {
  overall('overall_rating'),
  quality('quality_rating'),
  condition('condition_rating'),
  freshness('freshness_rating'),
  communication('communication_rating'),
  coordination('coordination_rating'),
  punctuality('punctuality_rating');

  const RatingField(this.api);
  final String api;

  static List<RatingField> of(ReviewDirection d, {required bool food}) => d == ReviewDirection.receiverReviewsDonor
      ? [overall, quality, condition, if (food) freshness]
      : [overall, communication, coordination, punctuality];
}

Rating? parseRating(Object? r) =>
    r is Map ? Rating(average: (r['average'] as num).toDouble(), count: r['count'] as int) : null;

class Review {
  const Review({
    required this.id,
    required this.donationId,
    required this.direction,
    required this.reviewer,
    required this.reviewee,
    required this.ratings,
    required this.quantityMatched,
    required this.comment,
    required this.visibility,
    required this.createdAt,
  });

  final String id;
  final String donationId;
  final ReviewDirection direction;
  final OrgRef reviewer;
  final OrgRef reviewee;
  final Map<RatingField, int> ratings;
  final bool? quantityMatched;
  final String? comment;
  final ReviewVisibility visibility;
  final DateTime createdAt;

  int get overall => ratings[RatingField.overall]!;
  bool get removed => visibility == ReviewVisibility.removed;

  factory Review.fromJson(Map<String, dynamic> j) => Review(
    id: j['id'] as String,
    donationId: j['donation_id'] as String,
    direction: ReviewDirection.parse(j['direction']),
    reviewer: OrgRef.fromJson(j['reviewer'] as Map<String, dynamic>),
    reviewee: OrgRef.fromJson(j['reviewee'] as Map<String, dynamic>),
    ratings: {for (final f in RatingField.values) if (j[f.api] != null) f: j[f.api] as int},
    quantityMatched: j['quantity_matched'] as bool?,
    comment: j['comment'] as String?,
    visibility: ReviewVisibility.parse(j['visibility']),
    createdAt: DateTime.parse(j['created_at'] as String),
  );
}

/// One page of an organization's reviews plus its rating (null = "No ratings yet", FR-ORR-05).
class ReviewPage extends PageResult<Review> {
  const ReviewPage({required super.items, required super.page, required super.total, required this.rating});

  final Rating? rating;

  factory ReviewPage.fromJson(Map<String, dynamic> j) => ReviewPage(
    items: [for (final r in j['items'] as List) Review.fromJson(r as Map<String, dynamic>)],
    page: j['page'] as int,
    total: j['total'] as int,
    rating: parseRating(j['rating']),
  );
}

class ReviewInput {
  const ReviewInput({required this.ratings, this.quantityMatched, this.comment});

  final Map<RatingField, int> ratings;
  final bool? quantityMatched;
  final String? comment;

  Map<String, Object?> toJson(String clientRequestId) => {
    'client_request_id': clientRequestId,
    for (final e in ratings.entries) e.key.api: e.value,
    if (quantityMatched != null) 'quantity_matched': quantityMatched,
    'comment': (comment ?? '').trim().isEmpty ? null : comment!.trim(),
  };
}

enum ReportStatus {
  open('OPEN'),
  underInvestigation('UNDER_INVESTIGATION'),
  resolved('RESOLVED');

  const ReportStatus(this.api);
  final String api;

  static ReportStatus parse(Object? v) => values.firstWhere((x) => x.api == v, orElse: () => open);
}

/// A queue entry (openapi ProblemReport), read by the administrator moderation screens.
class ProblemReport {
  const ProblemReport({
    required this.id,
    required this.type,
    required this.status,
    required this.description,
    required this.reporter,
    required this.parties,
    required this.reviewId,
    required this.donationId,
    required this.resolutionText,
    required this.resolvedAt,
    required this.createdAt,
    this.notes = const [],
  });

  final String id;
  final String type;
  final ReportStatus status;
  final String description;
  final OrgRef reporter;
  final List<OrgRef> parties;
  final String? reviewId;
  final String? donationId;
  final String? resolutionText;
  final DateTime? resolvedAt;
  final DateTime createdAt;
  final List<ReportNote> notes; // module 2.11 (internal, append-only)

  factory ProblemReport.fromJson(Map<String, dynamic> j) => ProblemReport(
    id: j['id'] as String,
    type: j['type'] as String,
    status: ReportStatus.parse(j['status']),
    description: j['description'] as String,
    reporter: OrgRef.fromJson(j['reporter'] as Map<String, dynamic>),
    parties: [for (final p in j['parties'] as List? ?? const []) OrgRef.fromJson(p as Map<String, dynamic>)],
    reviewId: j['review_id'] as String?,
    donationId: j['donation_id'] as String?,
    resolutionText: j['resolution_text'] as String?,
    resolvedAt: j['resolved_at'] == null ? null : DateTime.parse(j['resolved_at'] as String),
    createdAt: DateTime.parse(j['created_at'] as String),
    notes: [for (final n in j['notes'] as List? ?? const []) ReportNote.fromJson(n as Map<String, dynamic>)],
  );
}

class ReportNote {
  const ReportNote({required this.id, required this.adminName, required this.body, required this.createdAt});

  final String id;
  final String adminName;
  final String body;
  final DateTime createdAt;

  factory ReportNote.fromJson(Map<String, dynamic> j) => ReportNote(
    id: j['id'] as String,
    adminName: j['admin_name'] as String,
    body: j['body'] as String,
    createdAt: DateTime.parse(j['created_at'] as String),
  );
}

enum ModerationDecision { keep, remove }
