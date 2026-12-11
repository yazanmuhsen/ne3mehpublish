import '../../ovam/data/models.dart' show PageResult;
import 'mock_volunteer_store.dart';
import 'models.dart';
import 'volunteer_repository.dart';

class MockVolunteerRepository implements VolunteerRepository {
  MockVolunteerRepository(this.store);

  final MockVolunteerStore store;

  Future<T> _run<T>(T Function() fn) async {
    await store.backend.tick();
    return fn();
  }

  @override
  Future<PageResult<Opportunity>> browse({BrowseFilters filters = const BrowseFilters(), int page = 1}) =>
      _run(() => store.browse(filters: filters, page: page));

  @override
  Future<PageResult<Opportunity>> mine({OpportunityStatus? status, int page = 1}) => _run(() => store.mine(status: status, page: page));

  @override
  Future<PageResult<Opportunity>> adminList({OpportunityStatus? status, int page = 1}) => _run(() => store.adminList(status: status, page: page));

  @override
  Future<Opportunity> get(String id) => _run(() => store.get(id));

  @override
  Future<Opportunity> create(OpportunityInput input, {required String clientRequestId}) =>
      _run(() => store.create(input, clientRequestId: clientRequestId));

  @override
  Future<Opportunity> update(String id, OpportunityInput input, {required int expectedVersion}) =>
      _run(() => store.update(id, input, expectedVersion: expectedVersion));

  @override
  Future<Opportunity> cancel(String id, String reason) => _run(() => store.cancel(id, reason));

  @override
  Future<Opportunity> complete(String id, Map<String, int> attendance) => _run(() => store.complete(id, attendance));

  @override
  Future<PageResult<Application>> applications(String opportunityId, {int page = 1}) => _run(() => store.applications(opportunityId, page: page));

  @override
  Future<Application> apply(String opportunityId, ApplicationInput input, {required String clientRequestId}) =>
      _run(() => store.apply(opportunityId, input, clientRequestId: clientRequestId));

  @override
  Future<PageResult<Application>> myApplications({ApplicationStatus? status, int page = 1}) =>
      _run(() => store.myApplications(status: status, page: page));

  @override
  Future<Application> accept(String applicationId, {bool confirmOverCapacity = false}) =>
      _run(() => store.accept(applicationId, confirmOverCapacity: confirmOverCapacity));

  @override
  Future<Application> reject(String applicationId, {String? reason}) => _run(() => store.reject(applicationId, reason: reason));

  @override
  Future<Application> withdraw(String applicationId) => _run(() => store.withdraw(applicationId));
}
