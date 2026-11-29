import '../../dcm/data/models.dart' show OfferHistory;
import '../../ovam/data/models.dart' show PageResult;
import 'models.dart';

/// Module 2.4 endpoints (docs/contracts/cnm.md).
abstract interface class RequestRepository {
  /// 1. Create (directly OPEN). A repeat [clientRequestId] returns the stored request.
  Future<DonationRequest> create(RequestInput input, {required String clientRequestId});

  /// 2. Own requests, newest first, filtered on the effective status.
  Future<PageResult<RequestListItem>> mine({RequestStatus? status, int page = 1});

  /// 3. Detail (owner or administrator).
  Future<DonationRequest> get(String id);

  /// 4. Edit an OPEN request (REQUEST_CHANGED when [expectedVersion] is stale).
  Future<RequestChange> update(String id, {required int expectedVersion, required RequestInput input});

  /// 5. Close (optional reason ≤ 500).
  Future<RequestChange> close(String id, {String? reason});

  /// 6. Status and edit history.
  Future<OfferHistory> history(String id);
}
