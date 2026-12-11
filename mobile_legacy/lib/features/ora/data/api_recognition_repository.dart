import '../../../core/api/api_client.dart';
import '../../dcm/data/models.dart' show formatApiDate;
import '../../ovam/data/models.dart' show PageResult;
import 'models.dart';
import 'recognition_repository.dart';

class ApiRecognitionRepository implements RecognitionRepository {
  ApiRecognitionRepository(this._api);

  final ApiClient _api;

  @override
  Future<TopContributors> topContributors(RankingPeriod period, {DateTime? from, DateTime? to}) async => TopContributors.fromJson(
      await _api.getJson('/recognition/top-contributors', query: {
        'period': period.api,
        'from': from == null ? null : formatApiDate(from),
        'to': to == null ? null : formatApiDate(to),
      }));

  @override
  Future<List<Placement>> activePlacements() async =>
      [for (final p in (await _api.getJson('/placements/active'))['placements'] as List) Placement.fromJson(p as Map<String, dynamic>)];

  @override
  Future<PageResult<Placement>> adminPlacements({bool includeEnded = false, int page = 1}) async {
    final j = await _api.getJson('/admin/placements', query: {'include_ended': includeEnded, 'page': page});
    return PageResult(
      items: [for (final p in j['items'] as List) Placement.fromJson(p as Map<String, dynamic>)],
      page: j['page'] as int,
      total: j['total'] as int,
    );
  }

  @override
  Future<Placement> createPlacement(PlacementInput input) async =>
      Placement.fromJson((await _api.postJson('/admin/placements', input.toJson()))['placement'] as Map<String, dynamic>);

  @override
  Future<Placement> updatePlacement(String id, PlacementInput input) async =>
      Placement.fromJson((await _api.patchJson('/admin/placements/$id', input.toJson()))['placement'] as Map<String, dynamic>);

  @override
  Future<void> removePlacement(String id) => _api.delete('/admin/placements/$id');

  @override
  Future<List<RankingEntry>> suggestions() async =>
      [for (final e in (await _api.getJson('/admin/placements/suggestions'))['entries'] as List) RankingEntry.fromJson(e as Map<String, dynamic>)];
}
