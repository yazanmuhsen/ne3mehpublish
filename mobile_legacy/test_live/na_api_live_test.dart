// Live integration check for module 2.8 (STEP 7): the app's ApiNotificationRepository against a
// running backend + worker with the development seed. Not part of `flutter test` (CI runs test/ only).
//
//   cd backend; uvicorn app.main:app      and      python -m app.worker
//   cd mobile;  flutter test test_live/na_api_live_test.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1 \
//                 --dart-define=SEED_PASSWORD=<the value of SEED_PASSWORD in backend/app/seed.py>
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ne3meh/core/api/api_client.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/core/config.dart';
import 'package:ne3meh/core/l10n/language.dart';
import 'package:ne3meh/core/storage/token_store.dart';
import 'package:ne3meh/features/auth/data/api_auth_repository.dart';
import 'package:ne3meh/features/auth/data/models.dart';
import 'package:ne3meh/features/na/data/api_notification_repository.dart';
import 'package:ne3meh/features/na/data/models.dart';
import 'package:ne3meh/features/ovam/data/api_ovam_repository.dart';
import 'package:ne3meh/features/ovam/data/models.dart';

const _seedPassword = String.fromEnvironment('SEED_PASSWORD');
final _pdf = Uint8List.fromList('%PDF-1.4\n1 0 obj<<>>endobj\ntrailer<<>>\n%%EOF\n'.codeUnits);

class _User {
  _User() {
    client = ApiClient(tokenStore: tokens, baseUrl: AppConfig.apiBaseUrl);
    auth = ApiAuthRepository(client, tokens);
    ovam = ApiOvamRepository(client, tokens);
    na = ApiNotificationRepository(client);
  }

  final tokens = MemoryTokenStore();
  late final ApiClient client;
  late final ApiAuthRepository auth;
  late final ApiOvamRepository ovam;
  late final ApiNotificationRepository na;
}

void main() {
  final stamp = DateTime.now().millisecondsSinceEpoch;

  test('demo: admin approves an org → the org has the notification; mark all read clears the count', () async {
    expect(_seedPassword, isNotEmpty, reason: 'pass --dart-define=SEED_PASSWORD=…');
    final admin = _User();
    await admin.auth.login('admin@ne3meh.test', _seedPassword);

    final org = _User();
    final registered = await org.ovam.register(RegistrationInput(
      category: Category.business, name: 'Live Bakery $stamp', addressText: 'Amman', contactPersonName: 'Sara',
      email: 'bakery-$stamp@shop.example', phone: '+962791234567', password: 'Secret123', language: AppLanguage.ar,
      registrationNumber: '555777', latitude: 31.95, longitude: 35.91, document: PickedFile(name: 'l.pdf', bytes: _pdf),
    ));
    await org.na.registerDevice('live-phone-token-$stamp', DevicePlatform.android);
    expect((await org.na.list()).unreadCount, 0);

    await admin.ovam.adminAccountAction(registered.id, AdminAction.approve);

    final page = await org.na.list();
    expect(page.unreadCount, 1);
    final n = page.items.single;
    expect(n.eventCode, 'ACCOUNT_APPROVED');
    expect(n.targetType, 'ACCOUNT');
    expect(n.targetId, registered.id);
    expect(n.read, isFalse);

    // Another account cannot mark it (GR-02: 404).
    try {
      await admin.na.markRead(n.id);
      fail('another account marked it read');
    } on ApiException catch (e) {
      expect(e.code, 'NOT_FOUND');
    }

    await org.na.markRead(n.id);
    expect((await org.na.list(unreadOnly: true)).items, isEmpty);
    await org.na.markAllRead();
    expect((await org.na.list()).unreadCount, 0);
    await org.auth.logout(); // removes this session's device token (Q-15)
  });
}
