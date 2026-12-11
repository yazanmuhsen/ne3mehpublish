import '../../auth/data/models.dart';
import 'mock_backend.dart';
import 'models.dart';
import 'ovam_repository.dart';

/// OVAM screens against the in-memory [MockBackend] (CLAUDE.md §8: one-line switch).
class MockOvamRepository implements OvamRepository {
  MockOvamRepository(this.backend);

  final MockBackend backend;

  Future<T> _run<T>(T Function() fn) async {
    await backend.tick();
    return fn();
  }

  @override
  Future<Account> register(RegistrationInput input) => _run(() => backend.register(input));

  @override
  Future<void> requestPasswordReset(String email) => _run(() => backend.requestPasswordReset(email));

  @override
  Future<void> confirmPasswordReset(String token, String newPassword) =>
      _run(() => backend.confirmPasswordReset(token, newPassword));

  @override
  Future<Account> updateProfile(ProfilePatch patch) => _run(() => backend.updateProfile(patch));

  @override
  Future<String> uploadLogo(PickedFile file) => _run(() => backend.uploadLogo(file));

  @override
  Future<DownloadedFile> logo(String logoUrl) => _run(() => backend.logo(logoUrl));

  @override
  Future<void> uploadDocument(PickedFile file) => _run(() => backend.uploadDocument(file));

  @override
  Future<Account> resubmit() => _run(backend.resubmit);

  @override
  Future<ChangeRequest> submitChangeRequest({String? requestedName, String? requestedRegistrationNumber, PickedFile? document}) =>
      _run(() => backend.submitChangeRequest(
            requestedName: requestedName,
            requestedRegistrationNumber: requestedRegistrationNumber,
            document: document,
          ));

  @override
  Future<void> cancelChangeRequest() => _run(backend.cancelChangeRequest);

  @override
  Future<PublicOrganization> organization(String id) => _run(() => backend.organization(id));

  @override
  Future<PageResult<AdminAccountItem>> adminAccounts({AccountStatus? status, int page = 1}) =>
      _run(() => backend.adminAccounts(status: status, page: page));

  @override
  Future<AdminAccountDetail> adminAccount(String id) => _run(() => backend.adminAccount(id));

  @override
  Future<DownloadedFile> adminAccountDocument(String id) => _run(() => backend.adminAccountDocument(id));

  @override
  Future<Account> adminAccountAction(String id, AdminAction action, {String? reason}) =>
      _run(() => backend.adminAccountAction(id, action, reason: reason));

  @override
  Future<PageResult<ChangeRequest>> adminChangeRequests({ChangeRequestStatus? status, int page = 1}) =>
      _run(() => backend.adminChangeRequests(status: status, page: page));

  @override
  Future<ChangeRequest> adminChangeRequest(String id) => _run(() => backend.adminChangeRequest(id));

  @override
  Future<DownloadedFile> adminChangeRequestDocument(String id) => _run(() => backend.adminChangeRequestDocument(id));

  @override
  Future<ChangeRequest> adminDecideChangeRequest(String id, {required bool approve, String? reason}) =>
      _run(() => backend.adminDecideChangeRequest(id, approve: approve, reason: reason));
}
