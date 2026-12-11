import '../../dcc/data/mock_donation_store.dart';
import '../../dcc/data/models.dart';
import '../../ovam/data/models.dart' show PageResult;
import 'thc_repository.dart';

/// 2.7 against the shared in-memory [MockDonationStore] (CLAUDE.md §8: one-line switch).
class MockThcRepository implements ThcRepository {
  MockThcRepository(this.store);

  final MockDonationStore store;

  Future<T> _run<T>(T Function() fn) async {
    await store.backend.tick();
    return fn();
  }

  @override
  Future<Donation> confirm(String id, ConfirmationAnswer answer, {String? receivedQuantity, String? note, String? reason}) =>
      _run(() => store.confirm(id, answer, receivedQuantity: receivedQuantity, note: note, reason: reason));

  @override
  Future<Donation> moveUnderReview(String id, String reason) => _run(() => store.moveUnderReview(id, reason));

  @override
  Future<Donation> extend(String id, String reason) => _run(() => store.extend(id, reason));

  @override
  Future<Donation> complete(String id, String reason) => _run(() => store.complete(id, reason));

  @override
  Future<Donation> cancel(String id, String reason) => _run(() => store.cancel(id, reason));

  @override
  Future<PageResult<DonationSummary>> underReview({int page = 1}) => _run(() => store.underReviewList(page: page));
}
