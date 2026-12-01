import '../../ovam/data/models.dart' show PageResult;
import 'mock_recognition_store.dart';
import 'models.dart';
import 'recognition_repository.dart';

class MockRecognitionRepository implements RecognitionRepository {
  MockRecognitionRepository(this.store);

  final MockRecognitionStore store;

  Future<T> _run<T>(T Function() fn) async {
    await store.backend.tick();
    return fn();
  }

  @override
  Future<TopContributors> topContributors(RankingPeriod period, {DateTime? from, DateTime? to}) =>
      _run(() => store.topContributors(period, from: from, to: to));

  @override
  Future<List<Placement>> activePlacements() => _run(store.activePlacements);

  @override
  Future<PageResult<Placement>> adminPlacements({bool includeEnded = false, int page = 1}) =>
      _run(() => store.adminPlacements(includeEnded: includeEnded, page: page));

  @override
  Future<Placement> createPlacement(PlacementInput input) => _run(() => store.createPlacement(input));

  @override
  Future<Placement> updatePlacement(String id, PlacementInput input) => _run(() => store.updatePlacement(id, input));

  @override
  Future<void> removePlacement(String id) => _run(() => store.removePlacement(id));

  @override
  Future<List<RankingEntry>> suggestions() => _run(store.suggestions);
}
