import '../../ovam/data/models.dart' show PageResult;
import 'mock_tag_store.dart';
import 'models.dart';
import 'tag_repository.dart';

class MockTagRepository implements TagRepository {
  MockTagRepository(this.store);

  final MockTagStore store;

  Future<T> _run<T>(T Function() fn) async {
    await store.backend.tick();
    return fn();
  }

  @override
  Future<List<TagDefinition>> tags() => _run(store.tags);

  @override
  Future<TagDefinition> updateTag(String code, {required TagMode mode, required Map<String, num> criteria, required int expectedVersion}) =>
      _run(() => store.updateTag(code, mode: mode, criteria: criteria, expectedVersion: expectedVersion));

  @override
  Future<PageResult<TagRecommendation>> recommendations({int page = 1}) => _run(() => store.recommendations(page: page));

  @override
  Future<TagRecommendation> approve(String id) => _run(() => store.approve(id));

  @override
  Future<TagRecommendation> dismiss(String id) => _run(() => store.dismiss(id));

  @override
  Future<void> revoke(String accountId, String code, String reason) => _run(() => store.revoke(accountId, code, reason));

  @override
  Future<void> reEnable(String accountId, String code) => _run(() => store.reEnable(accountId, code));
}
