// The connection to the FastAPI backend (lib/core/backend.dart), against a
// fake HTTP client: what is sent, how answers and errors come back (GR-04).
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ne3meh/core/backend.dart';
import 'package:ne3meh/core/theme.dart';
import 'package:ne3meh/core/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response json(Object body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json'});

void main() {
  final seen = <http.Request>[];

  void serve(http.Response Function(http.Request r) answer) {
    seen.clear();
    Backend.client = MockClient((r) async {
      seen.add(r);
      return answer(r);
    });
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    Backend.base = 'http://server.test/api/v1';
    await Backend.setSession(null, null);
    Backend.onSessionEnded = null;
  });

  test('a call goes to /api/v1 with the session token, JSON body and query', () async {
    await Backend.setSession('tok-1', {'id': 'a1'});
    serve((r) => json({'ok': true}));
    final out = await Backend.call('POST', '/offers', body: {'item_name': 'خبز'}, query: {'page': '2', 'q': null});
    expect(out, {'ok': true});
    expect(seen.single.url.toString(), 'http://server.test/api/v1/offers?page=2');
    expect(seen.single.headers['Authorization'], 'Bearer tok-1');
    expect(seen.single.headers['Content-Type'], contains('application/json'));
    expect(jsonDecode(utf8.decode(seen.single.bodyBytes)), {'item_name': 'خبز'});
  });

  test('GR-04 error answers become ApiError with code and field codes', () async {
    serve((r) => json({
          'error': {
            'code': 'VALIDATION_ERROR',
            'message': 'x',
            'fields': [
              {'field': 'quantity', 'code': 'OUT_OF_RANGE'}
            ]
          }
        }, 400));
    await expectLater(
      Backend.call('POST', '/offers', body: {}),
      throwsA(isA<ApiError>()
          .having((e) => e.status, 'status', 400)
          .having((e) => e.code, 'code', 'VALIDATION_ERROR')
          .having((e) => e.fieldCode('quantity'), 'quantity', 'OUT_OF_RANGE')
          .having((e) => e.fieldCode('unit'), 'unit', isNull)),
    );
  });

  test('an answer that is not the error format is still an ApiError', () async {
    serve((r) => http.Response('<html>bad gateway</html>', 502));
    await expectLater(Backend.call('GET', '/me'), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'SERVER_ERROR')));
  });

  test('no connection gives NETWORK_ERROR', () async {
    Backend.client = MockClient((r) async => throw http.ClientException('offline'));
    await expectLater(Backend.call('GET', '/me'), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'NETWORK_ERROR')));
  });

  test('401 with a session ends the session and tells the app', () async {
    await Backend.setSession('old', {'id': 'a1'});
    var ended = 0;
    Backend.onSessionEnded = () => ended++;
    serve((r) => json({'error': {'code': 'UNAUTHENTICATED', 'message': 'x'}}, 401));
    await expectLater(Backend.call('GET', '/offers'), throwsA(isA<ApiError>()));
    expect(Backend.token, isNull);
    expect(Backend.me, isNull);
    expect(ended, 1);
  });

  test('a suspended account is signed out (GR-01)', () async {
    await Backend.setSession('old', {'id': 'a1'});
    var ended = 0;
    Backend.onSessionEnded = () => ended++;
    serve((r) => json({'error': {'code': 'ACCOUNT_SUSPENDED', 'message': 'x'}}, 403));
    await expectLater(Backend.call('GET', '/offers'), throwsA(isA<ApiError>()));
    expect(Backend.token, isNull);
    expect(ended, 1);
  });

  test('a wrong password (401 without a session) does not end anything', () async {
    var ended = 0;
    Backend.onSessionEnded = () => ended++;
    serve((r) => json({'error': {'code': 'INVALID_CREDENTIALS', 'message': 'x'}}, 401));
    await expectLater(Backend.call('POST', '/auth/login', body: {}), throwsA(isA<ApiError>()));
    expect(ended, 0);
  });

  test('open screens are told to load again after a change, not after a read', () async {
    serve((r) => json({}));
    final before = Backend.changes.value;
    await Backend.call('GET', '/offers');
    expect(Backend.changes.value, before);
    await Backend.call('POST', '/offers', body: {});
    expect(Backend.changes.value, before + 1);
  });

  test('allPages reads 20 per page until the total is reached (GR-13)', () async {
    serve((r) {
      final page = int.parse(r.url.queryParameters['page']!);
      final n = page < 3 ? 20 : 5;
      return json({
        'items': [for (var i = 0; i < n; i++) {'id': 'p$page-$i'}],
        'total': 45,
      });
    });
    final all = await allPages('/notifications', query: {'unread': 'true'});
    expect(all, hasLength(45));
    expect(seen.map((r) => r.url.queryParameters['page']), ['1', '2', '3']);
    expect(seen.every((r) => r.url.queryParameters['unread'] == 'true'), isTrue);
  });

  test('allPages stops at maxPages', () async {
    serve((r) => json({
          'items': [for (var i = 0; i < 20; i++) {'id': '$i'}],
          'total': 1000,
        }));
    expect(await allPages('/offers', maxPages: 2), hasLength(40));
    expect(seen, hasLength(2));
  });

  test('a file upload is sent as multipart with the other fields', () async {
    http.BaseRequest? got;
    Backend.client = _Capture((r) => got = r);
    await Backend.upload('POST', '/auth/register',
        fields: {'name': 'مخبز'}, fileField: 'document', bytes: [1, 2, 3], filename: 'licence.pdf');
    final m = got as http.MultipartRequest;
    expect(m.fields['name'], 'مخبز');
    expect(m.files.single.field, 'document');
    expect(m.files.single.filename, 'licence.pdf');
    expect(m.files.single.length, 3);
  });

  testWidgets('error codes are shown as a message in the app language', (t) async {
    late BuildContext ctx;
    for (final lang in ['en', 'ar']) {
      await t.pumpWidget(Localizations(
        locale: Locale(lang),
        delegates: const [DefaultWidgetsLocalizations.delegate],
        child: Builder(builder: (c) {
          ctx = c;
          return const SizedBox();
        }),
      ));
      final wrong = errorText(ctx, ApiError(401, 'INVALID_CREDENTIALS'));
      final unknown = errorText(ctx, ApiError(500, 'SOMETHING_NEW'));
      expect(wrong, lang == 'ar' ? 'البريد الإلكتروني أو كلمة المرور غير صحيحة.' : 'Email or password is incorrect.');
      expect(unknown, isNotEmpty);
      expect(unknown, isNot(contains('SOMETHING_NEW')));
    }
  });

  test('BR-BIA-01: Eastern Arabic digits are read as 0-9', () {
    expect(normalizeDigits('٠١٢٣٤٥٦٧٨٩'), '0123456789');
    expect(normalizeDigits('١٢.٥'), '12.5');
    expect(normalizeDigits('25'), '25');
  });

  test('mixed Arabic and English text keeps its own direction', () {
    expect(dirOf('مرحباً، الوجبات جاهزة.'), TextDirection.rtl);
    expect(dirOf('We will be ready at 10:30.'), TextDirection.ltr);
    expect(iso('مطعم'), '\u2068مطعم\u2069');
    expect(ltr('+962791234567'), '\u2066+962791234567\u2069');
  });
}

class _Capture extends http.BaseClient {
  final void Function(http.BaseRequest) onSend;
  _Capture(this.onSend);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    onSend(request);
    return http.StreamedResponse(Stream.value(utf8.encode('{}')), 200);
  }
}
