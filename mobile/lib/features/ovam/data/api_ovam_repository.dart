import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/api/api_client.dart';
import '../../../core/storage/token_store.dart';
import '../../auth/data/models.dart';
import 'models.dart';
import 'ovam_repository.dart';

/// Module 2.1 endpoints of docs/contracts/ovam.md.
class ApiOvamRepository implements OvamRepository {
  ApiOvamRepository(this._api, this._tokens);

  final ApiClient _api;
  final TokenStore _tokens;

  static MultipartFile _file(PickedFile f) => MultipartFile.fromBytes(f.bytes, filename: f.name);

  static Account _account(Map<String, dynamic> body) => Account.fromJson(body['account'] as Map<String, dynamic>);

  static PageResult<T> _page<T>(Map<String, dynamic> body, T Function(Map<String, dynamic>) item) => PageResult(
    items: [for (final i in body['items'] as List) item(i as Map<String, dynamic>)],
    page: body['page'] as int,
    total: body['total'] as int,
    pageSize: body['page_size'] as int? ?? 20,
  );

  Future<DownloadedFile> _download(String path) async {
    final (bytes, type) = await _api.getBytes(path);
    return DownloadedFile(bytes: Uint8List.fromList(bytes), contentType: type.split(';').first.trim());
  }

  @override
  Future<Account> register(RegistrationInput i) async {
    final form = FormData.fromMap({
      'category': i.category.api,
      'name': i.name.trim(),
      'address_text': i.addressText.trim(),
      'contact_person_name': i.contactPersonName.trim(),
      'email': i.email.trim().toLowerCase(),
      'phone': i.phone.trim(),
      'password': i.password,
      'preferred_language': i.language.apiCode,
      if (i.category.needsRegistration && i.registrationNumber != null) 'registration_number': i.registrationNumber!.trim(),
      if (i.latitude != null && i.longitude != null) ...{'latitude': '${i.latitude}', 'longitude': '${i.longitude}'},
      if (i.category.isIndependent && i.participantCount != null) 'participant_count': '${i.participantCount}',
      if (i.category.needsRegistration && i.document != null) 'document': _file(i.document!),
    });
    final body = await _api.sendMultipart('POST', '/auth/register', form);
    await _tokens.write((body['session'] as Map<String, dynamic>)['token'] as String);
    return _account(body);
  }

  @override
  Future<void> requestPasswordReset(String email) => _api.postJson('/auth/password-reset/request', {'email': email.trim().toLowerCase()});

  @override
  Future<void> confirmPasswordReset(String token, String newPassword) =>
      _api.postJson('/auth/password-reset/confirm', {'token': token.trim(), 'new_password': newPassword});

  @override
  Future<Account> updateProfile(ProfilePatch patch) async => _account(await _api.patchJson('/me', patch.fields));

  @override
  Future<String> uploadLogo(PickedFile file) async {
    final body = await _api.sendMultipart('PUT', '/me/logo', FormData.fromMap({'file': _file(file)}));
    return body['logo_url'] as String;
  }

  @override
  Future<DownloadedFile> logo(String logoUrl) {
    // The backend returns the full path (`/api/v1/organizations/{id}/logo`); the client's base URL ends in /api/v1.
    const prefix = '/api/v1';
    return _download(logoUrl.startsWith(prefix) ? logoUrl.substring(prefix.length) : logoUrl);
  }

  @override
  Future<void> uploadDocument(PickedFile file) => _api.sendMultipart('PUT', '/me/document', FormData.fromMap({'file': _file(file)}));

  @override
  Future<Account> resubmit() async => _account(await _api.postJson('/me/resubmit'));

  @override
  Future<ChangeRequest> submitChangeRequest({String? requestedName, String? requestedRegistrationNumber, PickedFile? document}) async {
    final form = FormData.fromMap({
      if ((requestedName ?? '').trim().isNotEmpty) 'requested_name': requestedName!.trim(),
      if ((requestedRegistrationNumber ?? '').trim().isNotEmpty) 'requested_registration_number': requestedRegistrationNumber!.trim(),
      if (document != null) 'document': _file(document),
    });
    final body = await _api.sendMultipart('POST', '/me/change-requests', form);
    return ChangeRequest.fromJson(body['change_request'] as Map<String, dynamic>);
  }

  @override
  Future<void> cancelChangeRequest() => _api.delete('/me/change-requests/current');

  @override
  Future<PublicOrganization> organization(String id) async =>
      PublicOrganization.fromJson((await _api.getJson('/organizations/$id'))['organization'] as Map<String, dynamic>);

  @override
  Future<PageResult<AdminAccountItem>> adminAccounts({AccountStatus? status, int page = 1}) async =>
      _page(await _api.getJson('/admin/accounts', query: {'status': status?.api, 'page': page}), AdminAccountItem.fromJson);

  @override
  Future<AdminAccountDetail> adminAccount(String id) async {
    final body = await _api.getJson('/admin/accounts/$id');
    return AdminAccountDetail(
      account: _account(body),
      history: [for (final h in body['status_history'] as List) StatusHistoryEntry.fromJson(h as Map<String, dynamic>)],
      documentAvailable: body['document_available'] as bool? ?? false,
      activeTags: [for (final t in body['active_tags'] as List? ?? const []) TagRef.fromJson(t)],
    );
  }

  @override
  Future<DownloadedFile> adminAccountDocument(String id) => _download('/admin/accounts/$id/document');

  @override
  Future<Account> adminAccountAction(String id, AdminAction action, {String? reason}) async {
    final trimmed = reason?.trim();
    final body = action == AdminAction.approve
        ? null
        : {if (trimmed != null && trimmed.isNotEmpty) 'reason': trimmed};
    return _account(await _api.postJson('/admin/accounts/$id/${action.name}', body));
  }

  @override
  Future<PageResult<ChangeRequest>> adminChangeRequests({ChangeRequestStatus? status, int page = 1}) async =>
      _page(await _api.getJson('/admin/change-requests', query: {'status': status?.api, 'page': page}), ChangeRequest.fromJson);

  @override
  Future<ChangeRequest> adminChangeRequest(String id) async =>
      ChangeRequest.fromJson((await _api.getJson('/admin/change-requests/$id'))['change_request'] as Map<String, dynamic>);

  @override
  Future<DownloadedFile> adminChangeRequestDocument(String id) => _download('/admin/change-requests/$id/document');

  @override
  Future<ChangeRequest> adminDecideChangeRequest(String id, {required bool approve, String? reason}) async {
    final body = await _api.postJson(
      '/admin/change-requests/$id/${approve ? 'approve' : 'reject'}',
      approve ? null : {'reason': reason?.trim()},
    );
    return ChangeRequest.fromJson(body['change_request'] as Map<String, dynamic>);
  }
}
