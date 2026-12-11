// Live integration check for module 2.1 (STEP 7): the app's ApiAuthRepository and ApiOvamRepository
// against a running backend with the development seed. Not part of `flutter test` (CI runs test/ only).
//
//   cd backend; uvicorn app.main:app            (database migrated and seeded)
//   cd mobile;  flutter test test_live --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1 \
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
import 'package:ne3meh/features/ovam/data/api_ovam_repository.dart';
import 'package:ne3meh/features/ovam/data/models.dart';

const _seedPassword = String.fromEnvironment('SEED_PASSWORD');

final _pdf = Uint8List.fromList('%PDF-1.4\n1 0 obj<<>>endobj\ntrailer<<>>\n%%EOF\n'.codeUnits);
final _png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, ...List.filled(64, 0)]);

/// One signed-in user: its own token store, client and repositories.
class _User {
  _User() {
    client = ApiClient(tokenStore: tokens, baseUrl: AppConfig.apiBaseUrl, onSessionEnded: ended.add);
    auth = ApiAuthRepository(client, tokens);
    ovam = ApiOvamRepository(client, tokens);
  }

  final tokens = MemoryTokenStore();
  final ended = <String>[];
  late final ApiClient client;
  late final ApiAuthRepository auth;
  late final ApiOvamRepository ovam;
}

Future<String> _code(Future<Object?> call) async {
  try {
    await call;
  } on ApiException catch (e) {
    return e.code;
  }
  return 'OK';
}

void main() {
  final stamp = DateTime.now().millisecondsSinceEpoch;
  final admin = _User();
  final receiver = _User();

  setUpAll(() async {
    expect(_seedPassword, isNotEmpty, reason: 'pass --dart-define=SEED_PASSWORD=…');
    await admin.auth.login('admin@ne3meh.test', _seedPassword);
    await receiver.auth.login('receiver@ne3meh.test', _seedPassword);
  });

  test('demo 1: register a Business → admin approves → login → profile, logo, change request', () async {
    final org = _User();
    final email = 'live-$stamp@shop.example';
    final registered = await org.ovam.register(RegistrationInput(
      category: Category.business, name: 'Live Shop $stamp', addressText: 'Amman', contactPersonName: 'Sara Khaled',
      email: email, phone: '+962791234567', password: 'Secret123', language: AppLanguage.en,
      registrationNumber: '123456', latitude: 31.95, longitude: 35.91, document: PickedFile(name: 'licence.pdf', bytes: _pdf),
    ));
    expect(registered.status, AccountStatus.pending);
    expect(registered.orgType, OrgType.donator);

    final queue = await admin.ovam.adminAccounts(status: AccountStatus.pending);
    expect(queue.items.map((i) => i.id), contains(registered.id));
    final detail = await admin.ovam.adminAccount(registered.id);
    expect(detail.documentAvailable, isTrue);
    expect(detail.history.single.event, 'REGISTERED');
    final doc = await admin.ovam.adminAccountDocument(registered.id);
    expect(doc.contentType, 'application/pdf');

    expect((await admin.ovam.adminAccountAction(registered.id, AdminAction.approve)).status, AccountStatus.approved);
    final again = await _code(admin.ovam.adminAccountAction(registered.id, AdminAction.reject, reason: 'late'));
    expect(again, 'INVALID_STATUS');

    final me = await org.auth.login(email, 'Secret123');
    expect(me.status, AccountStatus.approved);
    final updated = await org.ovam.updateProfile(ProfilePatch({'description': 'Family restaurant', 'phone': '٠٧٩١١١٢٢٣٣'}));
    expect(updated.description, 'Family restaurant');
    expect(updated.phone, '0791112233');
    expect(await _code(org.ovam.updateProfile(ProfilePatch({'name': 'Direct'}))), 'USE_CHANGE_REQUEST');

    final logoUrl = await org.ovam.uploadLogo(PickedFile(name: 'logo.png', bytes: _png));
    expect((await org.ovam.logo(logoUrl)).bytes, _png);
    final publicView = await receiver.ovam.organization(registered.id);
    expect(publicView.name, 'Live Shop $stamp');
    expect((await receiver.ovam.logo(publicView.logoUrl!)).bytes, _png); // another Approved org sees the logo

    final cr = await org.ovam.submitChangeRequest(requestedName: 'Live Foods $stamp');
    expect(cr.status, ChangeRequestStatus.pending);
    expect((await org.auth.me()).pendingChangeRequest, isNotNull);
    final pendingCrs = await admin.ovam.adminChangeRequests(status: ChangeRequestStatus.pending);
    expect(pendingCrs.items.map((c) => c.id), contains(cr.id));
    expect((await admin.ovam.adminChangeRequest(cr.id)).requestedName, 'Live Foods $stamp');
    expect((await admin.ovam.adminDecideChangeRequest(cr.id, approve: true)).status, ChangeRequestStatus.approved);
    expect((await org.auth.me()).name, 'Live Foods $stamp');

    // demo 3: suspension ends the open session; the next request lands on login with the reason.
    await admin.ovam.adminAccountAction(registered.id, AdminAction.suspend, reason: 'Complaint #14');
    expect(await _code(org.auth.me()), 'ACCOUNT_SUSPENDED');
    expect(org.ended, ['ACCOUNT_SUSPENDED']);
    expect(await _code(org.auth.login(email, 'Secret123')), 'ACCOUNT_SUSPENDED');
    expect(await _code(receiver.ovam.organization(registered.id)), 'NOT_FOUND');
    expect((await admin.ovam.adminAccountAction(registered.id, AdminAction.reactivate)).status, AccountStatus.approved);
    expect((await org.auth.login(email, 'Secret123')).status, AccountStatus.approved);
    await org.auth.logout();
    expect(await org.tokens.read(), isNull);
  });

  test('demo 2: register a Charity → reject with a reason → edit, new document, resubmit', () async {
    final org = _User();
    final registered = await org.ovam.register(RegistrationInput(
      category: Category.charity, name: 'Hope $stamp', addressText: 'Zarqa', contactPersonName: 'Ahmad Yousef',
      email: 'hope-$stamp@charity.example', phone: '0795551234', password: 'Secret123', language: AppLanguage.ar,
      registrationNumber: 'CH-1', latitude: 32.07, longitude: 36.08, document: PickedFile(name: 'l.pdf', bytes: _pdf),
    ));
    expect(await _code(admin.ovam.adminAccountAction(registered.id, AdminAction.reject, reason: '  ')), 'VALIDATION_ERROR');
    await admin.ovam.adminAccountAction(registered.id, AdminAction.reject, reason: 'Licence unreadable');
    final rejected = await org.auth.me();
    expect(rejected.status, AccountStatus.rejected);
    expect(rejected.lastDecision?.reason, 'Licence unreadable');

    final edited = await org.ovam.updateProfile(ProfilePatch({'category': 'SCHOOL', 'registration_number': 'EDU-1'}));
    expect(edited.orgType, OrgType.volunteerProvider);
    await org.ovam.uploadDocument(PickedFile(name: 'new.pdf', bytes: _pdf));
    expect((await org.ovam.resubmit()).status, AccountStatus.pending);
    final history = (await admin.ovam.adminAccount(registered.id)).history.map((h) => h.event).toList();
    expect(history, ['RESUBMITTED', 'REJECTED', 'REGISTERED']);
  });

  test('reset request, language and permissions through the app client', () async {
    final visitor = _User();
    await visitor.ovam.requestPasswordReset('nobody-$stamp@example.com'); // 202 either way
    expect(await _code(visitor.ovam.confirmPasswordReset('not-a-token', 'NewPass123')), 'INVALID_OR_EXPIRED_TOKEN');
    expect((await admin.auth.setLanguage(AppLanguage.ar)).language, AppLanguage.ar);
    await admin.auth.setLanguage(AppLanguage.en);
    expect(await _code(receiver.ovam.adminAccounts()), 'FORBIDDEN');
    expect(await _code(visitor.auth.login('receiver@ne3meh.test', 'Wrong-pass-1')), 'INVALID_CREDENTIALS');
  });
}
