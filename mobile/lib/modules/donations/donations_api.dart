import '../../core/backend.dart';

/// Modules 2.6 Coordination and Communication (DCC),
/// 2.7 Transportation and Handoff (THC) and 2.9 History (DHT).
class DonationsApi {
  /// POST /donations/{id}/arrangement/proposals · FR-DCC-02/04
  static Future<void> proposeArrangement(String id, Map<String, Object?> fields) =>
      Backend.request<void>('POST', '/donations/$id/arrangement/proposals', body: fields, sample: null);

  /// POST /donations/{id}/arrangement/accept · FR-DCC-02
  static Future<void> acceptArrangement(String id) =>
      Backend.request<void>('POST', '/donations/$id/arrangement/accept', sample: null);

  /// PUT /donations/{id}/handoff-contact · FR-DCC-03
  static Future<void> updateHandoffContact(String id, String name, String phone) =>
      Backend.request<void>('PUT', '/donations/$id/handoff-contact', body: {'name': name, 'phone': phone}, sample: null);

  /// POST /donations/{id}/confirmations · FR-THC-04
  /// outcome: HANDED_OVER, RECEIVED or DID_NOT_HAPPEN
  static Future<void> confirm(String id, String outcome, {num? receivedQuantity, String? note}) =>
      Backend.request<void>('POST', '/donations/$id/confirmations',
          body: {'outcome': outcome, 'received_quantity': receivedQuantity, 'note': note}, sample: null);

  /// POST /donations/{id}/messages · FR-DCC-01
  static Future<void> sendMessage(String id, String text) =>
      Backend.request<void>('POST', '/donations/$id/messages', body: {'text': text}, sample: null);

  /// POST /donations/{id}/reports · FR-DCC-06
  static Future<void> reportProblem(String id, String type, String description) =>
      Backend.request<void>('POST', '/donations/$id/reports',
          body: {'type': type, 'description': description}, sample: null);

  /// POST /donations/{id}/arrangement/reject · FR-DCC-02 (optional reason)
  static Future<void> rejectArrangement(String id, String reason) =>
      Backend.request<void>('POST', '/donations/$id/arrangement/reject', body: {'reason': reason}, sample: null);
}
