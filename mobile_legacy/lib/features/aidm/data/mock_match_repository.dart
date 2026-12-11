import '../../dcm/data/models.dart' show OfferCategory;
import '../../ovam/data/models.dart' show PageResult;
import 'match_repository.dart';
import 'mock_match_store.dart';
import 'models.dart';

/// Matching against the in-memory [MockMatchStore] (CLAUDE.md §8: one-line switch).
class MockMatchRepository implements MatchRepository {
  MockMatchRepository(this.store);

  final MockMatchStore store;

  Future<T> _run<T>(T Function() fn) async {
    await store.backend.tick();
    return fn();
  }

  @override
  Future<PageResult<MatchSummary>> inbox({InboxFilter filter = InboxFilter.needsResponse, int page = 1}) =>
      _run(() => store.inbox(filter: filter, page: page));

  @override
  Future<PageResult<MatchSummary>> forOffer(String offerId, {int page = 1}) => _run(() => store.forOffer(offerId));

  @override
  Future<PageResult<MatchSummary>> forRequest(String requestId, {int page = 1}) => _run(() => store.forRequest(requestId));

  @override
  Future<MatchDetail> get(String id) => _run(() => store.get(id));

  @override
  Future<AcceptResult> accept(String id) => _run(() => store.accept(id));

  @override
  Future<MatchDetail> reject(String id, {String? reason}) => _run(() => store.reject(id, reason: reason));

  @override
  Future<BrowsePage> browse({OfferCategory? category, int page = 1}) => _run(() => store.browse(category: category, page: page));

  @override
  Future<BrowseOfferDetail> browseOffer(String offerId) => _run(() => store.browseOffer(offerId));

  @override
  Future<MatchingSettings> settings() => _run(store.settings);

  @override
  Future<MatchingSettings> updateSettings(MatchingSettings input, {required int expectedVersion}) =>
      _run(() => store.updateSettings(input, expectedVersion: expectedVersion));

  @override
  Future<PageResult<SettingChange>> settingsHistory({int page = 1}) => _run(() => store.settingsHistory(page: page));

  @override
  Future<PageResult<MatchSummary>> adminList({MatchStatus? status, String? accountId, String? offerId, String? requestId, int page = 1}) =>
      _run(() => store.adminList(status: status, accountId: accountId, offerId: offerId, requestId: requestId, page: page));

  @override
  Future<AdminMatchDetail> adminGet(String id) => _run(() => store.adminGet(id));
}
