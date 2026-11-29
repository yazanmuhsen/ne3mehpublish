// Live integration check for module 2.4 (STEP 7): the app's ApiRequestRepository against a running
// backend with the development seed. Not part of `flutter test` (CI runs test/ only).
//
//   cd backend; uvicorn app.main:app
//   cd mobile;  flutter test test_live/cnm_api_live_test.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1 \
//                 --dart-define=SEED_PASSWORD=<the value of SEED_PASSWORD in backend/app/seed.py>
import 'package:flutter_test/flutter_test.dart';
import 'package:ne3meh/core/api/api_client.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/core/config.dart';
import 'package:ne3meh/core/storage/token_store.dart';
import 'package:ne3meh/features/auth/data/api_auth_repository.dart';
import 'package:ne3meh/features/cnm/data/api_request_repository.dart';
import 'package:ne3meh/features/cnm/data/models.dart';
import 'package:ne3meh/features/dcm/data/models.dart';
import 'package:ne3meh/features/dcm/data/offer_rules.dart';
import 'package:ne3meh/features/dcm/providers/dcm_providers.dart' show newClientRequestId;

const _seedPassword = String.fromEnvironment('SEED_PASSWORD');

Future<String> _code(Future<Object?> call) async {
  try {
    await call;
  } on ApiException catch (e) {
    return e.code;
  }
  return 'OK';
}

void main() {
  test('demo: High-urgency request → edit → history; another closed with a reason; Donator refused', () async {
    expect(_seedPassword, isNotEmpty, reason: 'pass --dart-define=SEED_PASSWORD=…');
    final tokens = MemoryTokenStore();
    final client = ApiClient(tokenStore: tokens, baseUrl: AppConfig.apiBaseUrl);
    await ApiAuthRepository(client, tokens).login('receiver@ne3meh.test', _seedPassword);
    final requests = ApiRequestRepository(client);

    final today = ammanNow(DateTime.now().toUtc()).today;
    DateTime day(int n) => today.add(Duration(days: n));
    RequestInput input({String quantity = '8', Urgency urgency = Urgency.high, DateTime? neededBy}) => RequestInput(
      itemName: 'Live rice', category: OfferCategory.packagedFood, quantity: quantity, unit: OfferUnit.kg, urgency: urgency,
      neededBy: neededBy ?? day(5), openUntil: day(3), notes: 'For 40 families', address: 'University St 45, Amman',
      latitude: 32.01, longitude: 35.87, handling: const HandlingRequired(sealedPackaging: true),
      windows: [OfferWindow(date: day(1), start: '10:00', end: '12:00')],
    );

    // A High-urgency request without needed-by is refused on the field (FR-CNM-06).
    final missing = RequestInput(category: OfferCategory.packagedFood, quantity: '8', unit: OfferUnit.kg, urgency: Urgency.high,
        openUntil: day(3), address: 'Amman', latitude: 32.0, longitude: 35.9, windows: [OfferWindow(date: day(1), start: '10:00', end: '11:00')]);
    try {
      await requests.create(missing, clientRequestId: newClientRequestId());
      fail('expected VALIDATION_ERROR');
    } on ApiException catch (e) {
      expect(e.code, 'VALIDATION_ERROR');
      expect(e.fields.map((f) => '${f.field}:${f.code}'), contains('needed_by:FIELD_REQUIRED'));
    }

    final crid = newClientRequestId();
    final created = await requests.create(input(), clientRequestId: crid);
    expect(created.status, RequestStatus.open);
    expect(created.urgency, Urgency.high);
    expect((created.quantity, created.matched, created.remaining), ('8.00', '0.00', '8.00'));
    expect(created.handling.sealedPackaging, isTrue);
    expect(created.can(RequestAction.edit), isTrue);
    expect((await requests.create(input(), clientRequestId: crid)).id, created.id); // GR-08 repeat

    final mine = await requests.mine(status: RequestStatus.open);
    expect(mine.items.map((r) => r.id), contains(created.id));

    final edited = await requests.update(created.id, expectedVersion: 1, input: input(quantity: '10'));
    expect(edited.request.version, 2);
    expect(edited.request.remaining, '10.00');
    expect(await _code(requests.update(created.id, expectedVersion: 1, input: input(quantity: '12'))), 'REQUEST_CHANGED');

    final history = await requests.history(created.id);
    expect(history.statusHistory.single.event, 'CREATED');
    expect(history.editHistory.single.changes.single.field, 'quantity');

    final other = await requests.create(input(urgency: Urgency.low), clientRequestId: newClientRequestId());
    final closed = await requests.close(other.id, reason: 'Covered by another donor');
    expect(closed.request.status, RequestStatus.closed);
    expect(closed.request.allowedActions, isEmpty);
    expect(await _code(requests.close(other.id)), 'INVALID_STATUS');
    expect((await requests.history(other.id)).statusHistory.first.reason, 'Covered by another donor');

    // A Donator cannot use the Receiver endpoints (GR-02 step 4), nor read the request.
    final dTokens = MemoryTokenStore();
    final dClient = ApiClient(tokenStore: dTokens, baseUrl: AppConfig.apiBaseUrl);
    await ApiAuthRepository(dClient, dTokens).login('donator@ne3meh.test', _seedPassword);
    final asDonor = ApiRequestRepository(dClient);
    expect(await _code(asDonor.create(input(), clientRequestId: newClientRequestId())), 'FORBIDDEN');
    expect(await _code(asDonor.get(created.id)), 'FORBIDDEN');
  });
}
