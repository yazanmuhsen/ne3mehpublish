import '../../../core/api/api_client.dart';
import '../../dcm/data/models.dart' show formatApiDate;
import '../../ovam/data/models.dart' show PageResult;
import 'impact_repository.dart';
import 'models.dart';

class ApiImpactRepository implements ImpactRepository {
  ApiImpactRepository(this._api);

  final ApiClient _api;

  static Map<String, Object?> _period(DateTime from, DateTime to) => {'from': formatApiDate(from), 'to': formatApiDate(to)};

  @override
  Future<ImpactSummary> mine(DateTime from, DateTime to) async =>
      ImpactSummary.fromJson((await _api.getJson('/impact/me', query: _period(from, to)))['impact'] as Map<String, dynamic>);

  @override
  Future<PlatformOverview> overview(DateTime from, DateTime to) async =>
      PlatformOverview.fromJson((await _api.getJson('/admin/impact/overview', query: _period(from, to)))['overview'] as Map<String, dynamic>);

  @override
  Future<List<ImpactFactor>> factors({FactorKind? kind}) async => [
    for (final f in (await _api.getJson('/admin/impact-factors', query: {'kind': kind?.api}))['items'] as List)
      ImpactFactor.fromJson(f as Map<String, dynamic>),
  ];

  @override
  Future<ImpactFactor> addFactor(FactorInput input) async =>
      ImpactFactor.fromJson((await _api.postJson('/admin/impact-factors', input.toJson()))['factor'] as Map<String, dynamic>);

  @override
  Future<GeneratedReport> createReport({required bool platform, required DateTime from, required DateTime to, required ReportFormat format,
      required String clientRequestId}) async => GeneratedReport.fromJson((await _api.postJson('/impact-reports', {
        'client_request_id': clientRequestId, 'scope': platform ? 'PLATFORM' : 'ORGANIZATION', ..._period(from, to),
        'format': format == ReportFormat.pdf ? 'PDF' : 'CSV',
      }))['report'] as Map<String, dynamic>);

  @override
  Future<PageResult<GeneratedReport>> reports({int page = 1}) async {
    final b = await _api.getJson('/impact-reports', query: {'page': page});
    return PageResult(items: [for (final i in b['items'] as List) GeneratedReport.fromJson(i as Map<String, dynamic>)],
        page: b['page'] as int, total: b['total'] as int);
  }

  @override
  Future<GeneratedReport> report(String id) async =>
      GeneratedReport.fromJson((await _api.getJson('/impact-reports/$id'))['report'] as Map<String, dynamic>);

  @override
  Future<(List<int>, String)> file(String id) => _api.getBytes('/impact-reports/$id/file');
}
