import '../../auth/data/models.dart' show AccountStatus, Category, OrgType;
import '../../orr/data/models.dart' show ProblemReport, ReportStatus, Review;
import '../../ovam/data/models.dart' show AdminAccountItem, PageResult;
import 'models.dart';

/// Module 2.11 (docs/contracts/am.md). Implemented by MockAdminRepository and ApiAdminRepository.
abstract interface class AdminRepository {
  Future<AdminDashboard> dashboard();
  Future<PageResult<AdminAccountItem>> searchAccounts({String? q, OrgType? orgType, Category? category, AccountStatus? status, int page = 1});
  Future<PageResult<ProblemReport>> reports({String? type, ReportStatus? status, int page = 1});
  Future<(ProblemReport, Review?)> report(String id);
  Future<ProblemReport> addNote(String id, String body);
  Future<ProblemReport> investigate(String id);
  Future<ProblemReport> resolve(String id, String resolutionText);
  Future<PageResult<AdminActionEntry>> actionLog({ActionLogFilters filters = const ActionLogFilters(), int page = 1});
  Future<Monitoring> monitoring(DateTime from, DateTime to);
  Future<AdminSettings> settings();
  Future<AdminSettings> updateSettings(Map<String, int?> values, String schedule, {required int expectedVersion});
  Future<PageResult<SettingChange>> settingsHistory({int page = 1});
}
