import '../../core/backend.dart';

/// Module 2.2 Donation Creation and Management (DCM)
/// and 2.3 AI-Powered Donation Information Extraction (AIDIE).
class OffersApi {
  /// POST /ai-extractions · FR-AIDIE-01 (returns the extraction id; result arrives later)
  static Future<String> startExtraction(String description) => Backend.request(
        'POST', '/ai-extractions',
        body: {'description': description},
        sample: 'extraction-1',
      );

  /// POST /ai-extractions/{id}/retry · FR-AIDIE-06
  static Future<void> retryExtraction(String id) =>
      Backend.request<void>('POST', '/ai-extractions/$id/retry', sample: null);

  /// DELETE /ai-extractions/{id} · PFR-AIDIE-01
  static Future<void> discardExtraction(String id) =>
      Backend.request<void>('DELETE', '/ai-extractions/$id', sample: null);

  /// POST /drafts/{id}/confirm · FR-AIDIE-03
  static Future<void> confirmDraft(String id, Map<String, Object?> fields) =>
      Backend.request<void>('POST', '/drafts/$id/confirm', body: fields, sample: null);

  /// DELETE /drafts/{id} · PFR-AIDIE-01
  static Future<void> deleteDraft(String id) => Backend.request<void>('DELETE', '/drafts/$id', sample: null);

  /// POST /offers · FR-DCM-01..03
  static Future<String> createOffer(Map<String, Object?> fields) =>
      Backend.request('POST', '/offers', body: fields, sample: 'offer-1');

  /// POST /offers/{id}/cancel · FR-DCM-04
  static Future<void> cancelOffer(String id, String reason) =>
      Backend.request<void>('POST', '/offers/$id/cancel', body: {'reason': reason}, sample: null);

  /// POST /offers/{id}/photos · FR-DCM-07
  static Future<void> addPhoto(String id) => Backend.request<void>('POST', '/offers/$id/photos', sample: null);

  /// PATCH /offers/{id} · FR-DCM-04 (only while Available; cancels open proposals)
  static Future<void> updateOffer(String id, Map<String, Object?> fields) =>
      Backend.request<void>('PATCH', '/offers/$id', body: fields, sample: null);
}
