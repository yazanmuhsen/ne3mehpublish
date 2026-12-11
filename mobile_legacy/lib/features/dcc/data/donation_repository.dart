import '../../ovam/data/models.dart' show PageResult;
import 'models.dart';

/// Module 2.6 endpoints (docs/contracts/dcc.md).
abstract interface class DonationRepository {
  /// FR-DHT-02/04: history by view, filtered and sorted (own donations; administrators: all).
  Future<PageResult<DonationSummary>> list({DonationView view = DonationView.active, HistoryFilters? filters, int page = 1});
  Future<Donation> get(String id);
  Future<PageResult<Message>> messages(String id, {int page = 1});
  Future<Message> post(String id, String body, {required String clientRequestId});
  Future<Arrangement> propose(String id, ArrangementValues values, {int? expectedVersion});
  Future<Arrangement> accept(String id, {required int expectedVersion});
  Future<Arrangement> reject(String id, {required int expectedVersion, String? reason});
  Future<HandoffContact> setContact(String id, {required String name, required String phone});
  Future<ReportRef> report(String id, ProblemType type, String description, {required String clientRequestId});
}
