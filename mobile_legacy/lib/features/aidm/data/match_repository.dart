import '../../dcm/data/models.dart' show OfferCategory;
import '../../ovam/data/models.dart' show PageResult;
import 'models.dart';

/// Module 2.5 endpoints (docs/contracts/aidm.md).
abstract interface class MatchRepository {
  /// Inbox (C9): NEEDS_RESPONSE soonest closing first; the others newest first.
  Future<PageResult<MatchSummary>> inbox({InboxFilter filter = InboxFilter.needsResponse, int page = 1});

  /// Ranked proposals of an own offer / request (FR-AIDM-03 tie rules).
  Future<PageResult<MatchSummary>> forOffer(String offerId, {int page = 1});
  Future<PageResult<MatchSummary>> forRequest(String requestId, {int page = 1});

  Future<MatchDetail> get(String id);

  /// First acceptance → DONOR_/RECEIVER_ACCEPTED; second → CONFIRMED in one transaction.
  Future<AcceptResult> accept(String id);

  /// Optional reason ≤ 500, shown to the other party; blocks the pair.
  Future<MatchDetail> reject(String id, {String? reason});

  /// Receivers only (PFR-AIDM-03).
  Future<BrowsePage> browse({OfferCategory? category, int page = 1});
  Future<BrowseOfferDetail> browseOffer(String offerId);

  /// Administrators (PFR-AIDM-04/05).
  Future<MatchingSettings> settings();
  Future<MatchingSettings> updateSettings(MatchingSettings input, {required int expectedVersion});
  Future<PageResult<SettingChange>> settingsHistory({int page = 1});
  Future<PageResult<MatchSummary>> adminList({MatchStatus? status, String? accountId, String? offerId, String? requestId, int page = 1});
  Future<AdminMatchDetail> adminGet(String id);
}
