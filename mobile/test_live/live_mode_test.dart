// Live mode only: run with  flutter test --dart-define=LIVE=true test_live
// The app's API files against a fake HTTP client.
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ne3meh/core/backend.dart';
import 'package:ne3meh/core/theme.dart';
import 'package:ne3meh/modules/accounts/accounts_api.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response json(Object body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json'});

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    Backend.base = 'http://server.test/api/v1';
    await Backend.setSession(null, null);
    appLocale.value = const Locale('en');
  });

  test('this run is the live build', () {
    expect(Backend.live, isTrue, reason: 'run with --dart-define=LIVE=true');
  });

  test('log in keeps the session and applies the saved language (FR-BIA-03)', () async {
    http.Request? sent;
    Backend.client = MockClient((r) async {
      sent = r;
      return json({
        'session': {'token': 'tok-9'},
        'account': {'id': 'a1', 'name': 'مطعم الياسمين', 'preferred_language': 'AR'},
      });
    });
    expect(await AccountsApi.login('  donator@ne3meh.test ', 'secret-1'), LoginResult.success);
    expect(sent!.url.path, '/api/v1/auth/login');
    expect(jsonDecode(sent!.body), {'email': 'donator@ne3meh.test', 'password': 'secret-1'});
    expect(Backend.token, 'tok-9');
    expect(Backend.myName, 'مطعم الياسمين');
    expect(appLocale.value.languageCode, 'ar');
    // NFR-SEC-07: the session token is kept in the device's secure storage, not in plain settings
    expect(await const FlutterSecureStorage().read(key: 'token'), 'tok-9');
    expect((await SharedPreferences.getInstance()).getString('token'), isNull);
  });

  for (final c in {
    'INVALID_CREDENTIALS': LoginResult.invalidCredentials,
    'ACCOUNT_LOCKED': LoginResult.locked,
    'ACCOUNT_SUSPENDED': LoginResult.suspended,
    'ACCOUNT_DEACTIVATED': LoginResult.suspended,
  }.entries) {
    test('log in answer ${c.key} is shown as ${c.value.name}', () async {
      Backend.client = MockClient((r) async => json({'error': {'code': c.key, 'message': 'x'}}, 401));
      expect(await AccountsApi.login('a@b.co', 'x'), c.value);
      expect(Backend.token, isNull);
    });
  }

  test('FR-OVAM-04: the reset link from the email sets a new password', () async {
    http.Request? sent;
    Backend.client = MockClient((r) async {
      sent = r;
      return http.Response('', 204);
    });
    await AccountsApi.confirmPasswordReset('  ne3meh://reset?token=AbC-123_x  ', 'new-pass-1');
    expect(sent!.url.path, '/api/v1/auth/password-reset/confirm');
    expect(jsonDecode(sent!.body), {'token': 'AbC-123_x', 'new_password': 'new-pass-1'});
    expect(AccountsApi.resetToken('AbC-123_x'), 'AbC-123_x', reason: 'the bare code also works');
    expect(AccountsApi.resetToken('https://x.test/r?lang=ar&token=a%2Bb#top'), 'a+b');
  });

  test('FR-OVAM-04: a used or expired reset link is refused with its own message', () async {
    Backend.client = MockClient((r) async => json({'error': {'code': 'INVALID_OR_EXPIRED_TOKEN', 'message': 'x'}}, 400));
    await expectLater(AccountsApi.confirmPasswordReset('old', 'new-pass-1'),
        throwsA(isA<ApiError>().having((e) => e.code, 'code', 'INVALID_OR_EXPIRED_TOKEN')));
  });

  test('a saved session is picked up when the app starts', () async {
    SharedPreferences.setMockInitialValues({'api_base': 'http://other.test/api/v1'});
    FlutterSecureStorage.setMockInitialValues({'token': 'tok-3'});
    Backend.client = MockClient((r) async {
      expect(r.url.toString(), 'http://other.test/api/v1/me');
      expect(r.headers['Authorization'], 'Bearer tok-3');
      return json({'account': {'id': 'a1', 'name': 'Amman Model School'}});
    });
    await Backend.restore();
    expect(Backend.myName, 'Amman Model School');
  });

  test('an expired saved session starts logged out', () async {
    FlutterSecureStorage.setMockInitialValues({'token': 'old'});
    Backend.client = MockClient((r) async => json({'error': {'code': 'UNAUTHENTICATED', 'message': 'x'}}, 401));
    await Backend.restore();
    expect(Backend.token, isNull);
    expect(Backend.me, isNull);
  });

  test('NFR-SEC-07: a token an older version left in plain settings is moved to secure storage', () async {
    SharedPreferences.setMockInitialValues({'token': 'tok-old'});
    FlutterSecureStorage.setMockInitialValues({});
    Backend.client = MockClient((r) async {
      expect(r.headers['Authorization'], 'Bearer tok-old');
      return json({'account': {'id': 'a1', 'name': 'Amman Model School'}});
    });
    await Backend.restore();
    expect(await const FlutterSecureStorage().read(key: 'token'), 'tok-old');
    expect((await SharedPreferences.getInstance()).getString('token'), isNull);
  });

  test('NFR-SEC-07: logging out removes the token from the device', () async {
    FlutterSecureStorage.setMockInitialValues({'token': 'tok-1'});
    await Backend.setSession(null, null);
    expect(await const FlutterSecureStorage().read(key: 'token'), isNull);
  });

  test('FR-BIA-03: the language is remembered on the device and applied when the app starts again', () async {
    SharedPreferences.setMockInitialValues({});
    await Backend.restore();
    appLocale.value = const Locale('ar'); // the user switches to Arabic on the welcome page
    await Future<void>.delayed(Duration.zero);
    expect((await SharedPreferences.getInstance()).getString('lang'), 'ar');

    appLocale.value = const Locale('en'); // a fresh start of the app begins in the default language…
    SharedPreferences.setMockInitialValues({'lang': 'ar'});
    await Backend.restore();
    expect(appLocale.value.languageCode, 'ar', reason: '…and picks up the remembered one');
    appLocale.value = const Locale('en');
  });
}
