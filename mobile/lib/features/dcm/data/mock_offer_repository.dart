import '../../ovam/data/models.dart' show DownloadedFile, PageResult, PickedFile;
import 'mock_offer_store.dart';
import 'models.dart';
import 'offer_repository.dart';

/// Offers against the in-memory [MockOfferStore] (CLAUDE.md §8: one-line switch).
class MockOfferRepository implements OfferRepository {
  MockOfferRepository(this.store);

  final MockOfferStore store;

  Future<T> _run<T>(T Function() fn) async {
    await store.backend.tick();
    return fn();
  }

  @override
  Future<Offer> create(OfferInput input, {required String clientRequestId}) => _run(() => store.create(input, clientRequestId));

  @override
  Future<PageResult<OfferListItem>> mine({OfferStatus? status, int page = 1}) => _run(() => store.mine(status: status, page: page));

  @override
  Future<Offer> get(String id) => _run(() => store.get(id));

  @override
  Future<OfferChange> update(String id, {required int expectedVersion, required OfferInput input}) =>
      _run(() => store.update(id, expectedVersion, input));

  @override
  Future<OfferChange> cancel(String id, {String? reason}) => _run(() => store.cancel(id, reason));

  @override
  Future<OfferPhoto> addPhoto(String id, PickedFile file) => _run(() => store.addPhoto(id, file));

  @override
  Future<void> removePhoto(String id, String photoId) => _run(() => store.removePhoto(id, photoId));

  @override
  Future<DownloadedFile> photo(String url) => _run(() => store.photo(url));

  @override
  Future<OfferHistory> history(String id) => _run(() => store.history(id));
}
