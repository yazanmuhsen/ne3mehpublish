import '../../../core/api/api_exception.dart';
import '../../auth/data/models.dart';
import '../../dcc/data/mock_donation_store.dart';
import '../../ovam/data/mock_backend.dart';
import '../../ovam/data/models.dart' show AdminAccountItem, ChangeRequestStatus, PageResult;
import '../../orr/data/models.dart' show ProblemReport, ReportStatus, Review;
import 'models.dart';

/// In-memory stand-in for the module 2.11 backend (docs/contracts/am.md). Reports, actions and settings are seeded here;
/// account counts and the Under Review list come from the shared mock backend and donation store.
class MockAdminStore {
  MockAdminStore(this.backend, this.donations, {bool seed = true}) {
    if (seed) _seed();
  }

  final MockBackend backend;
  final MockDonationStore donations;
  final List<Map<String, dynamic>> _reports = [];
  final List<Map<String, dynamic>> _actions = [];
  final List<Map<String, dynamic>> _history = [];
  final Map<String, int> _settings = {
    'lockout_minutes': 15, 'reset_link_minutes': 60, 'collection_reminder_first_hours': 24, 'collection_reminder_second_hours': 2,
    'confirmation_reminder_hours': 24, 'under_review_limit_hours': 48, 'no_confirmation_after_agreed_hours': 48,
    'no_arrangement_limit_hours': 168, 'under_review_highlight_days': 5, 'top_contributors_n': 10, 'weight_completed': 30,
    'weight_estimated_kg': 30, 'weight_consistency': 20, 'weight_rating': 20, 'max_active_placements': 5,
  };
  String _schedule = 'MONTHLY';
  int _version = 1;
  int _ids = 1;

  static const _ranges = {
    'lockout_minutes': (5, 60), 'reset_link_minutes': (15, 1440), 'collection_reminder_first_hours': (1, 72),
    'collection_reminder_second_hours': (1, 72), 'confirmation_reminder_hours': (1, 168), 'under_review_limit_hours': (1, 168),
    'no_confirmation_after_agreed_hours': (24, 720), 'no_arrangement_limit_hours': (24, 720), 'under_review_highlight_days': (1, 30),
    'top_contributors_n': (1, 50), 'weight_completed': (0, 100), 'weight_estimated_kg': (0, 100), 'weight_consistency': (0, 100),
    'weight_rating': (0, 100), 'max_active_placements': (1, 20),
  };

  Account _admin() {
    final me = backend.me();
    if (!me.isAdmin) throw const ApiException('FORBIDDEN', statusCode: 403);
    return me;
  }

  static Never _field(String field, String code) =>
      throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: [FieldError(field, code)]);

  void _log(String action, String targetType, String? targetId, {String? reason}) => _actions.insert(0, {
    'id': 'mock-action-${_ids++}', 'admin_name': backend.me().name, 'action': action, 'target_type': targetType, 'target_id': targetId,
    'reason': reason, 'created_at': backend.now.toIso8601String(),
  });

  PageResult<T> _page<T>(List<T> all, int page) => PageResult(items: all.skip((page - 1) * 20).take(20).toList(), page: page, total: all.length);

  // ------------------------------------------------------------------------------------ dashboard and search

  AdminDashboard dashboard() {
    _admin();
    return AdminDashboard(
      pendingRegistrations: backend.adminAccounts(status: AccountStatus.pending).total,
      pendingChangeRequests: backend.adminChangeRequests(status: ChangeRequestStatus.pending).total,
      unresolvedReports: _reports.where((r) => r['status'] != 'RESOLVED').length,
      pendingTagRecommendations: 1,
      activeDonations: donations.list().total,
      underReview: donations.underReviewList().items,
      recentActions: [for (final a in _actions.take(20)) AdminActionEntry.fromJson(a)],
    );
  }

  PageResult<AdminAccountItem> searchAccounts({String? q, OrgType? orgType, Category? category, AccountStatus? status, int page = 1}) {
    _admin();
    final all = <AdminAccountItem>[];
    for (var p = 1;; p++) {
      final r = backend.adminAccounts(status: status, page: p);
      all.addAll(r.items);
      if (!r.hasMore) break;
    }
    final needle = (q ?? '').trim().toLowerCase();
    final hits = all.where((a) =>
        (needle.isEmpty || a.name.toLowerCase().contains(needle)) &&
        (orgType == null || a.category?.orgType == orgType) &&
        (category == null || a.category == category)).toList();
    return _page(hits, page);
  }

  // ------------------------------------------------------------------------------------ reports

  ProblemReport _out(Map<String, dynamic> r) => ProblemReport.fromJson(r);

  PageResult<ProblemReport> reports({String? type, ReportStatus? status, int page = 1}) {
    _admin();
    final all = [for (final r in _reports) if ((type == null || r['type'] == type) && (status == null || r['status'] == status.api)) _out(r)];
    return _page(all, page);
  }

  Map<String, dynamic> _find(String id) => _reports.where((r) => r['id'] == id).firstOrNull ?? (throw const ApiException('NOT_FOUND', statusCode: 404));

  (ProblemReport, Review?) report(String id) {
    _admin();
    final r = _find(id);
    return (_out(r), r['review'] == null ? null : Review.fromJson(r['review'] as Map<String, dynamic>));
  }

  ProblemReport addNote(String id, String body) {
    final me = _admin();
    final r = _find(id);
    final text = body.trim();
    if (text.isEmpty) _field('body', 'FIELD_REQUIRED');
    if (text.length > 1000) _field('body', 'LENGTH_INVALID');
    (r['notes'] as List).add({'id': 'mock-note-${_ids++}', 'admin_name': me.name, 'body': text, 'created_at': backend.now.toIso8601String()});
    _log('REPORT_NOTE_ADDED', 'report', id);
    return _out(r);
  }

  ProblemReport investigate(String id) {
    _admin();
    final r = _find(id);
    if (r['status'] != 'OPEN') throw ApiException('INVALID_STATUS', statusCode: 409, currentStatus: r['status'] as String);
    r['status'] = 'UNDER_INVESTIGATION';
    _log('REPORT_INVESTIGATING', 'report', id);
    return _out(r);
  }

  ProblemReport resolve(String id, String resolutionText) {
    _admin();
    final r = _find(id);
    final text = resolutionText.trim();
    if (text.isEmpty) _field('resolution_text', 'FIELD_REQUIRED');
    if (text.length > 1000) _field('resolution_text', 'LENGTH_INVALID');
    if (r['status'] == 'RESOLVED') throw const ApiException('INVALID_STATUS', statusCode: 409, currentStatus: 'RESOLVED');
    r
      ..['status'] = 'RESOLVED'
      ..['resolution_text'] = text
      ..['resolved_at'] = backend.now.toIso8601String();
    for (final p in [r['reporter'], ...r['parties'] as List]) {
      final pid = (p as Map)['id'] as String;
      if (pid.startsWith('mock-')) backend.notify(pid, 'REPORT_RESOLVED', {'report_id': id});
    }
    _log('REPORT_RESOLVED', 'report', id, reason: text);
    return _out(r);
  }

  // ------------------------------------------------------------------------------------ log, monitoring, settings

  PageResult<AdminActionEntry> actionLog({ActionLogFilters filters = const ActionLogFilters(), int page = 1}) {
    _admin();
    final action = (filters.action ?? '').trim().toUpperCase();
    final all = [
      for (final a in _actions)
        if (action.isEmpty || (a['action'] as String).contains(action)) AdminActionEntry.fromJson(a),
    ];
    return _page(all, page);
  }

  Monitoring monitoring(DateTime from, DateTime to) {
    _admin();
    if (to.isBefore(from)) _field('to', 'VALUE_OUT_OF_RANGE');
    return Monitoring(from: from, to: to, accountsActive: 6, newRegistrations: const {'BUSINESS': 2, 'CHARITY': 1, 'SCHOOL': 1},
        offersCreated: 14, requestsCreated: 6, donationsConfirmed: 5, donationsCompleted: 3, completionRate: 0.6);
  }

  AdminSettings settings() {
    _admin();
    return AdminSettings(values: Map.of(_settings), schedule: _schedule, version: _version);
  }

  AdminSettings updateSettings(Map<String, int?> values, String schedule, {required int expectedVersion}) {
    _admin();
    if (expectedVersion != _version) throw ApiException('SETTINGS_CHANGED', statusCode: 409, currentVersion: _version);
    for (final e in _ranges.entries) {
      final v = values[e.key] ?? _field(e.key, 'FIELD_REQUIRED');
      if (v < e.value.$1 || v > e.value.$2) _field(e.key, 'VALUE_OUT_OF_RANGE');
    }
    final total = values['weight_completed']! + values['weight_estimated_kg']! + values['weight_consistency']! + values['weight_rating']!;
    if (total != 100) _field('ranking_weights', 'WEIGHTS_TOTAL_INVALID');
    if (values['under_review_limit_hours']! <= values['confirmation_reminder_hours']!) _field('under_review_limit_hours', 'VALUE_OUT_OF_RANGE');
    final changes = [
      for (final k in _settings.keys)
        if (_settings[k] != values[k]) {'field': k, 'old_value': '${_settings[k]}', 'new_value': '${values[k]}'},
      if (schedule != _schedule) {'field': 'tag_reassessment_schedule', 'old_value': _schedule, 'new_value': schedule},
    ];
    if (changes.isEmpty) return settings();
    for (final k in _settings.keys) {
      _settings[k] = values[k]!;
    }
    _schedule = schedule;
    _version++;
    _history.insert(0, {'change_id': 'mock-change-${_ids++}', 'at': backend.now.toIso8601String(), 'actor_name': backend.me().name,
                        'version_after': _version, 'changes': changes});
    _log('SETTINGS_CHANGED', 'platform_settings', null);
    return settings();
  }

  PageResult<SettingChange> settingsHistory({int page = 1}) {
    _admin();
    return _page([for (final h in _history) SettingChange.fromJson(h)], page);
  }

  // ------------------------------------------------------------------------------------ test hooks

  String reportStatus(String id) => _find(id)['status'] as String;

  // ------------------------------------------------------------------------------------ seed

  void _seed() {
    String ago(int h) => backend.now.subtract(Duration(hours: h)).toIso8601String();
    Map<String, dynamic> org(String id, String name, String type) => {'id': id, 'name': name, 'org_type': type};
    _reports.addAll([
      {'id': 'mock-report-d1', 'type': 'DONATION', 'status': 'OPEN', 'problem_type': 'NO_SHOW', 'description': 'لم يحضر أحد في الموعد المتفق عليه.',
       'reporter': org('mock-3', 'جمعية الخير الخيرية', 'RECEIVER'),
       'parties': [org('mock-2', 'مطعم الياسمين', 'DONATOR'), org('mock-3', 'جمعية الخير الخيرية', 'RECEIVER')],
       'donation_id': 'mock-donation-2', 'review_id': null, 'resolution_text': null, 'resolved_at': null, 'created_at': ago(3), 'notes': []},
      {'id': 'mock-report-r1', 'type': 'REVIEW', 'status': 'UNDER_INVESTIGATION', 'problem_type': null,
       'description': 'The delay was agreed by phone; this review is unfair.', 'reporter': org('mock-3', 'جمعية الخير الخيرية', 'RECEIVER'),
       'parties': [org('mock-2', 'مطعم الياسمين', 'DONATOR'), org('mock-3', 'جمعية الخير الخيرية', 'RECEIVER')],
       'donation_id': null, 'review_id': 'mock-review-c', 'resolution_text': null, 'resolved_at': null, 'created_at': ago(30),
       'notes': [{'id': 'mock-note-0', 'admin_name': 'Ne3meh Admin', 'body': 'Asked the donor for details.', 'created_at': ago(20)}],
       'review': {'id': 'mock-review-c', 'donation_id': 'mock-old-1', 'direction': 'DONOR_REVIEWS_RECEIVER',
                  'reviewer': org('mock-2', 'مطعم الياسمين', 'DONATOR'), 'reviewee': org('mock-3', 'جمعية الخير الخيرية', 'RECEIVER'),
                  'overall_rating': 2, 'communication_rating': 2, 'coordination_rating': 3, 'punctuality_rating': 1,
                  'comment': 'تأخروا ساعتين عن الموعد.', 'visibility': 'VISIBLE', 'created_at': ago(400)}},
    ]);
    _actions.addAll([
      {'id': 'mock-action-a', 'admin_name': 'Ne3meh Admin', 'action': 'ACCOUNT_APPROVED', 'target_type': 'account', 'target_id': 'mock-3',
       'reason': null, 'created_at': ago(5)},
      {'id': 'mock-action-b', 'admin_name': 'Ne3meh Admin', 'action': 'PLACEMENT_CREATED', 'target_type': 'placement', 'target_id': 'mock-placement-0',
       'reason': null, 'created_at': ago(48)},
    ]);
  }
}
