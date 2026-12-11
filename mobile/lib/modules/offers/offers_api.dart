import '../../core/backend.dart';
import '../../core/pickers.dart';

/// Module 2.2 Donation Creation and Management (DCM)
/// and 2.3 AI-Powered Donation Information Extraction (AIDIE).
class OffersApi {
  /// Offer status as the screens number it: 0 Available, 1 Matched,
  /// 2 Collected, 3 Completed, 4 Cancelled, 5 Expired, 6 Under Review.
  static int statusIndex(Object? s) => switch (s) {
        'MATCHED' => 1,
        'COLLECTED' => 2,
        'COMPLETED' => 3,
        'CANCELLED' => 4,
        'EXPIRED' => 5,
        'UNDER_REVIEW' => 6,
        _ => 0,
      };

  /// GET /offers/mine · PFR-DCM-01 (live only)
  static Future<List<Map<String, dynamic>>> mine() => allPages('/offers/mine');

  /// GET /offers/{id} (live only)
  static Future<Map<String, dynamic>> detail(String id) async =>
      ((await Backend.call('GET', '/offers/$id')) as Map)['offer'] as Map<String, dynamic>;

  /// GET /offers/{id}/history · PFR-DCM-01 (live only)
  static Future<Map<String, dynamic>> history(String id) async =>
      (await Backend.call('GET', '/offers/$id/history') as Map).cast<String, dynamic>();

  /// GET /drafts · PFR-AIDIE-01 (live only)
  static Future<List<Map<String, dynamic>>> drafts() => allPages('/drafts');

  /// GET /drafts/{id} (live only): {draft, description_text, more_items_found}
  static Future<Map<String, dynamic>> draft(String id) async =>
      (await Backend.call('GET', '/drafts/$id') as Map).cast<String, dynamic>();

  /// GET /ai-extractions · PFR-AIDIE-01 "Needs attention" (live only)
  static Future<List<Map<String, dynamic>>> attention() => allPages('/ai-extractions');

  /// GET /ai-extractions/{id} · FR-AIDIE-05 (live only): {extraction, drafts, offers}
  static Future<Map<String, dynamic>> extraction(String id) async =>
      (await Backend.call('GET', '/ai-extractions/$id') as Map).cast<String, dynamic>();

  /// POST /ai-extractions · FR-AIDIE-01 (returns the extraction id; result arrives later)
  static Future<String> startExtraction(String description) => Backend.request(
        'POST', '/ai-extractions',
        body: {'client_request_id': Backend.newId(), 'description': description},
        sample: 'extraction-1',
        parse: (j) => '${(j['extraction'] as Map)['id']}',
      );

  /// POST /ai-extractions/{id}/retry · FR-AIDIE-06
  static Future<void> retryExtraction(String id) =>
      Backend.request<void>('POST', '/ai-extractions/$id/retry', sample: null);

  /// DELETE /ai-extractions/{id} · PFR-AIDIE-01
  static Future<void> discardExtraction(String id) =>
      Backend.request<void>('DELETE', '/ai-extractions/$id', sample: null);

  /// POST /drafts/{id}/confirm · FR-AIDIE-03 (the form's values + expected_version)
  static Future<void> confirmDraft(String id, Map<String, Object?> fields) =>
      Backend.request<void>('POST', '/drafts/$id/confirm', body: fields, sample: null);

  /// DELETE /drafts/{id} · PFR-AIDIE-01
  static Future<void> deleteDraft(String id) => Backend.request<void>('DELETE', '/drafts/$id', sample: null);

  /// POST /offers · FR-DCM-01..03. Returns the new offer's id.
  static Future<String> createOffer(Map<String, Object?> fields) => Backend.request('POST', '/offers',
      body: {'client_request_id': Backend.newId(), ...fields},
      sample: 'offer-1',
      parse: (j) => '${(j['offer'] as Map)['id']}');

  /// POST /offers/{id}/cancel · FR-DCM-04
  static Future<void> cancelOffer(String id, String reason) =>
      Backend.request<void>('POST', '/offers/$id/cancel', body: {'reason': reason.isEmpty ? null : reason}, sample: null);

  /// POST /offers/{id}/photos · FR-DCM-07 (JPG/PNG ≤ 5 MB, up to 5)
  static Future<void> addPhoto(String id, [Picked? file]) async {
    if (!Backend.live || file == null) return Backend.request<void>('POST', '/offers/$id/photos', sample: null);
    await Backend.upload('POST', '/offers/$id/photos', fileField: 'file', bytes: file.bytes, filename: file.name);
  }

  /// DELETE /offers/{id}/photos/{photoId} · FR-DCM-07
  static Future<void> removePhoto(String id, String photoId) =>
      Backend.request<void>('DELETE', '/offers/$id/photos/$photoId', sample: null);

  /// PATCH /offers/{id} · FR-DCM-04 (only while Available; cancels open proposals)
  static Future<void> updateOffer(String id, Map<String, Object?> fields) =>
      Backend.request<void>('PATCH', '/offers/$id', body: fields, sample: null);
}
