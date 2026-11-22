import '../../../core/l10n/language.dart';
import '../../ovam/data/mock_backend.dart';
import 'auth_repository.dart';
import 'models.dart';

/// Auth against the in-memory [MockBackend] (same accounts and password as `python -m app.seed`).
class MockAuthRepository implements AuthRepository {
  MockAuthRepository([MockBackend? backend]) : backend = backend ?? MockBackend();

  static const password = MockBackend.password;

  final MockBackend backend;

  /// Lets tests change an account while "logged in" (e.g. an admin suspends it elsewhere).
  void setStatus(String email, AccountStatus status) => backend.setStatus(email, status);

  @override
  Future<Account> login(String email, String password) async {
    await backend.tick();
    return backend.login(email, password);
  }

  @override
  Future<Account?> restore() async => backend.currentId == null ? null : backend.me();

  @override
  Future<Account> me() async {
    await backend.tick();
    return backend.me();
  }

  @override
  Future<void> logout() async => backend.logout();

  @override
  Future<void> forget() async => backend.logout();

  @override
  Future<Account> setLanguage(AppLanguage language) async {
    backend.setLanguage(language);
    return backend.me();
  }
}
