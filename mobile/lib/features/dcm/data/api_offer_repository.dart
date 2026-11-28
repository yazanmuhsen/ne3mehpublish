import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/api/api_client.dart';
import '../../ovam/data/models.dart' show DownloadedFile, PageResult, PickedFile;
import 'models.dart';
import 'offer_repository.dart';

class ApiOfferRepository implements OfferRepository {
  ApiOfferRepository(this._api);

  final ApiClient _api;

  static Offer _offer(Map<String, dynamic> b) => Offer.fromJson(b['offer'] as Map<String, dynamic>);

  static OfferChange _change(Map<String, dynamic> b) => OfferChange(
    offer: _offer(b),
    cancelledProposals: b['cancelled_proposals_count'] as int? ?? 0,
    matchCancelled: b['match_cancelled'] as bool? ?? false,
  );

  @override
  Future<Offer> create(OfferInput input, {required String clientRequestId}) async =>
      _offer(await _api.postJson('/offers', {'client_request_id': clientRequestId, ...input.toJson()}));

  @override
  Future<PageResult<OfferListItem>> mine({OfferStatus? status, int page = 1}) async {
    final b = await _api.getJson('/offers/mine', query: {'status': status?.api, 'page': page});
    return PageResult(
      items: [for (final i in b['items'] as List) OfferListItem.fromJson(i as Map<String, dynamic>)],
      page: b['page'] as int,
      total: b['total'] as int,
    );
  }

  @override
  Future<Offer> get(String id) async => _offer(await _api.getJson('/offers/$id'));

  @override
  Future<OfferChange> update(String id, {required int expectedVersion, required OfferInput input}) async =>
      _change(await _api.patchJson('/offers/$id', {'expected_version': expectedVersion, ...input.toJson()}));

  @override
  Future<OfferChange> cancel(String id, {String? reason}) async {
    final r = reason?.trim();
    return _change(await _api.postJson('/offers/$id/cancel', {if (r != null && r.isNotEmpty) 'reason': r}));
  }

  @override
  Future<OfferPhoto> addPhoto(String id, PickedFile file) async {
    final b = await _api.sendMultipart(
      'POST',
      '/offers/$id/photos',
      FormData.fromMap({'file': MultipartFile.fromBytes(file.bytes, filename: file.name)}),
    );
    return OfferPhoto.fromJson(b['photo'] as Map<String, dynamic>);
  }

  @override
  Future<void> removePhoto(String id, String photoId) => _api.delete('/offers/$id/photos/$photoId');

  @override
  Future<DownloadedFile> photo(String url) async {
    const prefix = '/api/v1';
    final (bytes, type) = await _api.getBytes(url.startsWith(prefix) ? url.substring(prefix.length) : url);
    return DownloadedFile(bytes: Uint8List.fromList(bytes), contentType: type.split(';').first.trim());
  }

  @override
  Future<OfferHistory> history(String id) async => OfferHistory.fromJson(await _api.getJson('/offers/$id/history'));
}
