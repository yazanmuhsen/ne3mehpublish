import '../../ovam/data/models.dart' show PageResult;
import 'mock_review_store.dart';
import 'models.dart';
import 'review_repository.dart';

class MockReviewRepository implements ReviewRepository {
  MockReviewRepository(this.store);

  final MockReviewStore store;

  Future<T> _run<T>(T Function() fn) async {
    await store.backend.tick();
    return fn();
  }

  @override
  Future<Review> submit(String donationId, ReviewInput input, {required String clientRequestId}) =>
      _run(() => store.submit(donationId, input, clientRequestId: clientRequestId));

  @override
  Future<ReviewPage> organizationReviews(String organizationId, {int page = 1}) => _run(() => store.organizationReviews(organizationId, page: page));

  @override
  Future<void> report(String reviewId, String reason, {required String clientRequestId}) =>
      _run(() => store.report(reviewId, reason, clientRequestId: clientRequestId));

  @override
  Future<PageResult<ProblemReport>> reviewReports({ReportStatus? status, int page = 1}) => _run(() => store.reviewReports(status: status, page: page));

  @override
  Future<(ProblemReport, Review?)> reviewReport(String reportId) => _run(() => store.reviewReport(reportId));

  @override
  Future<Review> moderate(String reviewId, ModerationDecision decision, String reason) => _run(() => store.moderate(reviewId, decision, reason));
}
