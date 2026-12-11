import '../../core/backend.dart';

/// Module 2.11 Administrative Management (AM), plus the administrator parts of
/// 2.1 (accounts), 2.5 (matching settings), 2.13 (reviews), 2.14 (placements)
/// and 2.15 (tags).
class AdminApi {
  /// POST /admin/accounts/{id}/approve · FR-OVAM-02
  static Future<void> approveAccount(String id) =>
      Backend.request<void>('POST', '/admin/accounts/$id/approve', sample: null);

  /// POST /admin/accounts/{id}/reject · FR-OVAM-02
  static Future<void> rejectAccount(String id, String reason) =>
      Backend.request<void>('POST', '/admin/accounts/$id/reject', body: {'reason': reason}, sample: null);

  /// POST /admin/accounts/{id}/suspend · FR-OVAM-06
  static Future<void> suspendAccount(String id, String reason) =>
      Backend.request<void>('POST', '/admin/accounts/$id/suspend', body: {'reason': reason}, sample: null);

  /// POST /admin/accounts/{id}/reactivate · FR-OVAM-06
  static Future<void> reactivateAccount(String id) =>
      Backend.request<void>('POST', '/admin/accounts/$id/reactivate', sample: null);

  /// POST /admin/accounts/{id}/deactivate · FR-OVAM-06
  static Future<void> deactivateAccount(String id, String reason) =>
      Backend.request<void>('POST', '/admin/accounts/$id/deactivate', body: {'reason': reason}, sample: null);

  /// POST /admin/accounts/{id}/tags/{code}/revoke · FR-OQST-06
  static Future<void> revokeTag(String accountId, String code, String reason) =>
      Backend.request<void>('POST', '/admin/accounts/$accountId/tags/$code/revoke', body: {'reason': reason}, sample: null);

  /// POST /admin/change-requests/{id}/approve · FR-OVAM-05
  static Future<void> approveChangeRequest(String id) =>
      Backend.request<void>('POST', '/admin/change-requests/$id/approve', sample: null);

  /// POST /admin/change-requests/{id}/reject · FR-OVAM-05
  static Future<void> rejectChangeRequest(String id, String reason) =>
      Backend.request<void>('POST', '/admin/change-requests/$id/reject', body: {'reason': reason}, sample: null);

  /// POST /admin/reports/{id}/investigate · FR-AM-02/03
  static Future<void> investigateReport(String id) =>
      Backend.request<void>('POST', '/admin/reports/$id/investigate', sample: null);

  /// POST /admin/reports/{id}/notes · FR-AM-03
  static Future<void> addReportNote(String id, String text) =>
      Backend.request<void>('POST', '/admin/reports/$id/notes', body: {'text': text}, sample: null);

  /// POST /admin/reports/{id}/resolve · FR-AM-03
  static Future<void> resolveReport(String id, String resolution) =>
      Backend.request<void>('POST', '/admin/reports/$id/resolve', body: {'resolution': resolution}, sample: null);

  /// POST /admin/donations/{id}/under-review · FR-THC-06 / D-25
  static Future<void> donationUnderReview(String id, String reason) =>
      Backend.request<void>('POST', '/admin/donations/$id/under-review', body: {'reason': reason}, sample: null);

  /// POST /admin/reviews/{id}/keep · FR-ORR-09
  static Future<void> keepReview(String id, String reason) =>
      Backend.request<void>('POST', '/admin/reviews/$id/keep', body: {'reason': reason}, sample: null);

  /// POST /admin/reviews/{id}/remove · FR-ORR-09
  static Future<void> removeReview(String id, String reason) =>
      Backend.request<void>('POST', '/admin/reviews/$id/remove', body: {'reason': reason}, sample: null);

  /// PUT /admin/matching-settings · PFR-AIDM-04
  static Future<void> saveMatchingSettings(Map<String, Object?> settings) =>
      Backend.request<void>('PUT', '/admin/matching-settings', body: settings, sample: null);

  /// POST /admin/placements · FR-ORA-03/06
  static Future<void> createPlacement(Map<String, Object?> fields) =>
      Backend.request<void>('POST', '/admin/placements', body: fields, sample: null);

  /// DELETE /admin/placements/{id} · FR-ORA-06
  static Future<void> deletePlacement(String id) =>
      Backend.request<void>('DELETE', '/admin/placements/$id', sample: null);

  /// POST /admin/donations/{id}/extend · FR-THC-06 (48 h more, reason required; stays Under Review)
  static Future<void> extendReview(String id, String reason) =>
      Backend.request<void>('POST', '/admin/donations/$id/extend', body: {'reason': reason}, sample: null);

  /// POST /admin/donations/{id}/complete · FR-THC-06 (T13 + P5, reason required)
  static Future<void> completeDonation(String id, String reason) =>
      Backend.request<void>('POST', '/admin/donations/$id/complete', body: {'reason': reason}, sample: null);

  /// POST /admin/donations/{id}/cancel · FR-THC-06 (T14 + P4, outcome Failed collection, reason required)
  static Future<void> cancelDonation(String id, String reason) =>
      Backend.request<void>('POST', '/admin/donations/$id/cancel', body: {'reason': reason}, sample: null);

  /// PUT /admin/settings · Part I §6 (version-checked; logged with old and new values)
  static Future<void> saveSettings(Map<String, Object?> settings) =>
      Backend.request<void>('PUT', '/admin/settings', body: settings, sample: null);

  /// POST /admin/impact-factors · FR-ITR-05 (name, value, unit, category, source, effective date; versioned)
  static Future<void> saveFactor(Map<String, Object?> factor) =>
      Backend.request<void>('POST', '/admin/impact-factors', body: factor, sample: null);

  /// PATCH /admin/tags/{code} · FR-OQST-01–02 (criteria and mode, applied at the next reassessment)
  static Future<void> updateTag(String code, Map<String, Object?> fields) =>
      Backend.request<void>('PATCH', '/admin/tags/$code', body: fields, sample: null);

  /// POST /admin/tag-recommendations/{id}/approve|decline · FR-OQST-03
  static Future<void> decideTagRecommendation(String id, bool approve) =>
      Backend.request<void>('POST', '/admin/tag-recommendations/$id/${approve ? 'approve' : 'decline'}', sample: null);

  // Read-only lists, sample data for now:
  // GET /admin/matches?status=&account=&offer=&request=   (PFR-AIDM-05)
  // GET /admin/action-log?action=&admin=&from=&to=         (FR-AM-04)
  // GET /admin/monitoring?from=&to=                        (FR-AM-05, FR-ITR-03)
  // GET /admin/placements/suggestions                      (FR-ORA-09.1)
  // GET /admin/organizations?q=&type=&category=&status=    (FR-AM-01)

  /// POST /admin/reports/platform · FR-ITR-04 (PDF or CSV generated by the backend)
  static Future<void> platformReport(String format) =>
      Backend.request<void>('POST', '/admin/reports/platform', body: {'format': format}, sample: null);
}
