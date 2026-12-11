import '../../ovam/data/models.dart' show PageResult;
import 'donation_repository.dart';
import 'mock_donation_store.dart';
import 'models.dart';

/// Donations against the in-memory [MockDonationStore] (CLAUDE.md §8: one-line switch).
class MockDonationRepository implements DonationRepository {
  MockDonationRepository(this.store);

  final MockDonationStore store;

  Future<T> _run<T>(T Function() fn) async {
    await store.backend.tick();
    return fn();
  }

  @override
  Future<PageResult<DonationSummary>> list({DonationView view = DonationView.active, HistoryFilters? filters, int page = 1}) =>
      _run(() => store.list(view: view, filters: filters, page: page));

  @override
  Future<Donation> get(String id) => _run(() => store.get(id));

  @override
  Future<PageResult<Message>> messages(String id, {int page = 1}) => _run(() => store.messages(id, page: page));

  @override
  Future<Message> post(String id, String body, {required String clientRequestId}) => _run(() => store.post(id, body, clientRequestId: clientRequestId));

  @override
  Future<Arrangement> propose(String id, ArrangementValues values, {int? expectedVersion}) =>
      _run(() => store.propose(id, values, expectedVersion: expectedVersion));

  @override
  Future<Arrangement> accept(String id, {required int expectedVersion}) => _run(() => store.accept(id, expectedVersion: expectedVersion));

  @override
  Future<Arrangement> reject(String id, {required int expectedVersion, String? reason}) =>
      _run(() => store.reject(id, expectedVersion: expectedVersion, reason: reason));

  @override
  Future<HandoffContact> setContact(String id, {required String name, required String phone}) => _run(() => store.setContact(id, name: name, phone: phone));

  @override
  Future<ReportRef> report(String id, ProblemType type, String description, {required String clientRequestId}) =>
      _run(() => store.report(id, type, description, clientRequestId: clientRequestId));
}
