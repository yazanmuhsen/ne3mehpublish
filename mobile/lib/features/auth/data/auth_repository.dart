import '../../../core/l10n/language.dart';
import 'models.dart';

/// Auth data source. Implemented by [ApiAuthRepository] (backend) and [MockAuthRepository].
/// Every failure is an ApiException carrying a spec error code.
abstract interface class AuthRepository {
  /// Logs in and keeps the session token. Pending/Rejected accounts log in too (status screen).
  Future<Account> login(String email, String password);

  /// The account of a kept session, or null when there is none.
  Future<Account?> restore();

  /// Re-reads the account (e.g. "Check again" on the status screen).
  Future<Account> me();

  /// Ends the session on the server (best effort) and forgets the token.
  Future<void> logout();

  /// Forgets the token locally only (the server already ended the session).
  Future<void> forget();

  /// FR-BIA-03: saves the language to the account.
  Future<Account> setLanguage(AppLanguage language);
}
