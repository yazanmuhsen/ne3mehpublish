import '../../ovam/data/models.dart' show PageResult;
import 'models.dart';

/// Module 2.15 (docs/contracts/oqst.md). Implemented by MockTagRepository and ApiTagRepository.
abstract interface class TagRepository {
  Future<List<TagDefinition>> tags();

  Future<TagDefinition> updateTag(String code, {required TagMode mode, required Map<String, num> criteria, required int expectedVersion});

  Future<PageResult<TagRecommendation>> recommendations({int page = 1});

  Future<TagRecommendation> approve(String id);

  Future<TagRecommendation> dismiss(String id);

  Future<void> revoke(String accountId, String code, String reason);

  Future<void> reEnable(String accountId, String code);
}
