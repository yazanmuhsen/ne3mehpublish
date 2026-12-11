import '../../core/backend.dart';

/// Module 2.13 Organization Ratings and Reviews (ORR)
class ReviewsApi {
  /// POST /donations/{id}/reviews · FR-ORR-01..04
  static Future<void> submitReview(String donationId, Map<String, Object?> ratings) =>
      Backend.request<void>('POST', '/donations/$donationId/reviews', body: ratings, sample: null);

  /// POST /reviews/{id}/reports · FR-ORR-07
  static Future<void> reportReview(String reviewId, String reason) =>
      Backend.request<void>('POST', '/reviews/$reviewId/reports', body: {'reason': reason}, sample: null);
}
