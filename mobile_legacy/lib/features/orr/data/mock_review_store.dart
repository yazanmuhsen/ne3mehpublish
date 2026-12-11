import '../../../core/api/api_exception.dart';
import '../../aidm/data/models.dart' show MatchSide;
import '../../auth/data/models.dart';
import '../../dcc/data/mock_donation_store.dart';
import '../../dcm/data/models.dart' show OfferStatus;
import '../../ovam/data/mock_backend.dart';
import '../../ovam/data/models.dart' show PageResult, Rating;
import 'models.dart';

/// In-memory stand-in for the module 2.13 backend (docs/contracts/orr.md), answering in the contract's JSON.
class MockReviewStore {
  MockReviewStore(this.donations, {bool seed = true}) {
    donations.reviewed = (donationId, side) => _reviews.any((r) => r['donation_id'] == donationId && r['side'] == side);
    if (seed) _seed();
    _refreshRatings();
  }

  final MockDonationStore donations;
  MockBackend get backend => donations.backend;
  final List<Map<String, dynamic>> _reviews = [];
  final List<Map<String, dynamic>> _reports = [];
  int _ids = 1;

  DateTime get _now => backend.now;

  static const _receiverFields = {'overall_rating', 'quality_rating', 'condition_rating', 'freshness_rating'};
  static const _donorFields = {'overall_rating', 'communication_rating', 'coordination_rating', 'punctuality_rating'};

  // ------------------------------------------------------------------------------------ helpers

  Map<String, dynamic> _ref(String id) {
    final a = backend.view(id);
    return {'id': a.id, 'name': a.name, 'org_type': a.orgType?.api}; // the current name (FR-ORR-06)
  }

  Review _out(Map<String, dynamic> r) => Review.fromJson({
    ...r,
    'reviewer': _ref(r['reviewer_id'] as String),
    'reviewee': _ref(r['reviewee_id'] as String),
  });

  Rating? ratingOf(String accountId) {
    final mine = _reviews.where((r) => r['reviewee_id'] == accountId && r['visibility'] == 'VISIBLE').toList();
    if (mine.isEmpty) return null;
    final sum = mine.fold<int>(0, (s, r) => s + (r['overall_rating'] as int));
    return Rating(average: (sum * 10 / mine.length).round() / 10, count: mine.length);
  }

  void _refreshRatings() {
    for (final id in {for (final r in _reviews) r['reviewee_id'] as String, 'mock-2', 'mock-3'}) {
      backend.setRating(id, ratingOf(id));
    }
  }

  Account _org() {
    final me = backend.me();
    if (me.isAdmin) throw const ApiException('FORBIDDEN', statusCode: 403);
    if (me.status != AccountStatus.approved) throw const ApiException('ACCOUNT_NOT_APPROVED', statusCode: 403);
    return me;
  }

  void _admin() {
    if (!backend.me().isAdmin) throw const ApiException('FORBIDDEN', statusCode: 403);
  }

  static Never _field(String field, String code) =>
      throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: [FieldError(field, code)]);

  String _reason(String? value) {
    final t = (value ?? '').trim();
    if (t.isEmpty) _field('reason', 'REASON_REQUIRED');
    if (t.length > 500) _field('reason', 'LENGTH_INVALID');
    return t;
  }

  // ------------------------------------------------------------------------------------ endpoints

  Review submit(String donationId, ReviewInput input, {required String clientRequestId}) {
    final me = _org();
    final again = _reviews.where((r) => r['reviewer_id'] == me.id && r['crid'] == clientRequestId).firstOrNull;
    if (again != null) return _out(again);
    final d = donations.get(donationId); // 404 for anyone but the two parties (FR-ORR-08)
    if (d.offerStatus != OfferStatus.completed) {
      throw ApiException('INVALID_STATUS', statusCode: 409, currentStatus: d.offerStatus.api);
    }
    final side = d.mySide!;
    if (_reviews.any((r) => r['donation_id'] == donationId && r['side'] == side.api)) {
      throw const ApiException('ALREADY_EXISTS', statusCode: 409);
    }
    final byCharity = side == MatchSide.receiver;
    final allowed = byCharity ? _receiverFields : _donorFields;
    final food = d.offer.category.isFood;
    final values = {for (final e in input.ratings.entries) e.key.api: e.value};
    for (final f in values.keys) {
      if (!allowed.contains(f) || (f == 'freshness_rating' && !food)) _field(f, 'VALUE_OUT_OF_RANGE');
    }
    for (final f in allowed) {
      if (f == 'freshness_rating' && !food) continue;
      final v = values[f];
      if (v == null) _field(f, 'FIELD_REQUIRED');
      if (v < 1 || v > 5) _field(f, 'VALUE_OUT_OF_RANGE');
    }
    if (byCharity && input.quantityMatched == null) _field('quantity_matched', 'FIELD_REQUIRED');
    final comment = (input.comment ?? '').trim();
    if (comment.length > 500) _field('comment', 'LENGTH_INVALID');
    final r = <String, dynamic>{
      'id': 'mock-review-${_ids++}', 'donation_id': donationId, 'side': side.api, 'crid': clientRequestId,
      'direction': (byCharity ? ReviewDirection.receiverReviewsDonor : ReviewDirection.donorReviewsReceiver).api,
      'reviewer_id': me.id, 'reviewee_id': byCharity ? d.donor.id : d.receiver.id,
      for (final f in RatingField.values) f.api: values[f.api],
      'quantity_matched': byCharity ? input.quantityMatched : null,
      'comment': comment.isEmpty ? null : comment, 'visibility': 'VISIBLE', 'created_at': _now.toIso8601String(),
    };
    _reviews.add(r);
    _refreshRatings();
    return _out(r);
  }

  ReviewPage organizationReviews(String organizationId, {int page = 1}) {
    final admin = backend.me().isAdmin;
    if (!admin) {
      _org();
      backend.organization(organizationId); // 404 unless the profile is visible
    }
    final all = _reviews
        .where((r) => r['reviewee_id'] == organizationId && (admin || r['visibility'] == 'VISIBLE'))
        .toList()
      ..sort((a, b) => (b['created_at'] as String).compareTo(a['created_at'] as String));
    final p = _page(all.map(_out).toList(), page);
    return ReviewPage(items: p.items, page: p.page, total: p.total, rating: ratingOf(organizationId));
  }

  void report(String reviewId, String reason, {required String clientRequestId}) {
    final me = _org();
    final r = _reviews.where((x) => x['id'] == reviewId && x['visibility'] == 'VISIBLE').firstOrNull;
    if (r == null) throw const ApiException('NOT_FOUND', statusCode: 404);
    backend.organization(r['reviewee_id'] as String);
    final text = _reason(reason);
    if (_reports.any((x) => x['reporter_id'] == me.id && x['crid'] == clientRequestId)) return;
    if (_reports.any((x) => x['review_id'] == reviewId && x['reporter_id'] == me.id && x['status'] != 'RESOLVED')) {
      throw const ApiException('ALREADY_EXISTS', statusCode: 409);
    }
    final id = 'mock-review-report-${_ids++}';
    _reports.add({'id': id, 'review_id': reviewId, 'reporter_id': me.id, 'crid': clientRequestId, 'description': text, 'status': 'OPEN',
                  'resolution_text': null, 'resolved_at': null, 'created_at': _now.toIso8601String()});
    backend.notify(me.id, 'REPORT_RECEIVED', {'report_id': id});
  }

  ProblemReport _reportOut(Map<String, dynamic> x) {
    final r = _reviews.firstWhere((v) => v['id'] == x['review_id']);
    return ProblemReport.fromJson({
      ...x, 'type': 'REVIEW', 'problem_type': null, 'donation_id': null,
      'reporter': _ref(x['reporter_id'] as String),
      'parties': [_ref(r['reviewer_id'] as String), _ref(r['reviewee_id'] as String)],
    });
  }

  PageResult<ProblemReport> reviewReports({ReportStatus? status, int page = 1}) {
    _admin();
    final all = _reports.where((x) => status == null || x['status'] == status.api).toList()
      ..sort((a, b) => (b['created_at'] as String).compareTo(a['created_at'] as String));
    return _page(all.map(_reportOut).toList(), page);
  }

  (ProblemReport, Review?) reviewReport(String reportId) {
    _admin();
    final x = _reports.where((r) => r['id'] == reportId).firstOrNull;
    if (x == null) throw const ApiException('NOT_FOUND', statusCode: 404);
    return (_reportOut(x), _out(_reviews.firstWhere((v) => v['id'] == x['review_id'])));
  }

  Review moderate(String reviewId, ModerationDecision decision, String reason) {
    _admin();
    final text = _reason(reason);
    final r = _reviews.where((x) => x['id'] == reviewId).firstOrNull;
    if (r == null) throw const ApiException('NOT_FOUND', statusCode: 404);
    final open = _reports.where((x) => x['review_id'] == reviewId && x['status'] != 'RESOLVED').toList();
    if (open.isEmpty) throw const ApiException('NO_OPEN_REPORT', statusCode: 409);
    if (r['visibility'] != 'VISIBLE') throw ApiException('INVALID_STATUS', statusCode: 409, currentStatus: r['visibility'] as String);
    if (decision == ModerationDecision.remove) r['visibility'] = 'REMOVED';
    for (final x in open) {
      x
        ..['status'] = 'RESOLVED'
        ..['resolution_text'] = text
        ..['resolved_at'] = _now.toIso8601String();
    }
    final params = {'review_id': reviewId, 'decision': decision == ModerationDecision.keep ? 'KEEP' : 'REMOVE'};
    for (final id in {r['reviewer_id'] as String, for (final x in open) x['reporter_id'] as String}) {
      backend.notify(id, 'REVIEW_DECISION', params);
    }
    _refreshRatings();
    return _out(r);
  }

  // ------------------------------------------------------------------------------------ test hooks

  int reportCountFor(String reviewId) => _reports.where((x) => x['review_id'] == reviewId).length;
  String visibilityOf(String reviewId) => _reviews.firstWhere((r) => r['id'] == reviewId)['visibility'] as String;

  PageResult<T> _page<T>(List<T> all, int page) =>
      PageResult(items: all.skip((page - 1) * 20).take(20).toList(), page: page, total: all.length);

  // ------------------------------------------------------------------------------------ seed

  void _seed() {
    String ago(int days) => _now.subtract(Duration(days: days)).toIso8601String();
    Map<String, dynamic> review(String id, String donation, String side, String reviewer, String reviewee, int days, Map<String, Object?> v,
            String? comment) =>
        {'id': id, 'donation_id': donation, 'side': side, 'crid': id, 'reviewer_id': reviewer, 'reviewee_id': reviewee,
         'direction': side == 'RECEIVER' ? 'RECEIVER_REVIEWS_DONOR' : 'DONOR_REVIEWS_RECEIVER',
         for (final f in RatingField.values) f.api: v[f.api], 'quantity_matched': v['quantity_matched'],
         'comment': comment, 'visibility': 'VISIBLE', 'created_at': ago(days)};
    _reviews.addAll([
      review('mock-review-a', 'mock-old-1', 'RECEIVER', 'mock-3', 'mock-2', 20,
          {'overall_rating': 5, 'quality_rating': 5, 'condition_rating': 5, 'freshness_rating': 5, 'quantity_matched': true},
          'وجبات ساخنة ومغلفة بعناية، شكراً لكم.'),
      review('mock-review-b', 'mock-old-2', 'RECEIVER', 'mock-3', 'mock-2', 10,
          {'overall_rating': 4, 'quality_rating': 4, 'condition_rating': 4, 'freshness_rating': 3, 'quantity_matched': false},
          'The quantity was a little less than agreed.'),
      review('mock-review-c', 'mock-old-1', 'DONOR', 'mock-2', 'mock-3', 19,
          {'overall_rating': 2, 'communication_rating': 2, 'coordination_rating': 3, 'punctuality_rating': 1}, 'تأخروا ساعتين عن الموعد.'),
    ]);
    _reports.add({'id': 'mock-review-report-0', 'review_id': 'mock-review-c', 'reporter_id': 'mock-3', 'crid': 'rr0',
                  'description': 'The delay was agreed by phone; this review is unfair.', 'status': 'OPEN',
                  'resolution_text': null, 'resolved_at': null, 'created_at': ago(1)});
  }
}
