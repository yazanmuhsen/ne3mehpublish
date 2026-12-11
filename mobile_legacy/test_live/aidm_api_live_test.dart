// Live integration check for module 2.5 (STEP 7): the app's ApiMatchRepository against a running backend
// with the development seed AND the worker (it runs the matching). Not part of `flutter test`.
//
//   cd backend; uvicorn app.main:app          (and in another terminal)   cd backend; python -m app.worker
//   cd mobile;  flutter test test_live/aidm_api_live_test.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1 \
//                 --dart-define=SEED_PASSWORD=<the value of SEED_PASSWORD in backend/app/seed.py>
//
// With AI_PROVIDER=stub the AI is "down": the pairs are proposed at S = 0.5 as FALLBACK (NFR-REL-05).
import 'package:flutter_test/flutter_test.dart';
import 'package:ne3meh/core/api/api_client.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/core/config.dart';
import 'package:ne3meh/core/storage/token_store.dart';
import 'package:ne3meh/features/aidm/data/api_match_repository.dart';
import 'package:ne3meh/features/aidm/data/models.dart';
import 'package:ne3meh/features/auth/data/api_auth_repository.dart';
import 'package:ne3meh/features/cnm/data/api_request_repository.dart';
import 'package:ne3meh/features/cnm/data/models.dart';
import 'package:ne3meh/features/dcm/data/api_offer_repository.dart';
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

Future<ApiClient> _login(String email) async {
  final tokens = MemoryTokenStore();
  final client = ApiClient(tokenStore: tokens, baseUrl: AppConfig.apiBaseUrl);
  await ApiAuthRepository(client, tokens).login(email, _seedPassword);
  return client;
}

void main() {
  test('demo: offer + two requests → proposals with a score table → both accept one → CONFIRMED, offer Matched, competitor cancelled',
      () async {
    expect(_seedPassword, isNotEmpty, reason: 'pass --dart-define=SEED_PASSWORD=…');
    final donorClient = await _login('donator@ne3meh.test');
    final charityClient = await _login('receiver@ne3meh.test');
    final adminClient = await _login('admin@ne3meh.test');
    final donorMatches = ApiMatchRepository(donorClient);
    final charityMatches = ApiMatchRepository(charityClient);

    final today = ammanNow(DateTime.now().toUtc()).today;
    DateTime day(int n) => today.add(Duration(days: n));
    final window = [OfferWindow(date: day(1), start: '10:00', end: '12:00')];
    final tag = DateTime.now().millisecondsSinceEpoch;

    // Two requests of the charity (30 kg each), then the donor's 20 kg offer 0 km away.
    RequestInput need(String name) => RequestInput(
      itemName: name, category: OfferCategory.packagedFood, quantity: '30', unit: OfferUnit.kg, urgency: Urgency.low,
      openUntil: day(3), address: 'University St 45, Amman', latitude: 31.9601, longitude: 35.9101, windows: window,
    );
    final requests = ApiRequestRepository(charityClient);
    final reqA = await requests.create(need('Live rice A $tag'), clientRequestId: newClientRequestId());
    final reqB = await requests.create(need('Live rice B $tag'), clientRequestId: newClientRequestId());
    final offers = ApiOfferRepository(donorClient);
    final offer = await offers.create(
      OfferInput(
        itemName: 'Live rice $tag', category: OfferCategory.packagedFood, quantity: '20', unit: OfferUnit.kg, expiryDate: day(30),
        availabilityStart: day(0), availabilityEnd: day(3), pickupAddress: '12 Rainbow St, Amman', pickupLatitude: 31.9601,
        pickupLongitude: 35.9101, handling: const OfferHandling(sealedPackaging: true, fitsPassengerCar: true), windows: window,
      ),
      clientRequestId: newClientRequestId(),
    );

    // FR-AIDM-01: the worker proposes both pairs within the minute.
    var ranked = await donorMatches.forOffer(offer.id);
    for (var i = 0; i < 60 && ranked.items.where((m) => m.request.id == reqA.id || m.request.id == reqB.id).length < 2; i++) {
      await Future<void>.delayed(const Duration(seconds: 1));
      ranked = await donorMatches.forOffer(offer.id);
    }
    final mine = ranked.items.where((m) => m.request.id == reqA.id || m.request.id == reqB.id).toList();
    expect(mine, hasLength(2));
    final mA = mine.firstWhere((m) => m.request.id == reqA.id);
    final mB = mine.firstWhere((m) => m.request.id == reqB.id);
    expect(mA.status, MatchStatus.pending);
    expect(mA.fit, QuantityFit.partial);

    // PFR-AIDM-01: the charity sees the score table, the explanation and no address before acceptance.
    final detail = await charityMatches.get(mA.id);
    expect(detail.mySide, MatchSide.receiver);
    expect(detail.weights.total, 100);
    expect(detail.components.q, closeTo(0.6667, 0.00001));
    expect(detail.counterpartyLocation, isNull);
    expect(detail.approxKm, 0);
    expect(detail.canAccept, isTrue);
    expect((await charityMatches.inbox()).items.map((m) => m.id), contains(mA.id));

    // FR-AIDM-06/07: first acceptance waits; the second confirms in one transaction.
    final first = await charityMatches.accept(mA.id);
    expect(first.confirmed, isFalse);
    expect(first.match.status, MatchStatus.receiverAccepted);
    expect(await _code(charityMatches.accept(mA.id)), 'ALREADY_RESPONDED');
    final second = await donorMatches.accept(mA.id);
    expect(second.confirmed, isTrue);
    expect(second.counted, '20.00');
    expect(second.remaining, '10.00');
    expect(second.cancelledCompeting, greaterThanOrEqualTo(1));
    expect(second.match.counterpartyLocation?.address, 'University St 45, Amman');
    expect((await offers.get(offer.id)).status, OfferStatus.matched);
    final competitor = await charityMatches.get(mB.id);
    expect((competitor.status, competitor.cancelReason), (MatchStatus.cancelled, 'COMPETING_OFFER_MATCHED'));

    // PFR-AIDM-03: the charity browses; the donor is refused.
    final browse = await charityMatches.browse(category: OfferCategory.packagedFood);
    expect(browse.featured, isEmpty);
    expect(await _code(donorMatches.browse()), 'FORBIDDEN');

    // PFR-AIDM-04/05: administrators read the settings and every proposal; organizations are refused.
    final adminMatches = ApiMatchRepository(adminClient);
    final settings = await adminMatches.settings();
    expect(settings.weights.total, 100);
    final admin = await adminMatches.adminGet(mA.id);
    expect(admin.match.status, MatchStatus.confirmed);
    expect(admin.requestAddress.address, 'University St 45, Amman');
    expect(await _code(donorMatches.settings()), 'FORBIDDEN');
  }, timeout: const Timeout(Duration(minutes: 3)));
}
