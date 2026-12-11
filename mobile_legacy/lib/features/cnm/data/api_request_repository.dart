import '../../../core/api/api_client.dart';
import '../../dcm/data/models.dart' show OfferHistory;
import '../../ovam/data/models.dart' show PageResult;
import 'models.dart';
import 'request_repository.dart';

class ApiRequestRepository implements RequestRepository {
  ApiRequestRepository(this._api);

  final ApiClient _api;

  static DonationRequest _req(Map<String, dynamic> b) => DonationRequest.fromJson(b['request'] as Map<String, dynamic>);

  @override
  Future<DonationRequest> create(RequestInput input, {required String clientRequestId}) async =>
      _req(await _api.postJson('/requests', {'client_request_id': clientRequestId, ...input.toJson()}));

  @override
  Future<PageResult<RequestListItem>> mine({RequestStatus? status, int page = 1}) async {
    final b = await _api.getJson('/requests/mine', query: {'status': status?.api, 'page': page});
    return PageResult(
      items: [for (final i in b['items'] as List) RequestListItem.fromJson(i as Map<String, dynamic>)],
      page: b['page'] as int,
      total: b['total'] as int,
    );
  }

  @override
  Future<DonationRequest> get(String id) async => _req(await _api.getJson('/requests/$id'));

  @override
  Future<RequestChange> update(String id, {required int expectedVersion, required RequestInput input}) async {
    final b = await _api.patchJson('/requests/$id', {'expected_version': expectedVersion, ...input.toJson()});
    return RequestChange(request: _req(b), cancelledProposals: b['cancelled_proposals_count'] as int? ?? 0);
  }

  @override
  Future<RequestChange> close(String id, {String? reason}) async {
    final r = reason?.trim();
    final b = await _api.postJson('/requests/$id/close', {if (r != null && r.isNotEmpty) 'reason': r});
    return RequestChange(request: _req(b), cancelledProposals: b['cancelled_proposals_count'] as int? ?? 0);
  }

  @override
  Future<OfferHistory> history(String id) async => OfferHistory.fromJson(await _api.getJson('/requests/$id/history'));
}
