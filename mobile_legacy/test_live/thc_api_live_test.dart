// Live integration check for module 2.7 (STEP 7): ApiThcRepository against a running backend with the
// development seed AND the worker (2.5 matching creates the donations). Not part of `flutter test`.
//
//   cd backend; uvicorn app.main:app          (and in another terminal)   cd backend; python -m app.worker
//   cd mobile;  flutter test test_live/thc_api_live_test.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1 \
//                 --dart-define=SEED_PASSWORD=<the value of SEED_PASSWORD in backend/app/seed.py>
import 'package:flutter_test/flutter_test.dart';
import 'package:ne3meh/core/api/api_client.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/core/config.dart';
import 'package:ne3meh/core/storage/token_store.dart';
import 'package:ne3meh/features/aidm/data/api_match_repository.dart';
import 'package:ne3meh/features/auth/data/api_auth_repository.dart';
import 'package:ne3meh/features/cnm/data/api_request_repository.dart';
import 'package:ne3meh/features/cnm/data/models.dart';
import 'package:ne3meh/features/dcc/data/api_donation_repository.dart';
import 'package:ne3meh/features/dcc/data/models.dart';
import 'package:ne3meh/features/dcm/data/api_offer_repository.dart';
import 'package:ne3meh/features/dcm/data/models.dart';
import 'package:ne3meh/features/dcm/data/offer_rules.dart';
import 'package:ne3meh/features/dcm/providers/dcm_providers.dart' show newClientRequestId;
import 'package:ne3meh/features/thc/data/api_thc_repository.dart';

const _seedPassword = String.fromEnvironment('SEED_PASSWORD');

Future<String> _code(Future<Object?> call) async {
  try {
    await call;
  } on ApiException catch (e) {
    return e.code;
  }
  return 'OK';
}

Future<ApiClient> _login(String email) async {
  final tokens = MemoryTokenStore();
  final client = ApiClient(tokenStore: tokens, baseUrl: AppConfig.apiBaseUrl);
  await ApiAuthRepository(client, tokens).login(email, _seedPassword);
  return client;
}

void main() {
  test('demo: Handed over → Received 9/10 with a note → Completed; Did not happen → Under Review → admin cancels → quantity released',
      () async {
    expect(_seedPassword, isNotEmpty, reason: 'pass --dart-define=SEED_PASSWORD=…');
    final donorClient = await _login('donator@ne3meh.test');
    final charityClient = await _login('receiver@ne3meh.test');
    final adminClient = await _login('admin@ne3meh.test');
    final today = ammanNow(DateTime.now().toUtc()).today;
    DateTime day(int n) => today.add(Duration(days: n));
    final window = [OfferWindow(date: day(1), start: '10:00', end: '12:00')];
    final tag = DateTime.now().millisecondsSinceEpoch;
    final requests = ApiRequestRepository(charityClient);
    final offers = ApiOfferRepository(donorClient);
    final donorMatches = ApiMatchRepository(donorClient);
    final donorDonations = ApiDonationRepository(donorClient);
    final charityDonations = ApiDonationRepository(charityClient);
    final donorThc = ApiThcRepository(donorClient);
    final charityThc = ApiThcRepository(charityClient);

    /// A confirmed donation of 10 boxes with an agreed arrangement tomorrow 10:30 (through 2.4/2.2/2.5/2.6).
    Future<(String, String)> agreedDonation(String name, double lat) async {
      final req = await requests.create(
        RequestInput(itemName: '$name $tag', category: OfferCategory.packagedFood, quantity: '10', unit: OfferUnit.boxes, urgency: Urgency.low,
            openUntil: day(3), address: 'University St 45, Amman', latitude: lat, longitude: 35.8801, windows: window),
        clientRequestId: newClientRequestId(),
      );
      final offer = await offers.create(
        OfferInput(itemName: '$name $tag', category: OfferCategory.packagedFood, quantity: '10', unit: OfferUnit.boxes, expiryDate: day(30),
            availabilityStart: day(0), availabilityEnd: day(3), pickupAddress: '12 Rainbow St, Amman', pickupLatitude: lat,
            pickupLongitude: 35.8801, windows: window),
        clientRequestId: newClientRequestId(),
      );
      var found = (await donorMatches.forOffer(offer.id)).items.where((m) => m.request.id == req.id).toList();
      for (var i = 0; i < 60 && found.isEmpty; i++) {
        await Future<void>.delayed(const Duration(seconds: 1));
        found = (await donorMatches.forOffer(offer.id)).items.where((m) => m.request.id == req.id).toList();
      }
      expect(found, hasLength(1));
      final id = found.single.id;
      await ApiMatchRepository(charityClient).accept(id);
      await donorMatches.accept(id);
      expect(await _code(donorThc.confirm(id, ConfirmationAnswer.handedOver)), 'INVALID_STATUS'); // not agreed yet
      final p = await donorDonations.propose(id, ArrangementValues(method: TransportMethod.charityCollects, date: day(1), startTime: '10:30',
          location: '12 Rainbow St, Amman'));
      await charityDonations.accept(id, expectedVersion: p.version);
      return (id, req.id);
    }

    // AC-THC-01: Handed over → Collected; Received 9 of 10 with a note → Completed.
    final (first, _) = await agreedDonation('Live milk', 31.9301);
    final collected = await donorThc.confirm(first, ConfirmationAnswer.handedOver);
    expect(collected.offerStatus, OfferStatus.collected);
    expect(await _code(donorThc.confirm(first, ConfirmationAnswer.handedOver)), 'ALREADY_RESPONDED');
    expect(await _code(charityThc.confirm(first, ConfirmationAnswer.received, receivedQuantity: '9')), 'VALIDATION_ERROR'); // note needed
    final done = await charityThc.confirm(first, ConfirmationAnswer.received, receivedQuantity: '9', note: 'One box was damaged.');
    expect((done.offerStatus, done.view, done.received, done.outcome?.outcome), (OfferStatus.completed, DonationView.completed, '9.00', 'COMPLETED'));

    // AC-THC-03: Did not happen → Under Review at once → administrator cancels → Failed collection, quantity released.
    final (second, requestId) = await agreedDonation('Live juice', 31.9401);
    final review = await charityThc.confirm(second, ConfirmationAnswer.didNotHappen, reason: 'Nobody came at 10:30.');
    expect((review.offerStatus, review.underReview?.route), (OfferStatus.underReview, 'DID_NOT_HAPPEN'));
    final adminThc = ApiThcRepository(adminClient);
    expect((await adminThc.underReview()).items.map((d) => d.id), contains(second));
    expect(await _code(adminThc.cancel(second, ' ')), 'VALIDATION_ERROR'); // a reason is required
    final cancelled = await adminThc.cancel(second, 'Confirmed with both: no handoff.');
    expect((cancelled.offerStatus, cancelled.outcome?.outcome), (OfferStatus.cancelled, 'FAILED_COLLECTION'));
    final request = await requests.get(requestId);
    expect((request.matched, request.status), ('0.00', RequestStatus.open));
    expect(await _code(donorThc.cancel(second, 'x')), 'FORBIDDEN');
  }, timeout: const Timeout(Duration(minutes: 4)));
}
