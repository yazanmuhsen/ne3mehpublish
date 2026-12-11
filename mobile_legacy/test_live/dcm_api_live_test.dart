// Live integration check for module 2.2 (STEP 7): the app's ApiOfferRepository against a running
// backend with the development seed. Not part of `flutter test` (CI runs test/ only).
//
//   cd backend; uvicorn app.main:app
//   cd mobile;  flutter test test_live/dcm_api_live_test.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1 \
//                 --dart-define=SEED_PASSWORD=<the value of SEED_PASSWORD in backend/app/seed.py>
import 'package:flutter_test/flutter_test.dart';
import 'package:ne3meh/core/api/api_client.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/core/config.dart';
import 'package:ne3meh/core/storage/token_store.dart';
import 'package:ne3meh/features/auth/data/api_auth_repository.dart';
import 'package:ne3meh/features/dcm/data/api_offer_repository.dart';
import 'package:ne3meh/features/dcm/data/models.dart';
import 'package:ne3meh/features/dcm/data/offer_rules.dart';
import 'package:ne3meh/features/dcm/providers/dcm_providers.dart' show newClientRequestId;
import 'package:ne3meh/features/ovam/data/mock_backend.dart';
import 'package:ne3meh/features/ovam/data/models.dart' show PickedFile;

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
  test('demo: create with two windows → edit → history → photo → cancel; Receiver refused', () async {
    expect(_seedPassword, isNotEmpty, reason: 'pass --dart-define=SEED_PASSWORD=…');
    final tokens = MemoryTokenStore();
    final client = ApiClient(tokenStore: tokens, baseUrl: AppConfig.apiBaseUrl);
    await ApiAuthRepository(client, tokens).login('donator@ne3meh.test', _seedPassword);
    final offers = ApiOfferRepository(client);

    final today = ammanNow(DateTime.now().toUtc()).today;
    DateTime day(int n) => today.add(Duration(days: n));
    final input = OfferInput(
      itemName: 'Live rice meals', category: OfferCategory.cookedFood, quantity: '40', unit: OfferUnit.pieces,
      expiryDate: day(3), availabilityStart: day(0), availabilityEnd: day(2), notes: 'Boxes of 10',
      pickupAddress: '12 Rainbow St, Amman', pickupLatitude: 31.95, pickupLongitude: 35.92,
      handling: const OfferHandling(refrigerated: true),
      windows: [OfferWindow(date: day(1), start: '10:00', end: '12:00'), OfferWindow(date: day(2), start: '16:00', end: '18:30')],
    );
    final crid = newClientRequestId();
    final created = await offers.create(input, clientRequestId: crid);
    expect(created.status, OfferStatus.available);
    expect(created.quantity, '40.00');
    expect(created.windows, hasLength(2));
    expect(created.can(OfferAction.edit), isTrue);
    expect((await offers.create(input, clientRequestId: crid)).id, created.id); // GR-08 repeat

    final mine = await offers.mine(status: OfferStatus.available);
    expect(mine.items.map((o) => o.id), contains(created.id));

    final edited = await offers.update(created.id, expectedVersion: 1, input: input.withQuantity('35'));
    expect(edited.offer.version, 2);
    expect(edited.offer.quantity, '35.00');
    expect(await _code(offers.update(created.id, expectedVersion: 1, input: input.withQuantity('30'))), 'OFFER_CHANGED');

    final photo = await offers.addPhoto(created.id, PickedFile(name: 'p.png', bytes: MockBackend.samplePng));
    expect((await offers.photo(photo.url)).bytes, MockBackend.samplePng);
    await offers.removePhoto(created.id, photo.id);

    final history = await offers.history(created.id);
    expect(history.statusHistory.single.event, 'CREATED');
    expect(history.editHistory.last.changes.single.field, 'quantity');

    final cancelled = await offers.cancel(created.id, reason: 'Given away');
    expect(cancelled.offer.status, OfferStatus.cancelled);
    expect(cancelled.offer.allowedActions, isEmpty);
    expect(await _code(offers.cancel(created.id)), 'INVALID_STATUS');

    // A Receiver cannot use the Donator endpoints (GR-02 step 4).
    final rTokens = MemoryTokenStore();
    final rClient = ApiClient(tokenStore: rTokens, baseUrl: AppConfig.apiBaseUrl);
    await ApiAuthRepository(rClient, rTokens).login('receiver@ne3meh.test', _seedPassword);
    expect(await _code(ApiOfferRepository(rClient).create(input, clientRequestId: newClientRequestId())), 'FORBIDDEN');
  });
}

extension on OfferInput {
  OfferInput withQuantity(String q) => OfferInput(
    itemName: itemName, category: category, quantity: q, unit: unit, expiryDate: expiryDate, availabilityStart: availabilityStart,
    availabilityEnd: availabilityEnd, notes: notes, pickupAddress: pickupAddress, pickupLatitude: pickupLatitude,
    pickupLongitude: pickupLongitude, handling: handling, windows: windows,
  );
}
