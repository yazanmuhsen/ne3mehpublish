import '../../ovam/data/models.dart' show PageResult;
import 'models.dart';

/// Module 2.14 (docs/contracts/ora.md). Implemented by MockRecognitionRepository and ApiRecognitionRepository.
abstract interface class RecognitionRepository {
  Future<TopContributors> topContributors(RankingPeriod period, {DateTime? from, DateTime? to});

  Future<List<Placement>> activePlacements();

  Future<PageResult<Placement>> adminPlacements({bool includeEnded = false, int page = 1});

  Future<Placement> createPlacement(PlacementInput input);

  Future<Placement> updatePlacement(String id, PlacementInput input);

  Future<void> removePlacement(String id);

  Future<List<RankingEntry>> suggestions();
}
