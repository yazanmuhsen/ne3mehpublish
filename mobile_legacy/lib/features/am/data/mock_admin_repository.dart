import '../../auth/data/models.dart' show AccountStatus, Category, OrgType;
import '../../orr/data/models.dart' show ProblemReport, ReportStatus, Review;
import '../../ovam/data/models.dart' show AdminAccountItem, PageResult;
import 'admin_repository.dart';
import 'mock_admin_store.dart';
import 'models.dart';

class MockAdminRepository implements AdminRepository {
  MockAdminRepository(this.store);

  final MockAdminStore store;

  Future<T> _run<T>(T Function() fn) async {
    await store.backend.tick();
    return fn();
  }

  @override
  Future<AdminDashboard> dashboard() => _run(store.dashboard);

  @override
  Future<PageResult<AdminAccountItem>> searchAccounts({String? q, OrgType? orgType, Category? category, AccountStatus? status, int page = 1}) =>
      _run(() => store.searchAccounts(q: q, orgType: orgType, category: category, status: status, page: page));

  @override
  Future<PageResult<ProblemReport>> reports({String? type, ReportStatus? status, int page = 1}) =>
      _run(() => store.reports(type: type, status: status, page: page));

  @override
  Future<(ProblemReport, Review?)> report(String id) => _run(() => store.report(id));

  @override
  Future<ProblemReport> addNote(String id, String body) => _run(() => store.addNote(id, body));

  @override
  Future<ProblemReport> investigate(String id) => _run(() => store.investigate(id));

  @override
  Future<ProblemReport> resolve(String id, String resolutionText) => _run(() => store.resolve(id, resolutionText));

  @override
  Future<PageResult<AdminActionEntry>> actionLog({ActionLogFilters filters = const ActionLogFilters(), int page = 1}) =>
      _run(() => store.actionLog(filters: filters, page: page));

  @override
  Future<Monitoring> monitoring(DateTime from, DateTime to) => _run(() => store.monitoring(from, to));

  @override
  Future<AdminSettings> settings() => _run(store.settings);

  @override
  Future<AdminSettings> updateSettings(Map<String, int?> values, String schedule, {required int expectedVersion}) =>
      _run(() => store.updateSettings(values, schedule, expectedVersion: expectedVersion));

  @override
  Future<PageResult<SettingChange>> settingsHistory({int page = 1}) => _run(() => store.settingsHistory(page: page));
}
