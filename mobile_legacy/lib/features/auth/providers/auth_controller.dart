import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/config.dart';
import '../../../core/l10n/language.dart';
import '../../../core/storage/token_store.dart';
import '../data/api_auth_repository.dart';
import '../data/auth_repository.dart';
import '../../ovam/data/mock_backend.dart';
import '../data/mock_auth_repository.dart';
import '../data/models.dart';

/// The in-memory backend behind every MockRepository (mock mode and widget tests).
final mockBackendProvider = Provider<MockBackend>((ref) => MockBackend());

/// One-line switch between the backend and mock data (CLAUDE.md §8).
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AppConfig.useMock
      ? MockAuthRepository(ref.watch(mockBackendProvider))
      : ApiAuthRepository(ref.watch(apiClientProvider), ref.watch(tokenStoreProvider)),
);

sealed class AuthState {
  const AuthState();
}

/// Starting up: looking for a kept session.
class AuthChecking extends AuthState {
  const AuthChecking();
}

/// The kept session could not be checked (e.g. no connection). The app shows an error + retry.
class AuthCheckFailed extends AuthState {
  const AuthCheckFailed(this.code);

  final String code;
}

/// Logged out. [reasonCode] explains why when the backend ended the session (AC-OVAM-38).
class SignedOut extends AuthState {
  const SignedOut({this.reasonCode});

  final String? reasonCode;
}

class SignedIn extends AuthState {
  const SignedIn(this.account);

  final Account account;
}

class AuthController extends Notifier<AuthState> {
  AuthRepository get _repo => ref.read(authRepositoryProvider);

  @override
  AuthState build() {
    final subscription = ref.watch(sessionEventsProvider).ended.listen(_onSessionEnded);
    ref.onDispose(subscription.cancel);
    Future.microtask(restore);
    return const AuthChecking();
  }

  Future<void> restore() async {
    state = const AuthChecking();
    try {
      final account = await _repo.restore();
      if (account == null) {
        state = const SignedOut();
      } else {
        await _applyAccountLanguage(account);
        state = SignedIn(account);
      }
    } on ApiException catch (e) {
      if (e.endsSession) {
        await _repo.forget();
        state = SignedOut(reasonCode: e.code);
      } else {
        state = AuthCheckFailed(e.code);
      }
    }
  }

  /// Throws [ApiException] for the login screen to show (INVALID_CREDENTIALS, ACCOUNT_SUSPENDED, …).
  Future<void> login(String email, String password) async {
    final account = await _repo.login(email.trim(), password);
    await _applyAccountLanguage(account);
    state = SignedIn(account);
  }

  /// Re-reads the account (status screen "Check again"). Throws [ApiException].
  Future<void> refresh() async {
    try {
      state = SignedIn(await _repo.me());
    } on ApiException catch (e) {
      if (e.endsSession) {
        await _repo.forget();
        state = SignedOut(reasonCode: e.code);
        return;
      }
      rethrow;
    }
  }

  /// After registration (BR-OVAM-05.7: the applicant is logged in) or an own-account change
  /// (profile edit, resubmit, change request), the router follows the new account.
  Future<void> signedIn(Account account, {bool applyLanguage = false}) async {
    if (applyLanguage) await _applyAccountLanguage(account);
    state = SignedIn(account);
  }

  Future<void> logout() async {
    await _repo.logout();
    state = const SignedOut();
  }

  /// FR-BIA-03: switch now (device), and save to the account when logged in.
  Future<void> changeLanguage(AppLanguage language) async {
    await ref.read(languageProvider.notifier).set(language);
    final current = state;
    if (current is SignedIn) {
      try {
        state = SignedIn(await _repo.setLanguage(language));
      } on ApiException {
        // The app already shows the new language; the account copy is retried on the next change.
      }
    }
  }

  /// FR-BIA-03 (FRS FR-BIA-03.2): the account's saved language is applied at login.
  Future<void> _applyAccountLanguage(Account account) =>
      ref.read(languageProvider.notifier).set(account.language);

  void _onSessionEnded(String code) {
    if (state is SignedIn) {
      unawaited(_repo.forget());
      state = SignedOut(reasonCode: code);
    }
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);
