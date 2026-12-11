import '../../core/backend.dart';

/// Module 2.13 Organization Ratings and Reviews (ORR)
class ReviewsApi {
  /// POST /donations/{id}/reviews · FR-ORR-01..04
  /// Charity → business: overall, quality, condition, freshness (food), quantity_matched.
  /// Business → charity: overall, communication, coordination, punctuality.
  static Future<void> submitReview(String donationId, Map<String, Object?> ratings) =>
      Backend.request<void>('POST', '/donations/$donationId/reviews',
          body: {'client_request_id': Backend.newId(), ...ratings}, sample: null);

  /// POST /reviews/{id}/reports · FR-ORR-07
  static Future<void> reportReview(String reviewId, String reason) => Backend.request<void>('POST', '/reviews/$reviewId/reports',
      body: {'client_request_id': Backend.newId(), 'reason': reason}, sample: null);
}
