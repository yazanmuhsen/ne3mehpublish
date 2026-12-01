import '../../../core/api/api_client.dart';
import '../../ovam/data/models.dart' show PageResult;
import 'models.dart';
import 'volunteer_repository.dart';

class ApiVolunteerRepository implements VolunteerRepository {
  ApiVolunteerRepository(this._api);

  final ApiClient _api;

  PageResult<T> _page<T>(Map<String, dynamic> j, T Function(Map<String, dynamic>) parse) =>
      PageResult(items: [for (final i in j['items'] as List) parse(i as Map<String, dynamic>)], page: j['page'] as int, total: j['total'] as int);

  Opportunity _opp(Map<String, dynamic> j) => Opportunity.fromJson(j['opportunity'] as Map<String, dynamic>);
  Application _app(Map<String, dynamic> j) => Application.fromJson(j['application'] as Map<String, dynamic>);

  @override
  Future<PageResult<Opportunity>> browse({BrowseFilters filters = const BrowseFilters(), int page = 1}) async =>
      _page(await _api.getJson('/opportunities', query: {...filters.toQuery(), 'page': page}), Opportunity.fromJson);

  @override
  Future<PageResult<Opportunity>> mine({OpportunityStatus? status, int page = 1}) async =>
      _page(await _api.getJson('/opportunities/mine', query: {'status': status?.api, 'page': page}), Opportunity.fromJson);

  @override
  Future<PageResult<Opportunity>> adminList({OpportunityStatus? status, int page = 1}) async =>
      _page(await _api.getJson('/admin/opportunities', query: {'status': status?.api, 'page': page}), Opportunity.fromJson);

  @override
  Future<Opportunity> get(String id) async => _opp(await _api.getJson('/opportunities/$id'));

  @override
  Future<Opportunity> create(OpportunityInput input, {required String clientRequestId}) async =>
      _opp(await _api.postJson('/opportunities', {...input.toJson(), 'client_request_id': clientRequestId}));

  @override
  Future<Opportunity> update(String id, OpportunityInput input, {required int expectedVersion}) async =>
      _opp(await _api.patchJson('/opportunities/$id', {...input.toJson(), 'expected_version': expectedVersion}));

  @override
  Future<Opportunity> cancel(String id, String reason) async => _opp(await _api.postJson('/opportunities/$id/cancel', {'reason': reason}));

  @override
  Future<Opportunity> complete(String id, Map<String, int> attendance) async => _opp(await _api.postJson('/opportunities/$id/complete', {
    'attendance': [for (final e in attendance.entries) {'application_id': e.key, 'attended_count': e.value}],
  }));

  @override
  Future<PageResult<Application>> applications(String opportunityId, {int page = 1}) async =>
      _page(await _api.getJson('/opportunities/$opportunityId/applications', query: {'page': page}), Application.fromJson);

  @override
  Future<Application> apply(String opportunityId, ApplicationInput input, {required String clientRequestId}) async =>
      _app(await _api.postJson('/opportunities/$opportunityId/applications', input.toJson(clientRequestId)));

  @override
  Future<PageResult<Application>> myApplications({ApplicationStatus? status, int page = 1}) async =>
      _page(await _api.getJson('/applications/mine', query: {'status': status?.api, 'page': page}), Application.fromJson);

  @override
  Future<Application> accept(String applicationId, {bool confirmOverCapacity = false}) async =>
      _app(await _api.postJson('/applications/$applicationId/accept', {'confirm_over_capacity': confirmOverCapacity}));

  @override
  Future<Application> reject(String applicationId, {String? reason}) async =>
      _app(await _api.postJson('/applications/$applicationId/reject', {'reason': (reason ?? '').trim().isEmpty ? null : reason!.trim()}));

  @override
  Future<Application> withdraw(String applicationId) async => _app(await _api.postJson('/applications/$applicationId/withdraw'));
}
