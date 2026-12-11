import '../../../core/api/api_client.dart';
import '../../../core/l10n/language.dart';
import '../../../core/storage/token_store.dart';
import 'auth_repository.dart';
import 'models.dart';

/// Auth endpoints of docs/contracts/ovam.md (2, 3, 6 and PUT /me/language).
class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(this._api, this._tokens);

  final ApiClient _api;
  final TokenStore _tokens;

  @override
  Future<Account> login(String email, String password) async {
    final body = await _api.postJson('/auth/login', {'email': email.trim().toLowerCase(), 'password': password});
    await _tokens.write((body['session'] as Map<String, dynamic>)['token'] as String);
    return Account.fromJson(body['account'] as Map<String, dynamic>);
  }

  @override
  Future<Account?> restore() async {
    if (await _tokens.read() == null) return null;
    return me();
  }

  @override
  Future<Account> me() async {
    final body = await _api.getJson('/me');
    return Account.fromJson(body['account'] as Map<String, dynamic>);
  }

  @override
  Future<void> logout() async {
    try {
      await _api.postEmpty('/auth/logout');
    } catch (_) {
      // The token is cleared even if the call fails (S6: "clear token even if the call fails").
    } finally {
      await _tokens.clear();
    }
  }

  @override
  Future<void> forget() => _tokens.clear();

  @override
  Future<Account> setLanguage(AppLanguage language) async {
    await _api.putJson('/me/language', {'preferred_language': language.apiCode});
    return me();
  }
}
