import '../../auth/data/models.dart';
import 'models.dart';

/// Module 2.1 data source (docs/contracts/ovam.md). Login, logout, GET /me and language stay in
/// AuthRepository. Every failure is an ApiException with a spec code (and field codes).
abstract interface class OvamRepository {
  // ---- visitor (public) ----

  /// Endpoint 1. Logs the new account in (BR-OVAM-05.7); the session is kept by the repository.
  Future<Account> register(RegistrationInput input);

  /// Endpoint 4. Always succeeds for a well-formed email (same answer whether it exists).
  Future<void> requestPasswordReset(String email);

  /// Endpoint 5.
  Future<void> confirmPasswordReset(String token, String newPassword);

  // ---- own account ----

  /// Endpoint 7.
  Future<Account> updateProfile(ProfilePatch patch);

  /// Endpoint 8. Returns the new logo URL.
  Future<String> uploadLogo(PickedFile file);

  /// The logo behind an account's `logo_url` (authenticated endpoint; the owner, an administrator,
  /// or an Approved account viewing an Approved organization).
  Future<DownloadedFile> logo(String logoUrl);

  /// Endpoint 9 (Rejected only).
  Future<void> uploadDocument(PickedFile file);

  /// Endpoint 10.
  Future<Account> resubmit();

  /// Endpoint 20.
  Future<ChangeRequest> submitChangeRequest({String? requestedName, String? requestedRegistrationNumber, PickedFile? document});

  /// Endpoint 21.
  Future<void> cancelChangeRequest();

  /// Endpoint 11.
  Future<PublicOrganization> organization(String id);

  // ---- administrator ----

  /// Endpoint 12 (status null = all; PENDING oldest first).
  Future<PageResult<AdminAccountItem>> adminAccounts({AccountStatus? status, int page = 1});

  /// Endpoint 13.
  Future<AdminAccountDetail> adminAccount(String id);

  /// Endpoint 14.
  Future<DownloadedFile> adminAccountDocument(String id);

  /// Endpoints 15–19. [reason] is required for reject, suspend, deactivate; optional for reactivate.
  Future<Account> adminAccountAction(String id, AdminAction action, {String? reason});

  /// Endpoint 22.
  Future<PageResult<ChangeRequest>> adminChangeRequests({ChangeRequestStatus? status, int page = 1});

  /// Endpoint 23.
  Future<ChangeRequest> adminChangeRequest(String id);

  /// Endpoint 24.
  Future<DownloadedFile> adminChangeRequestDocument(String id);

  /// Endpoints 25–26. [reason] required to reject.
  Future<ChangeRequest> adminDecideChangeRequest(String id, {required bool approve, String? reason});
}
