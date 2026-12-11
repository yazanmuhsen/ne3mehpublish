import '../../core/backend.dart';

/// Module 2.5 AI-Powered Donation Matching (AIDM).
enum MatchState { waiting, confirmed, rejected }

class MatchingApi {
  /// GET /matches/inbox?filter= · PFR-AIDM-02 (live only)
  /// filter: NEEDS_RESPONSE, WAITING, CONFIRMED or CLOSED
  static Future<List<Map<String, dynamic>>> inbox(String filter) =>
      allPages('/matches/inbox', query: {'filter': filter}, maxPages: 2);

  /// GET /matches/{id} · FR-AIDM-05 (live only)
  static Future<Map<String, dynamic>> detail(String id) async =>
      ((await Backend.call('GET', '/matches/$id')) as Map)['match'] as Map<String, dynamic>;

  /// GET /browse/offers?category= · PFR-AIDM-03 (live only): {items, featured}
  static Future<Map<String, dynamic>> browse({String? category}) async =>
      (await Backend.call('GET', '/browse/offers', query: {'category': category}) as Map).cast<String, dynamic>();

  /// GET /browse/offers/{id} → my_match_id (live only)
  static Future<String?> myMatchOn(String offerId) async =>
      ((await Backend.call('GET', '/browse/offers/$offerId')) as Map)['my_match_id'] as String?;

  /// POST /matches/{id}/accept · FR-AIDM-06/07
  /// Returns waiting (first acceptance) or confirmed (second acceptance).
  static Future<MatchState> accept(String id) => Backend.request('POST', '/matches/$id/accept',
      sample: MatchState.waiting, parse: (j) => j['confirmed'] == true ? MatchState.confirmed : MatchState.waiting);

  /// POST /matches/{id}/reject · FR-AIDM-06 (optional reason ≤ 500, shown to the other side)
  static Future<void> reject(String id, String reason) =>
      Backend.request<void>('POST', '/matches/$id/reject', body: {'reason': reason.isEmpty ? null : reason}, sample: null);
}
