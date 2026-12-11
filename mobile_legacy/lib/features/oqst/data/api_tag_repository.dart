import '../../../core/api/api_client.dart';
import '../../ovam/data/models.dart' show PageResult;
import 'models.dart';
import 'tag_repository.dart';

class ApiTagRepository implements TagRepository {
  ApiTagRepository(this._api);

  final ApiClient _api;

  @override
  Future<List<TagDefinition>> tags() async =>
      [for (final t in (await _api.getJson('/tags'))['tags'] as List) TagDefinition.fromJson(t as Map<String, dynamic>)];

  @override
  Future<TagDefinition> updateTag(String code, {required TagMode mode, required Map<String, num> criteria, required int expectedVersion}) async =>
      TagDefinition.fromJson((await _api.putJson('/admin/tags/$code', {'mode': mode.api, 'criteria': criteria, 'expected_version': expectedVersion}))['tag']
          as Map<String, dynamic>);

  @override
  Future<PageResult<TagRecommendation>> recommendations({int page = 1}) async {
    final j = await _api.getJson('/admin/tag-recommendations', query: {'page': page});
    return PageResult(
      items: [for (final r in j['items'] as List) TagRecommendation.fromJson(r as Map<String, dynamic>)],
      page: j['page'] as int,
      total: j['total'] as int,
    );
  }

  @override
  Future<TagRecommendation> approve(String id) async =>
      TagRecommendation.fromJson((await _api.postJson('/admin/tag-recommendations/$id/approve'))['recommendation'] as Map<String, dynamic>);

  @override
  Future<TagRecommendation> dismiss(String id) async =>
      TagRecommendation.fromJson((await _api.postJson('/admin/tag-recommendations/$id/dismiss'))['recommendation'] as Map<String, dynamic>);

  @override
  Future<void> revoke(String accountId, String code, String reason) async {
    await _api.postJson('/admin/accounts/$accountId/tags/$code/revoke', {'reason': reason});
  }

  @override
  Future<void> reEnable(String accountId, String code) async {
    await _api.postEmpty('/admin/accounts/$accountId/tags/$code/re-enable');
  }
}
