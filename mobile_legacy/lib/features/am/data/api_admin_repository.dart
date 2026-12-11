import '../../../core/api/api_client.dart';
import '../../auth/data/models.dart' show AccountStatus, Category, OrgType;
import '../../dcm/data/models.dart' show formatApiDate;
import '../../orr/data/models.dart' show ProblemReport, ReportStatus, Review;
import '../../ovam/data/models.dart' show AdminAccountItem, PageResult;
import 'admin_repository.dart';
import 'models.dart';

class ApiAdminRepository implements AdminRepository {
  ApiAdminRepository(this._api);

  final ApiClient _api;

  PageResult<T> _page<T>(Map<String, dynamic> j, T Function(Map<String, dynamic>) parse) =>
      PageResult(items: [for (final i in j['items'] as List) parse(i as Map<String, dynamic>)], page: j['page'] as int, total: j['total'] as int);

  ProblemReport _report(Map<String, dynamic> j) => ProblemReport.fromJson(j['report'] as Map<String, dynamic>);

  @override
  Future<AdminDashboard> dashboard() async => AdminDashboard.fromJson((await _api.getJson('/admin/dashboard'))['dashboard'] as Map<String, dynamic>);

  @override
  Future<PageResult<AdminAccountItem>> searchAccounts({String? q, OrgType? orgType, Category? category, AccountStatus? status, int page = 1}) async =>
      _page(await _api.getJson('/admin/accounts', query: {
        'q': (q ?? '').trim().isEmpty ? null : q!.trim(), 'org_type': orgType?.api, 'category': category?.api, 'status': status?.api, 'page': page,
      }), AdminAccountItem.fromJson);

  @override
  Future<PageResult<ProblemReport>> reports({String? type, ReportStatus? status, int page = 1}) async =>
      _page(await _api.getJson('/admin/reports', query: {'type': type, 'status': status?.api, 'page': page}), ProblemReport.fromJson);

  @override
  Future<(ProblemReport, Review?)> report(String id) async {
    final j = await _api.getJson('/admin/reports/$id');
    final r = j['review'];
    return (_report(j), r == null ? null : Review.fromJson(r as Map<String, dynamic>));
  }

  @override
  Future<ProblemReport> addNote(String id, String body) async => _report(await _api.postJson('/admin/reports/$id/notes', {'body': body}));

  @override
  Future<ProblemReport> investigate(String id) async => _report(await _api.postJson('/admin/reports/$id/investigate'));

  @override
  Future<ProblemReport> resolve(String id, String resolutionText) async =>
      _report(await _api.postJson('/admin/reports/$id/resolve', {'resolution_text': resolutionText}));

  @override
  Future<PageResult<AdminActionEntry>> actionLog({ActionLogFilters filters = const ActionLogFilters(), int page = 1}) async =>
      _page(await _api.getJson('/admin/action-log', query: {...filters.toQuery(), 'page': page}), AdminActionEntry.fromJson);

  @override
  Future<Monitoring> monitoring(DateTime from, DateTime to) async => Monitoring.fromJson(
      (await _api.getJson('/admin/monitoring', query: {'from': formatApiDate(from), 'to': formatApiDate(to)}))['monitoring'] as Map<String, dynamic>);

  @override
  Future<AdminSettings> settings() async => AdminSettings.fromJson((await _api.getJson('/admin/settings'))['settings'] as Map<String, dynamic>);

  @override
  Future<AdminSettings> updateSettings(Map<String, int?> values, String schedule, {required int expectedVersion}) async => AdminSettings.fromJson(
      (await _api.putJson('/admin/settings', AdminSettings.toJson(values, schedule, expectedVersion)))['settings'] as Map<String, dynamic>);

  @override
  Future<PageResult<SettingChange>> settingsHistory({int page = 1}) async =>
      _page(await _api.getJson('/admin/settings/history', query: {'page': page}), SettingChange.fromJson);
}
