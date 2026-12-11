import '../../core/backend.dart';

/// Module 2.11 Administrative Management (AM), plus the administrator parts of
/// 2.1 (accounts), 2.5 (matching settings), 2.13 (reviews), 2.14 (placements)
/// and 2.15 (tags).
class AdminApi {
  // ----- reads (live only) ---------------------------------------------------
  static Future<Map<String, dynamic>> _get(String path, {Map<String, String?>? query}) async =>
      (await Backend.call('GET', path, query: query) as Map).cast<String, dynamic>();

  /// GET /admin/dashboard · FR-AM-01
  static Future<Map<String, dynamic>> dashboard() async => (await _get('/admin/dashboard'))['dashboard'] as Map<String, dynamic>;

  /// GET /admin/accounts?q=&org_type=&category=&status= · FR-AM-01
  static Future<List<Map<String, dynamic>>> accounts({String? q, String? orgType, String? category, String? status}) =>
      allPages('/admin/accounts', query: {
        'q': q == null || q.trim().isEmpty ? null : q.trim(),
        'org_type': orgType,
        'category': category,
        'status': status,
      });

  /// GET /admin/accounts/{id}: {account, status_history, document_available, active_tags}
  static Future<Map<String, dynamic>> account(String id) => _get('/admin/accounts/$id');

  /// GET /admin/change-requests?status=PENDING · FR-OVAM-05, each with its detail
  static Future<List<Map<String, dynamic>>> changeRequests() async {
    final items = await allPages('/admin/change-requests', query: {'status': 'PENDING'});
    return Future.wait([
      for (final i in items)
        _get('/admin/change-requests/${i['id']}').then((r) => r['change_request'] as Map<String, dynamic>),
    ]);
  }

  /// GET /admin/reports?type= · FR-AM-02
  static Future<List<Map<String, dynamic>>> reports(String type) => allPages('/admin/reports', query: {'type': type});

  /// GET /admin/reports/{id}: {report (+notes, status_history), review}
  static Future<Map<String, dynamic>> report(String id) => _get('/admin/reports/$id');

  /// GET /donations?under_review=true · FR-THC-06 (oldest first)
  static Future<List<Map<String, dynamic>>> underReview() => allPages('/donations', query: {'under_review': 'true'});

  /// GET /donations · FR-DHT-05 (every donation, newest first)
  static Future<List<Map<String, dynamic>>> donations() => allPages('/donations', maxPages: 3);

  /// GET /admin/opportunities · FR-USVR-11
  static Future<List<Map<String, dynamic>>> opportunities() => allPages('/admin/opportunities', maxPages: 3);

  /// GET /admin/matches · PFR-AIDM-05
  static Future<List<Map<String, dynamic>>> matches() => allPages('/admin/matches', maxPages: 3);

  /// GET /admin/matches/{id}
  static Future<Map<String, dynamic>> match(String id) async => (await _get('/admin/matches/$id'))['match'] as Map<String, dynamic>;

  /// GET /admin/action-log · FR-AM-04
  static Future<List<Map<String, dynamic>>> actionLog() => allPages('/admin/action-log', maxPages: 3);

  /// GET /admin/monitoring?from=&to= · FR-AM-05
  static Future<Map<String, dynamic>> monitoring(DateTime from, DateTime to) async =>
      (await _get('/admin/monitoring', query: {'from': isoDate(from), 'to': isoDate(to)}))['monitoring'] as Map<String, dynamic>;

  /// GET /admin/impact/overview?from=&to= · FR-ITR-03
  static Future<Map<String, dynamic>> overview(DateTime from, DateTime to) async =>
      (await _get('/admin/impact/overview', query: {'from': isoDate(from), 'to': isoDate(to)}))['overview'] as Map<String, dynamic>;

  /// GET /tags · FR-OQST-01
  static Future<List<Map<String, dynamic>>> tags() async => ((await _get('/tags'))['tags'] as List).cast<Map<String, dynamic>>();

  /// GET /admin/tag-recommendations · FR-OQST-03
  static Future<List<Map<String, dynamic>>> tagRecommendations() => allPages('/admin/tag-recommendations');

  /// GET /admin/impact-factors · FR-ITR-05
  static Future<List<Map<String, dynamic>>> factors() async =>
      ((await _get('/admin/impact-factors'))['items'] as List).cast<Map<String, dynamic>>();

  /// GET /admin/placements · FR-ORA-06
  static Future<List<Map<String, dynamic>>> placements() => allPages('/admin/placements');

  /// GET /admin/placements/suggestions · FR-ORA-09.1
  static Future<List<Map<String, dynamic>>> suggestions() async =>
      ((await _get('/admin/placements/suggestions'))['entries'] as List).cast<Map<String, dynamic>>();

  /// GET /admin/settings · Part I §6
  static Future<Map<String, dynamic>> settings() async => (await _get('/admin/settings'))['settings'] as Map<String, dynamic>;

  /// GET /admin/matching-settings · PFR-AIDM-04
  static Future<Map<String, dynamic>> matchingSettings() async =>
      (await _get('/admin/matching-settings'))['settings'] as Map<String, dynamic>;

  // ----- actions -------------------------------------------------------------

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
      Backend.request<void>('POST', '/admin/accounts/$id/reactivate', body: const {}, sample: null);

  /// POST /admin/accounts/{id}/deactivate · FR-OVAM-06
  static Future<void> deactivateAccount(String id, String reason) =>
      Backend.request<void>('POST', '/admin/accounts/$id/deactivate', body: {'reason': reason}, sample: null);

  /// POST /admin/accounts/{id}/tags/{code}/revoke · FR-OQST-06
  static Future<void> revokeTag(String accountId, String code, String reason) =>
      Backend.request<void>('POST', '/admin/accounts/$accountId/tags/$code/revoke', body: {'reason': reason}, sample: null);

  /// POST /admin/accounts/{id}/tags/{code}/re-enable · FR-OQST-06
  static Future<void> reEnableTag(String accountId, String code) =>
      Backend.request<void>('POST', '/admin/accounts/$accountId/tags/$code/re-enable', sample: null);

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
      Backend.request<void>('POST', '/admin/reports/$id/notes', body: {'body': text}, sample: null);

  /// POST /admin/reports/{id}/resolve · FR-AM-03
  static Future<void> resolveReport(String id, String resolution) =>
      Backend.request<void>('POST', '/admin/reports/$id/resolve', body: {'resolution_text': resolution}, sample: null);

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

  /// PUT /admin/tags/{code} · FR-OQST-01–02 (criteria and mode, applied at the next reassessment)
  static Future<void> updateTag(String code, Map<String, Object?> fields) =>
      Backend.request<void>('PUT', '/admin/tags/$code', body: fields, sample: null);

  /// POST /admin/tag-recommendations/{id}/approve|dismiss · FR-OQST-03
  static Future<void> decideTagRecommendation(String id, bool approve) =>
      Backend.request<void>('POST', '/admin/tag-recommendations/$id/${approve ? 'approve' : 'dismiss'}', sample: null);

  /// The platform report (FR-ITR-04) is an impact report with scope PLATFORM:
  /// see ImpactApi.generateReport / saveReport.
  static Future<void> platformReport(String format) => Backend.request<void>('POST', '/impact-reports',
      body: {'client_request_id': Backend.newId(), 'scope': 'PLATFORM', 'format': format}, sample: null);
}
