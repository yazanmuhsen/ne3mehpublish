import '../../core/backend.dart';

/// Module 2.5 AI-Powered Donation Matching (AIDM).
enum MatchState { waiting, confirmed, rejected }

class MatchingApi {
  /// POST /matches/{id}/accept · FR-AIDM-06/07
  /// Returns waiting (first acceptance) or confirmed (second acceptance).
  static Future<MatchState> accept(String id) =>
      Backend.request('POST', '/matches/$id/accept', sample: MatchState.waiting);

  /// POST /matches/{id}/reject · FR-AIDM-06 (optional reason ≤ 500, shown to the other side)
  static Future<void> reject(String id, String reason) =>
      Backend.request<void>('POST', '/matches/$id/reject', body: {'reason': reason}, sample: null);
}
