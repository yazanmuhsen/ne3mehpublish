import '../../dcc/data/models.dart';
import '../../ovam/data/models.dart' show PageResult;

/// Module 2.7 endpoints (docs/contracts/thc.md).
abstract interface class ThcRepository {
  /// FR-THC-04: once per side; returns the updated donation page.
  Future<Donation> confirm(String id, ConfirmationAnswer answer, {String? receivedQuantity, String? note, String? reason});

  /// Administrators (FR-THC-06, D-24, D-25): reason required.
  Future<Donation> moveUnderReview(String id, String reason);
  Future<Donation> extend(String id, String reason);
  Future<Donation> complete(String id, String reason);
  Future<Donation> cancel(String id, String reason);

  /// Under Review donations, oldest first, with age and highlight.
  Future<PageResult<DonationSummary>> underReview({int page = 1});
}
