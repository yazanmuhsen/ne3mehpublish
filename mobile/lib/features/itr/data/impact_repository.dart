import '../../ovam/data/models.dart' show PageResult;
import 'models.dart';

/// Module 2.10 endpoints (docs/contracts/itr.md).
abstract interface class ImpactRepository {
  Future<ImpactSummary> mine(DateTime from, DateTime to);
  Future<PlatformOverview> overview(DateTime from, DateTime to);
  Future<List<ImpactFactor>> factors({FactorKind? kind});
  Future<ImpactFactor> addFactor(FactorInput input);
  Future<GeneratedReport> createReport({required bool platform, required DateTime from, required DateTime to, required ReportFormat format,
      required String clientRequestId});
  Future<PageResult<GeneratedReport>> reports({int page = 1});
  Future<GeneratedReport> report(String id);
  Future<(List<int>, String)> file(String id);
}
