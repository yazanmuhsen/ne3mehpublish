import '../../dcm/data/models.dart';
import '../../ovam/data/models.dart' show PageResult;
import 'models.dart';

/// Module 2.3 endpoints (docs/contracts/aidie.md). Implemented by the mock and the API.
abstract interface class ExtractionRepository {
  /// 1. Submit a description → PROCESSING (a repeated client_request_id returns the stored one).
  Future<Extraction> submit(String description, {required String clientRequestId});

  /// 2. Needs attention (PROCESSING, FAILED, NO_ITEMS).
  Future<PageResult<AttentionItem>> attention({ExtractionStatus? status, int page = 1});

  /// 3. One extraction with its description, Drafts and published offers.
  Future<ExtractionDetail> extraction(String id);

  /// 4. Discard a FAILED or NO_ITEMS extraction.
  Future<void> discard(String id);

  /// 5. Try a FAILED extraction again.
  Future<Extraction> retry(String id);

  /// 6. My drafts.
  Future<PageResult<DraftSummary>> drafts({int page = 1});

  /// 7. A Draft with its hints and the original description.
  Future<DraftDetail> draft(String id);

  /// 8. Save (format checks only).
  Future<Draft> save(String id, {required int expectedVersion, required OfferInput input});

  /// 9. Delete a Draft; returns whether the description was deleted too.
  Future<bool> deleteDraft(String id);

  /// 10. Confirm into an AVAILABLE offer (same id).
  Future<Offer> confirm(String id, {required int expectedVersion, required OfferInput input});
}
