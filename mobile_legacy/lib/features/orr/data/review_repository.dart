import '../../ovam/data/models.dart' show PageResult;
import 'models.dart';

/// Module 2.13 (docs/contracts/orr.md). Implemented by MockReviewRepository and ApiReviewRepository.
abstract interface class ReviewRepository {
  Future<Review> submit(String donationId, ReviewInput input, {required String clientRequestId});

  Future<ReviewPage> organizationReviews(String organizationId, {int page = 1});

  Future<void> report(String reviewId, String reason, {required String clientRequestId});

  Future<PageResult<ProblemReport>> reviewReports({ReportStatus? status, int page = 1});

  Future<(ProblemReport, Review?)> reviewReport(String reportId);

  Future<Review> moderate(String reviewId, ModerationDecision decision, String reason);
}
