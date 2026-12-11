import '../../core/backend.dart';

/// Module 2.4 Charity Needs Management (CNM).
/// Browsing offers (PFR-AIDM-03) uses GET /browse/offers (matching_api.dart).
class RequestsApi {
  /// Request status as the screens number it:
  /// 0 Open, 1 Matched, 2 Fulfilled, 3 Closed, 4 Expired.
  static int statusIndex(Object? s) => switch (s) { 'MATCHED' => 1, 'FULFILLED' => 2, 'CLOSED' => 3, 'EXPIRED' => 4, _ => 0 };

  /// GET /requests/mine · PFR-CNM-01 (live only)
  static Future<List<Map<String, dynamic>>> mine() => allPages('/requests/mine');

  /// GET /requests/{id} (live only)
  static Future<Map<String, dynamic>> detail(String id) async =>
      ((await Backend.call('GET', '/requests/$id')) as Map)['request'] as Map<String, dynamic>;

  /// GET /requests/{id}/history (live only)
  static Future<Map<String, dynamic>> history(String id) async =>
      (await Backend.call('GET', '/requests/$id/history') as Map).cast<String, dynamic>();

  /// POST /requests · FR-CNM-01..03, 06. Returns the new request's id.
  static Future<String> createRequest(Map<String, Object?> fields) => Backend.request('POST', '/requests',
      body: {'client_request_id': Backend.newId(), ...fields},
      sample: 'request-1',
      parse: (j) => '${(j['request'] as Map)['id']}');

  /// PATCH /requests/{id} · FR-CNM-04 (only while Open; cancels open proposals)
  static Future<void> updateRequest(String id, Map<String, Object?> fields) =>
      Backend.request<void>('PATCH', '/requests/$id', body: fields, sample: null);

  /// POST /requests/{id}/close · FR-CNM-04 (optional reason)
  static Future<void> closeRequest(String id, String reason) =>
      Backend.request<void>('POST', '/requests/$id/close', body: {'reason': reason.isEmpty ? null : reason}, sample: null);
}
