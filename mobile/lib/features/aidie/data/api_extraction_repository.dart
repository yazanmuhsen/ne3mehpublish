import '../../../core/api/api_client.dart';
import '../../dcm/data/models.dart';
import '../../ovam/data/models.dart' show PageResult;
import 'extraction_repository.dart';
import 'models.dart';

class ApiExtractionRepository implements ExtractionRepository {
  ApiExtractionRepository(this._api);

  final ApiClient _api;

  static Extraction _ex(Map<String, dynamic> b) => Extraction.fromJson(b['extraction'] as Map<String, dynamic>);

  static PageResult<T> _page<T>(Map<String, dynamic> b, T Function(Map<String, dynamic>) item) => PageResult(
    items: [for (final i in b['items'] as List) item(i as Map<String, dynamic>)],
    page: b['page'] as int,
    total: b['total'] as int,
  );

  @override
  Future<Extraction> submit(String description, {required String clientRequestId}) async =>
      _ex(await _api.postJson('/ai-extractions', {'client_request_id': clientRequestId, 'description': description}));

  @override
  Future<PageResult<AttentionItem>> attention({ExtractionStatus? status, int page = 1}) async =>
      _page(await _api.getJson('/ai-extractions', query: {'status': status?.api, 'page': page}), AttentionItem.fromJson);

  @override
  Future<ExtractionDetail> extraction(String id) async => ExtractionDetail.fromJson(await _api.getJson('/ai-extractions/$id'));

  @override
  Future<void> discard(String id) => _api.delete('/ai-extractions/$id');

  @override
  Future<Extraction> retry(String id) async => _ex(await _api.postJson('/ai-extractions/$id/retry'));

  @override
  Future<PageResult<DraftSummary>> drafts({int page = 1}) async =>
      _page(await _api.getJson('/drafts', query: {'page': page}), DraftSummary.fromJson);

  @override
  Future<DraftDetail> draft(String id) async => DraftDetail.fromJson(await _api.getJson('/drafts/$id'));

  @override
  Future<Draft> save(String id, {required int expectedVersion, required OfferInput input}) async =>
      Draft.fromJson((await _api.patchJson('/drafts/$id', draftPatchJson(input, expectedVersion)))['draft'] as Map<String, dynamic>);

  @override
  Future<bool> deleteDraft(String id) async => (await _api.deleteJson('/drafts/$id'))['description_deleted'] as bool? ?? false;

  @override
  Future<Offer> confirm(String id, {required int expectedVersion, required OfferInput input}) async => Offer.fromJson(
      (await _api.postJson('/drafts/$id/confirm', {'expected_version': expectedVersion, ...input.toJson()}))['offer']
          as Map<String, dynamic>);
}
