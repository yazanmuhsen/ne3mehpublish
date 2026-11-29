import '../../../core/api/api_client.dart';
import '../../dcm/data/models.dart' show OfferCategory;
import '../../ovam/data/models.dart' show PageResult;
import 'match_repository.dart';
import 'models.dart';

class ApiMatchRepository implements MatchRepository {
  ApiMatchRepository(this._api);

  final ApiClient _api;

  static PageResult<T> _page<T>(Map<String, dynamic> b, T Function(Map<String, dynamic>) f) => PageResult(
    items: [for (final i in b['items'] as List) f(i as Map<String, dynamic>)],
    page: b['page'] as int,
    total: b['total'] as int,
  );

  static MatchDetail _m(Map<String, dynamic> b) => MatchDetail.fromJson(b['match'] as Map<String, dynamic>);

  @override
  Future<PageResult<MatchSummary>> inbox({InboxFilter filter = InboxFilter.needsResponse, int page = 1}) async =>
      _page(await _api.getJson('/matches/inbox', query: {'filter': filter.api, 'page': page}), MatchSummary.fromJson);

  @override
  Future<PageResult<MatchSummary>> forOffer(String offerId, {int page = 1}) async =>
      _page(await _api.getJson('/offers/$offerId/matches', query: {'page': page}), MatchSummary.fromJson);

  @override
  Future<PageResult<MatchSummary>> forRequest(String requestId, {int page = 1}) async =>
      _page(await _api.getJson('/requests/$requestId/matches', query: {'page': page}), MatchSummary.fromJson);

  @override
  Future<MatchDetail> get(String id) async => _m(await _api.getJson('/matches/$id'));

  @override
  Future<AcceptResult> accept(String id) async => AcceptResult.fromJson(await _api.postJson('/matches/$id/accept'));

  @override
  Future<MatchDetail> reject(String id, {String? reason}) async {
    final r = reason?.trim();
    return _m(await _api.postJson('/matches/$id/reject', {if (r != null && r.isNotEmpty) 'reason': r}));
  }

  @override
  Future<BrowsePage> browse({OfferCategory? category, int page = 1}) async {
    final b = await _api.getJson('/browse/offers', query: {'category': category?.api, 'page': page});
    return BrowsePage(
      items: [for (final i in b['items'] as List) BrowseOffer.fromJson(i as Map<String, dynamic>)],
      page: b['page'] as int,
      total: b['total'] as int,
      featured: [for (final f in (b['featured'] as List? ?? const [])) f as Map<String, dynamic>],
    );
  }

  @override
  Future<BrowseOfferDetail> browseOffer(String offerId) async => BrowseOfferDetail.fromJson(await _api.getJson('/browse/offers/$offerId'));

  @override
  Future<MatchingSettings> settings() async =>
      MatchingSettings.fromJson((await _api.getJson('/admin/matching-settings'))['settings'] as Map<String, dynamic>);

  @override
  Future<MatchingSettings> updateSettings(MatchingSettings input, {required int expectedVersion}) async => MatchingSettings.fromJson(
    (await _api.putJson('/admin/matching-settings', {...input.toJson(), 'expected_version': expectedVersion}))['settings'] as Map<String, dynamic>,
  );

  @override
  Future<PageResult<SettingChange>> settingsHistory({int page = 1}) async =>
      _page(await _api.getJson('/admin/matching-settings/history', query: {'page': page}), SettingChange.fromJson);

  @override
  Future<PageResult<MatchSummary>> adminList({MatchStatus? status, String? accountId, String? offerId, String? requestId, int page = 1}) async =>
      _page(
        await _api.getJson('/admin/matches', query: {
          'status': status?.api, 'account_id': accountId, 'offer_id': offerId, 'request_id': requestId, 'page': page,
        }),
        MatchSummary.fromJson,
      );

  @override
  Future<AdminMatchDetail> adminGet(String id) async => AdminMatchDetail.fromJson(await _api.getJson('/admin/matches/$id'));
}
