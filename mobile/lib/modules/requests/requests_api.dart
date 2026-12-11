import '../../core/backend.dart';

/// Module 2.4 Charity Needs Management (CNM).
/// Browsing offers (PFR-AIDM-03) uses GET /browse/offers.
class RequestsApi {
  /// POST /requests · FR-CNM-01..03, 06
  static Future<String> createRequest(Map<String, Object?> fields) =>
      Backend.request('POST', '/requests', body: fields, sample: 'request-1');

  /// PATCH /requests/{id} · FR-CNM-04 (only while Open; cancels open proposals)
  static Future<void> updateRequest(String id, Map<String, Object?> fields) =>
      Backend.request<void>('PATCH', '/requests/$id', body: fields, sample: null);

  /// POST /requests/{id}/close · FR-CNM-04 (optional reason)
  static Future<void> closeRequest(String id, String reason) =>
      Backend.request<void>('POST', '/requests/$id/close', body: {'reason': reason}, sample: null);
}
