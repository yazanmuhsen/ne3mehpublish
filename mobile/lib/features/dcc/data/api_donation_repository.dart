import '../../../core/api/api_client.dart';
import '../../ovam/data/models.dart' show PageResult;
import 'donation_repository.dart';
import 'models.dart';

class ApiDonationRepository implements DonationRepository {
  ApiDonationRepository(this._api);

  final ApiClient _api;

  static PageResult<T> _page<T>(Map<String, dynamic> b, T Function(Map<String, dynamic>) f) =>
      PageResult(items: [for (final i in b['items'] as List) f(i as Map<String, dynamic>)], page: b['page'] as int, total: b['total'] as int);

  static Arrangement _arr(Map<String, dynamic> b) => Arrangement.fromJson(b['arrangement'] as Map<String, dynamic>);

  @override
  Future<PageResult<DonationSummary>> list({DonationView view = DonationView.active, HistoryFilters? filters, int page = 1}) async =>
      _page(await _api.getJson('/donations', query: {...(filters ?? HistoryFilters(view: view)).toQuery(), 'page': page}), DonationSummary.fromJson);

  @override
  Future<Donation> get(String id) async => Donation.fromJson((await _api.getJson('/donations/$id'))['donation'] as Map<String, dynamic>);

  @override
  Future<PageResult<Message>> messages(String id, {int page = 1}) async =>
      _page(await _api.getJson('/donations/$id/messages', query: {'page': page}), Message.fromJson);

  @override
  Future<Message> post(String id, String body, {required String clientRequestId}) async => Message.fromJson(
    (await _api.postJson('/donations/$id/messages', {'client_request_id': clientRequestId, 'body': body}))['message'] as Map<String, dynamic>,
  );

  @override
  Future<Arrangement> propose(String id, ArrangementValues values, {int? expectedVersion}) async =>
      _arr(await _api.postJson('/donations/$id/arrangement/proposals', {...values.toJson(), 'expected_version': expectedVersion}));

  @override
  Future<Arrangement> accept(String id, {required int expectedVersion}) async =>
      _arr(await _api.postJson('/donations/$id/arrangement/accept', {'expected_version': expectedVersion}));

  @override
  Future<Arrangement> reject(String id, {required int expectedVersion, String? reason}) async {
    final r = reason?.trim();
    return _arr(await _api.postJson('/donations/$id/arrangement/reject',
        {'expected_version': expectedVersion, if (r != null && r.isNotEmpty) 'reason': r}));
  }

  @override
  Future<HandoffContact> setContact(String id, {required String name, required String phone}) async => HandoffContact.fromJson(
    (await _api.putJson('/donations/$id/handoff-contact', {'name': name.trim(), 'phone': phone.trim()}))['contact'] as Map<String, dynamic>,
  );

  @override
  Future<ReportRef> report(String id, ProblemType type, String description, {required String clientRequestId}) async => ReportRef.fromJson(
    (await _api.postJson('/donations/$id/reports',
        {'client_request_id': clientRequestId, 'problem_type': type.api, 'description': description.trim()}))['report'] as Map<String, dynamic>,
  );
}
