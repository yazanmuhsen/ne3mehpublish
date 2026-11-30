import '../../ovam/data/models.dart' show PageResult;
import 'impact_repository.dart';
import 'mock_impact_store.dart';
import 'models.dart';

class MockImpactRepository implements ImpactRepository {
  MockImpactRepository(this.store);

  final MockImpactStore store;

  Future<T> _run<T>(T Function() fn) async {
    await store.backend.tick();
    return fn();
  }

  @override
  Future<ImpactSummary> mine(DateTime from, DateTime to) => _run(() => store.mine(from, to));

  @override
  Future<PlatformOverview> overview(DateTime from, DateTime to) => _run(() => store.overview(from, to));

  @override
  Future<List<ImpactFactor>> factors({FactorKind? kind}) => _run(() => store.factors(kind: kind));

  @override
  Future<ImpactFactor> addFactor(FactorInput input) => _run(() => store.addFactor(input));

  @override
  Future<GeneratedReport> createReport({required bool platform, required DateTime from, required DateTime to, required ReportFormat format,
      required String clientRequestId}) =>
      _run(() => store.createReport(platform: platform, from: from, to: to, format: format, clientRequestId: clientRequestId));

  @override
  Future<PageResult<GeneratedReport>> reports({int page = 1}) => _run(() => store.reports(page: page));

  @override
  Future<GeneratedReport> report(String id) => _run(() => store.report(id));

  @override
  Future<(List<int>, String)> file(String id) => _run(() => store.file(id));
}
