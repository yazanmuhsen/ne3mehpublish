import '../../core/backend.dart';

/// Module 2.16 University and School Volunteer Requests (USVR).
class VolunteeringApi {
  /// GET /opportunities/mine · FR-USVR-11 (live only)
  static Future<List<Map<String, dynamic>>> mine() => allPages('/opportunities/mine');

  /// GET /opportunities?q=&from=&to=&max_distance_km= · FR-USVR-04 (live only; soonest first)
  static Future<List<Map<String, dynamic>>> browse({String? q, DateTime? from, DateTime? to, int? maxKm}) =>
      allPages('/opportunities', query: {
        'q': q == null || q.trim().isEmpty ? null : q.trim(),
        'from': from == null ? null : isoDate(from),
        'to': to == null ? null : isoDate(to),
        'max_distance_km': maxKm == null || maxKm == 0 ? null : '$maxKm',
      });

  /// GET /opportunities/{id} (live only)
  static Future<Map<String, dynamic>> detail(String id) async =>
      ((await Backend.call('GET', '/opportunities/$id')) as Map)['opportunity'] as Map<String, dynamic>;

  /// GET /opportunities/{id}/applications · FR-USVR-07 (live only; oldest first)
  static Future<List<Map<String, dynamic>>> applications(String id) => allPages('/opportunities/$id/applications');

  /// GET /applications/mine · FR-USVR-11 (live only)
  static Future<List<Map<String, dynamic>>> myApplications() => allPages('/applications/mine');

  /// POST /opportunities · FR-USVR-01/02. Returns the new opportunity's id.
  static Future<String> createOpportunity(Map<String, Object?> fields) => Backend.request('POST', '/opportunities',
      body: {'client_request_id': Backend.newId(), ...fields},
      sample: 'opportunity-1',
      parse: (j) => '${(j['opportunity'] as Map)['id']}');

  /// POST /opportunities/{id}/cancel · FR-USVR-09
  static Future<void> cancelOpportunity(String id, String reason) =>
      Backend.request<void>('POST', '/opportunities/$id/cancel', body: {'reason': reason}, sample: null);

  /// POST /opportunities/{id}/complete · FR-USVR-10 (attended count per accepted application)
  static Future<void> completeOpportunity(String id, Map<String, int> attended) =>
      Backend.request<void>('POST', '/opportunities/$id/complete', body: {
        'attendance': [for (final e in attended.entries) {'application_id': e.key, 'attended_count': e.value}],
      }, sample: null);

  /// POST /applications/{id}/accept · FR-USVR-07
  static Future<void> acceptApplication(String id, {bool overCapacity = false}) =>
      Backend.request<void>('POST', '/applications/$id/accept', body: {'confirm_over_capacity': overCapacity}, sample: null);

  /// POST /applications/{id}/reject · FR-USVR-07
  static Future<void> rejectApplication(String id, String reason) => Backend.request<void>(
      'POST', '/applications/$id/reject', body: {'reason': reason.isEmpty ? null : reason}, sample: null);

  /// POST /opportunities/{id}/applications · FR-USVR-06
  static Future<void> apply(String opportunityId, Map<String, Object?> fields) =>
      Backend.request<void>('POST', '/opportunities/$opportunityId/applications',
          body: {'client_request_id': Backend.newId(), ...fields}, sample: null);

  /// POST /applications/{id}/withdraw · FR-USVR-07
  static Future<void> withdraw(String applicationId) =>
      Backend.request<void>('POST', '/applications/$applicationId/withdraw', sample: null);

  /// PATCH /opportunities/{id} · FR-USVR-09 (date, time or place changes notify providers)
  static Future<void> updateOpportunity(String id, Map<String, Object?> fields) =>
      Backend.request<void>('PATCH', '/opportunities/$id', body: fields, sample: null);
}
