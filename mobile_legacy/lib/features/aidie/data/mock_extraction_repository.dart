import '../../dcm/data/models.dart';
import '../../ovam/data/models.dart' show PageResult;
import 'extraction_repository.dart';
import 'mock_extraction_store.dart';
import 'models.dart';

class MockExtractionRepository implements ExtractionRepository {
  MockExtractionRepository(this.store);

  final MockExtractionStore store;

  Future<T> _call<T>(T Function() f) async {
    await store.backend.tick();
    return f();
  }

  @override
  Future<Extraction> submit(String description, {required String clientRequestId}) =>
      _call(() => store.submit(description, clientRequestId));

  @override
  Future<PageResult<AttentionItem>> attention({ExtractionStatus? status, int page = 1}) =>
      _call(() => store.attention(status: status, page: page));

  @override
  Future<ExtractionDetail> extraction(String id) => _call(() => store.extraction(id));

  @override
  Future<void> discard(String id) => _call(() => store.discard(id));

  @override
  Future<Extraction> retry(String id) => _call(() => store.retry(id));

  @override
  Future<PageResult<DraftSummary>> drafts({int page = 1}) => _call(() => store.drafts(page: page));

  @override
  Future<DraftDetail> draft(String id) => _call(() => store.draft(id));

  @override
  Future<Draft> save(String id, {required int expectedVersion, required OfferInput input}) =>
      _call(() => store.save(id, expectedVersion, input));

  @override
  Future<bool> deleteDraft(String id) => _call(() => store.deleteDraft(id));

  @override
  Future<Offer> confirm(String id, {required int expectedVersion, required OfferInput input}) =>
      _call(() => store.confirm(id, expectedVersion, input));
}
