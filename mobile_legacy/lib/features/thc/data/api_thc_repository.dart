import '../../../core/api/api_client.dart';
import '../../dcc/data/models.dart';
import '../../ovam/data/models.dart' show PageResult;
import 'thc_repository.dart';

class ApiThcRepository implements ThcRepository {
  ApiThcRepository(this._api);

  final ApiClient _api;

  static Donation _d(Map<String, dynamic> b) => Donation.fromJson(b['donation'] as Map<String, dynamic>);

  @override
  Future<Donation> confirm(String id, ConfirmationAnswer answer, {String? receivedQuantity, String? note, String? reason}) async {
    String? clean(String? s) => (s ?? '').trim().isEmpty ? null : s!.trim();
    return _d(await _api.postJson('/donations/$id/confirmations', {
      'answer': answer.api,
      if (receivedQuantity != null) 'received_quantity': receivedQuantity.trim(),
      if (clean(note) != null) 'note': clean(note),
      if (clean(reason) != null) 'reason': clean(reason),
    }));
  }

  Future<Donation> _admin(String id, String action, String reason) async =>
      _d(await _api.postJson('/admin/donations/$id/$action', {'reason': reason.trim()}));

  @override
  Future<Donation> moveUnderReview(String id, String reason) => _admin(id, 'under-review', reason);

  @override
  Future<Donation> extend(String id, String reason) => _admin(id, 'extend', reason);

  @override
  Future<Donation> complete(String id, String reason) => _admin(id, 'complete', reason);

  @override
  Future<Donation> cancel(String id, String reason) => _admin(id, 'cancel', reason);

  @override
  Future<PageResult<DonationSummary>> underReview({int page = 1}) async {
    final b = await _api.getJson('/donations', query: {'under_review': true, 'page': page});
    return PageResult(items: [for (final i in b['items'] as List) DonationSummary.fromJson(i as Map<String, dynamic>)],
        page: b['page'] as int, total: b['total'] as int);
  }
}
