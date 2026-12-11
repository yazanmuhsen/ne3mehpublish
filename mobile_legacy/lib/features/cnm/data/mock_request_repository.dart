import '../../dcm/data/models.dart' show OfferHistory;
import '../../ovam/data/models.dart' show PageResult;
import 'mock_request_store.dart';
import 'models.dart';
import 'request_repository.dart';

/// Requests against the in-memory [MockRequestStore] (CLAUDE.md §8: one-line switch).
class MockRequestRepository implements RequestRepository {
  MockRequestRepository(this.store);

  final MockRequestStore store;

  Future<T> _run<T>(T Function() fn) async {
    await store.backend.tick();
    return fn();
  }

  @override
  Future<DonationRequest> create(RequestInput input, {required String clientRequestId}) => _run(() => store.create(input, clientRequestId));

  @override
  Future<PageResult<RequestListItem>> mine({RequestStatus? status, int page = 1}) => _run(() => store.mine(status: status, page: page));

  @override
  Future<DonationRequest> get(String id) => _run(() => store.get(id));

  @override
  Future<RequestChange> update(String id, {required int expectedVersion, required RequestInput input}) =>
      _run(() => store.update(id, expectedVersion, input));

  @override
  Future<RequestChange> close(String id, {String? reason}) => _run(() => store.close(id, reason));

  @override
  Future<OfferHistory> history(String id) => _run(() => store.history(id));
}
