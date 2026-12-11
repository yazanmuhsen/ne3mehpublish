import '../../ovam/data/models.dart' show DownloadedFile, PageResult, PickedFile;
import 'models.dart';

/// Module 2.2 endpoints (docs/contracts/dcm.md).
abstract interface class OfferRepository {
  /// 1. Create (directly AVAILABLE). A repeat [clientRequestId] returns the stored offer.
  Future<Offer> create(OfferInput input, {required String clientRequestId});

  /// 2. Own offers, newest first, filtered on the effective status.
  Future<PageResult<OfferListItem>> mine({OfferStatus? status, int page = 1});

  /// 3. Detail (owner, or an administrator for any non-Draft offer).
  Future<Offer> get(String id);

  /// 4. Edit an AVAILABLE offer (OFFER_CHANGED when [expectedVersion] is stale).
  Future<OfferChange> update(String id, {required int expectedVersion, required OfferInput input});

  /// 5. Cancel (optional reason ≤ 500).
  Future<OfferChange> cancel(String id, {String? reason});

  /// 6–7. Photos (0–5, JPG/PNG ≤ 5 MB, while AVAILABLE).
  Future<OfferPhoto> addPhoto(String id, PickedFile file);
  Future<void> removePhoto(String id, String photoId);

  /// 8. A photo's bytes (authenticated).
  Future<DownloadedFile> photo(String url);

  /// 9. Status and edit history.
  Future<OfferHistory> history(String id);
}
