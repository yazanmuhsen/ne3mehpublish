import '../../core/backend.dart';

/// Module 2.16 University and School Volunteer Requests (USVR).
class VolunteeringApi {
  /// POST /opportunities · FR-USVR-01/02
  static Future<void> createOpportunity(Map<String, Object?> fields) =>
      Backend.request<void>('POST', '/opportunities', body: fields, sample: null);

  /// POST /opportunities/{id}/cancel · FR-USVR-09
  static Future<void> cancelOpportunity(String id, String reason) =>
      Backend.request<void>('POST', '/opportunities/$id/cancel', body: {'reason': reason}, sample: null);

  /// POST /opportunities/{id}/complete · FR-USVR-10 (attended count per application)
  static Future<void> completeOpportunity(String id, Map<String, int> attended) =>
      Backend.request<void>('POST', '/opportunities/$id/complete', body: {'attended': attended}, sample: null);

  /// POST /applications/{id}/accept · FR-USVR-07
  static Future<void> acceptApplication(String id) =>
      Backend.request<void>('POST', '/applications/$id/accept', sample: null);

  /// POST /applications/{id}/reject · FR-USVR-07
  static Future<void> rejectApplication(String id, String reason) =>
      Backend.request<void>('POST', '/applications/$id/reject', body: {'reason': reason}, sample: null);

  /// POST /opportunities/{id}/applications · FR-USVR-06
  static Future<void> apply(String opportunityId, Map<String, Object?> fields) =>
      Backend.request<void>('POST', '/opportunities/$opportunityId/applications', body: fields, sample: null);

  /// POST /applications/{id}/withdraw · FR-USVR-07
  static Future<void> withdraw(String applicationId) =>
      Backend.request<void>('POST', '/applications/$applicationId/withdraw', sample: null);

  /// PATCH /opportunities/{id} · FR-USVR-09 (date, time or place changes notify providers)
  static Future<void> updateOpportunity(String id, Map<String, Object?> fields) =>
      Backend.request<void>('PATCH', '/opportunities/$id', body: fields, sample: null);
}
