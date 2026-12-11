import '../../core/backend.dart';

/// Modules 2.6 Coordination and Communication (DCC),
/// 2.7 Transportation and Handoff (THC) and 2.9 History (DHT).
/// A donation is a confirmed match; its id is the match id.
class DonationsApi {
  static const methods = ['CHARITY_COLLECTS', 'DONOR_DELIVERS', 'OTHER'];
  static const problemTypes = ['NO_SHOW', 'ITEM_MISMATCH', 'QUALITY_ISSUE', 'CONDUCT', 'OTHER'];

  /// GET /donations?view=… · FR-DHT-02/04 (live only): the list with each
  /// donation's page, so the cards can say what is waiting.
  static Future<List<Map<String, dynamic>>> list(String view,
      {String? category, DateTime? from, DateTime? to, bool newestFirst = true}) async {
    final items = await allPages('/donations', maxPages: 2, query: {
      'view': view,
      'category': category,
      'from': from == null ? null : isoDate(from),
      'to': to == null ? null : isoDate(to),
      'sort': newestFirst ? null : 'confirmed_at_asc',
    });
    return Future.wait([for (final d in items) detail('${d['id']}')]);
  }

  /// GET /donations/{id} · FR-DHT-03 (live only)
  static Future<Map<String, dynamic>> detail(String id) async =>
      ((await Backend.call('GET', '/donations/$id')) as Map)['donation'] as Map<String, dynamic>;

  /// GET /donations/{id}/messages · FR-DCC-01 (live only; oldest first)
  static Future<List<Map<String, dynamic>>> messages(String id) => allPages('/donations/$id/messages');

  /// Pickup arrangement as the screens number it:
  /// 0 none yet, 1 you proposed (waiting), 2 agreed, 3 they proposed (answer it).
  static int arrOf(Map d) {
    final a = d['arrangement'] as Map?;
    return switch (a?['status']) {
      'AGREED' => 2,
      'PROPOSED' => a!['proposed_by_side'] == d['my_side'] ? 1 : 3,
      _ => 0,
    };
  }

  /// Handoff as the screens number it: 0 not yet, 1 you confirmed (waiting for
  /// them), 2 completed, 3 under review, 4 they confirmed (waiting for you), 5 cancelled.
  static int handOf(Map d) {
    if (d['view'] == 'COMPLETED') return 2;
    if (d['view'] == 'CANCELLED') return 5;
    if (d['offer_status'] == 'UNDER_REVIEW') return 3;
    final confs = (d['confirmations'] as List? ?? const []).cast<Map>();
    if (confs.any((c) => c['side'] == d['my_side'])) return 1;
    if (confs.isNotEmpty) return 4;
    return 0;
  }

  static bool can(Map d, String action) => (d['allowed_actions'] as List? ?? const []).contains(action);

  static bool canConfirm(Map d) => can(d, 'CONFIRM_HANDED_OVER') || can(d, 'CONFIRM_RECEIVED');

  /// POST /donations/{id}/arrangement/proposals · FR-DCC-02/04
  /// fields: transport_method, date, start_time, location_text, notes, expected_version
  static Future<void> proposeArrangement(String id, Map<String, Object?> fields) =>
      Backend.request<void>('POST', '/donations/$id/arrangement/proposals', body: fields, sample: null);

  /// POST /donations/{id}/arrangement/accept · FR-DCC-02
  static Future<void> acceptArrangement(String id, {int? version}) =>
      Backend.request<void>('POST', '/donations/$id/arrangement/accept', body: {'expected_version': version}, sample: null);

  /// PUT /donations/{id}/handoff-contact · FR-DCC-03
  static Future<void> updateHandoffContact(String id, String name, String phone) =>
      Backend.request<void>('PUT', '/donations/$id/handoff-contact', body: {'name': name, 'phone': phone}, sample: null);

  /// POST /donations/{id}/confirmations · FR-THC-04
  /// outcome: HANDED_OVER, RECEIVED or DID_NOT_HAPPEN
  static Future<void> confirm(String id, String outcome, {num? receivedQuantity, String? note}) =>
      Backend.request<void>('POST', '/donations/$id/confirmations',
          body: {
            'answer': outcome,
            if (outcome == 'RECEIVED') 'received_quantity': receivedQuantity == null ? null : qty(receivedQuantity),
            if (outcome == 'RECEIVED') 'note': note,
            if (outcome == 'DID_NOT_HAPPEN') 'reason': note,
          },
          sample: null);

  /// POST /donations/{id}/messages · FR-DCC-01
  static Future<void> sendMessage(String id, String text) => Backend.request<void>('POST', '/donations/$id/messages',
      body: {'client_request_id': Backend.newId(), 'body': text}, sample: null);

  /// POST /donations/{id}/reports · FR-DCC-06 ([type] is the index in [problemTypes])
  static Future<void> reportProblem(String id, String type, String description) =>
      Backend.request<void>('POST', '/donations/$id/reports',
          body: {
            'client_request_id': Backend.newId(),
            'problem_type': problemTypes[int.tryParse(type) ?? 4],
            'description': description.trim(),
          },
          sample: null);

  /// POST /donations/{id}/arrangement/reject · FR-DCC-02 (optional reason)
  static Future<void> rejectArrangement(String id, String reason, {int? version}) =>
      Backend.request<void>('POST', '/donations/$id/arrangement/reject',
          body: {'expected_version': version, 'reason': reason.isEmpty ? null : reason}, sample: null);
}
