// Live integration check for module 2.6 (STEP 7): the app's ApiDonationRepository against a running backend
// with the development seed AND the worker (2.5 matching creates the donation). Not part of `flutter test`.
//
//   cd backend; uvicorn app.main:app          (and in another terminal)   cd backend; python -m app.worker
//   cd mobile;  flutter test test_live/dcc_api_live_test.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1 \
//                 --dart-define=SEED_PASSWORD=<the value of SEED_PASSWORD in backend/app/seed.py>
import 'package:flutter_test/flutter_test.dart';
import 'package:ne3meh/core/api/api_client.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/core/config.dart';
import 'package:ne3meh/core/storage/token_store.dart';
import 'package:ne3meh/features/aidm/data/api_match_repository.dart';
import 'package:ne3meh/features/aidm/data/models.dart' show MatchSide;
import 'package:ne3meh/features/auth/data/api_auth_repository.dart';
import 'package:ne3meh/features/cnm/data/api_request_repository.dart';
import 'package:ne3meh/features/cnm/data/models.dart';
import 'package:ne3meh/features/dcc/data/api_donation_repository.dart';
import 'package:ne3meh/features/dcc/data/models.dart';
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
  test('demo: confirmed donation → chat → propose → counter-propose → Agreed; contacts and addresses; problem report; admin reads',
      () async {
    expect(_seedPassword, isNotEmpty, reason: 'pass --dart-define=SEED_PASSWORD=…');
    final donorClient = await _login('donator@ne3meh.test');
    final charityClient = await _login('receiver@ne3meh.test');
    final adminClient = await _login('admin@ne3meh.test');
    final today = ammanNow(DateTime.now().toUtc()).today;
    DateTime day(int n) => today.add(Duration(days: n));
    final window = [OfferWindow(date: day(1), start: '10:00', end: '12:00')];
    final tag = DateTime.now().millisecondsSinceEpoch;

    // A confirmed donation through 2.5 (worker proposes, both accept).
    final req = await ApiRequestRepository(charityClient).create(
      RequestInput(itemName: 'Live lentils $tag', category: OfferCategory.packagedFood, quantity: '10', unit: OfferUnit.kg, urgency: Urgency.low,
          openUntil: day(3), address: 'University St 45, Amman', latitude: 31.9701, longitude: 35.9001, windows: window),
      clientRequestId: newClientRequestId(),
    );
    final offer = await ApiOfferRepository(donorClient).create(
      OfferInput(itemName: 'Live lentils $tag', category: OfferCategory.packagedFood, quantity: '10', unit: OfferUnit.kg, expiryDate: day(30),
          availabilityStart: day(0), availabilityEnd: day(3), pickupAddress: '12 Rainbow St, Amman', pickupLatitude: 31.9701,
          pickupLongitude: 35.9001, handling: const OfferHandling(sealedPackaging: true), windows: window),
      clientRequestId: newClientRequestId(),
    );
    final donorMatches = ApiMatchRepository(donorClient);
    var found = (await donorMatches.forOffer(offer.id)).items.where((m) => m.request.id == req.id).toList();
    for (var i = 0; i < 60 && found.isEmpty; i++) {
      await Future<void>.delayed(const Duration(seconds: 1));
      found = (await donorMatches.forOffer(offer.id)).items.where((m) => m.request.id == req.id).toList();
    }
    expect(found, hasLength(1));
    final id = found.single.id;
    final donations = ApiDonationRepository(donorClient);
    expect(await _code(donations.get(id)), 'NOT_FOUND'); // AC-DCC-01: no donation before confirmation
    await ApiMatchRepository(charityClient).accept(id);
    expect((await donorMatches.accept(id)).confirmed, isTrue);

    // The donation page: addresses, prefill, both contacts prefilled from the profiles.
    final page = await donations.get(id);
    expect(page.mySide, MatchSide.donor);
    expect(page.pickup?.address, '12 Rainbow St, Amman');
    expect(page.requestLocation?.address, 'University St 45, Amman');
    expect(page.contacts, hasLength(2));
    expect(page.prefill.locations[TransportMethod.charityCollects], '12 Rainbow St, Amman');
    expect((await donations.list()).items.map((d) => d.id), contains(id));

    // FR-DCC-01: chat; AC-DCC-02: the administrator is refused until a report exists.
    final charity = ApiDonationRepository(charityClient);
    await charity.post(id, 'متى يناسبكم؟', clientRequestId: newClientRequestId());
    await donations.post(id, 'Tomorrow 10:30', clientRequestId: newClientRequestId());
    expect((await donations.messages(id)).items.map((m) => m.body), ['متى يناسبكم؟', 'Tomorrow 10:30']);
    final admin = ApiDonationRepository(adminClient);
    expect(await _code(admin.messages(id)), 'FORBIDDEN');

    // FR-DCC-02: propose → counter-propose → accept (Agreed).
    final first = await donations.propose(id, ArrangementValues(method: TransportMethod.charityCollects, date: day(1), startTime: '10:30',
        location: '12 Rainbow St, Amman', notes: 'Gate 2'));
    expect((first.status, first.version), (ArrangementStatus.proposed, 1));
    final counter = await charity.propose(id, ArrangementValues(method: TransportMethod.donorDelivers, date: day(1), startTime: '11:00',
        location: 'University St 45, Amman'), expectedVersion: 1);
    expect(counter.proposedBy, MatchSide.receiver);
    expect(await _code(donations.accept(id, expectedVersion: 1)), 'ARRANGEMENT_CHANGED');
    final agreed = await donations.accept(id, expectedVersion: 2);
    expect(agreed.status, ArrangementStatus.agreed);
    expect(agreed.agreed?.method, TransportMethod.donorDelivers);

    // AC-DCC-03: a change goes back to Proposed, the agreed values stay.
    final changed = await charity.propose(id, ArrangementValues(method: TransportMethod.donorDelivers, date: day(1), startTime: '11:30',
        location: 'University St 45, Amman'), expectedVersion: 3);
    expect(changed.status, ArrangementStatus.proposed);
    expect(changed.agreed?.startTime, '11:00');

    // FR-DCC-03: my contact; FR-DCC-06: a problem report, then the administrator reads and posts.
    final contact = await charity.setContact(id, name: 'Driver Sami', phone: '+962 79 000 1111');
    expect(contact.phone, '+962790001111');
    final report = await charity.report(id, ProblemType.other, 'Please confirm the gate number.', clientRequestId: newClientRequestId());
    expect(report.status, 'OPEN');
    expect(await _code(charity.report(id, ProblemType.noShow, 'A second open report here', clientRequestId: newClientRequestId())), 'ALREADY_EXISTS');
    final adminMsg = await admin.post(id, 'An administrator is following up.', clientRequestId: newClientRequestId());
    expect(adminMsg.fromAdmin, isTrue);
    expect(adminMsg.senderName, 'Administrator');
    expect((await admin.messages(id)).total, 3);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
