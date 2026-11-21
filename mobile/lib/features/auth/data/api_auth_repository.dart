import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/l10n/language.dart';
import '../../../core/storage/token_store.dart';
import 'auth_repository.dart';
import 'models.dart';

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(this._api, this._tokens);

  final ApiClient _api;
  final TokenStore _tokens;

  @override
  Future<Account> login(String email, String password) async {
    final body = await _api.postJson('/auth/login', {'email': email, 'password': password});
    await _tokens.write(body['token'] as String);
    return Account.fromJson(body['account'] as Map<String, dynamic>);
  }

  @override
  Future<Account?> restore() async {
    if (await _tokens.read() == null) return null;
    return me();
  }

  @override
  Future<Account> me() async => Account.fromJson(await _api.getJson('/me'));

  @override
  Future<void> logout() async {
    try {
      await _api.postEmpty('/auth/logout');
    } on ApiException {
      // The session may already be over on the server; logging out locally is what matters.
    } finally {
      await _tokens.clear();
    }
  }

  @override
  Future<void> forget() => _tokens.clear();

  @override
  Future<Account> setLanguage(AppLanguage language) async =>
      Account.fromJson(await _api.putJson('/me/language', {'language': language.name}));
}
