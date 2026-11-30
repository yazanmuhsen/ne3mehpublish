import '../../../core/api/api_client.dart';
import '../../ovam/data/models.dart' show PageResult;
import 'models.dart';
import 'review_repository.dart';

class ApiReviewRepository implements ReviewRepository {
  ApiReviewRepository(this._api);

  final ApiClient _api;

  @override
  Future<Review> submit(String donationId, ReviewInput input, {required String clientRequestId}) async =>
      Review.fromJson((await _api.postJson('/donations/$donationId/reviews', input.toJson(clientRequestId)))['review'] as Map<String, dynamic>);

  @override
  Future<ReviewPage> organizationReviews(String organizationId, {int page = 1}) async =>
      ReviewPage.fromJson(await _api.getJson('/organizations/$organizationId/reviews', query: {'page': page}));

  @override
  Future<void> report(String reviewId, String reason, {required String clientRequestId}) async {
    await _api.postJson('/reviews/$reviewId/reports', {'client_request_id': clientRequestId, 'reason': reason});
  }

  @override
  Future<PageResult<ProblemReport>> reviewReports({ReportStatus? status, int page = 1}) async {
    final j = await _api.getJson('/admin/reports', query: {'type': 'REVIEW', 'status': status?.api, 'page': page});
    return PageResult(
      items: [for (final r in j['items'] as List) ProblemReport.fromJson(r as Map<String, dynamic>)],
      page: j['page'] as int,
      total: j['total'] as int,
    );
  }

  @override
  Future<(ProblemReport, Review?)> reviewReport(String reportId) async {
    final j = await _api.getJson('/admin/reports/$reportId');
    final r = j['review'];
    return (ProblemReport.fromJson(j['report'] as Map<String, dynamic>), r == null ? null : Review.fromJson(r as Map<String, dynamic>));
  }

  @override
  Future<Review> moderate(String reviewId, ModerationDecision decision, String reason) async =>
      Review.fromJson((await _api.postJson('/admin/reviews/$reviewId/${decision.name}', {'reason': reason}))['review'] as Map<String, dynamic>);
}
