// Live integration check for module 2.3 (STEP 7): the app's ApiExtractionRepository against a running
// backend with the development seed. Not part of `flutter test` (CI runs test/ only).
//
// The backend must have something answering extractions: the real worker with AI_PROVIDER=anthropic, or a
// scripted stand-in that answers every description with the demo result (rice + milk) and fails texts
// starting with "FAIL".
//
//   cd backend; uvicorn app.main:app
//   cd mobile;  flutter test test_live/aidie_api_live_test.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1 \
//                 --dart-define=SEED_PASSWORD=<the value of SEED_PASSWORD in backend/app/seed.py>
import 'package:flutter_test/flutter_test.dart';
import 'package:ne3meh/core/api/api_client.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/core/config.dart';
import 'package:ne3meh/core/storage/token_store.dart';
import 'package:ne3meh/features/aidie/data/api_extraction_repository.dart';
import 'package:ne3meh/features/aidie/data/models.dart';
import 'package:ne3meh/features/auth/data/api_auth_repository.dart';
import 'package:ne3meh/features/dcm/data/models.dart';
import 'package:ne3meh/features/dcm/data/offer_rules.dart';
import 'package:ne3meh/features/dcm/providers/dcm_providers.dart' show newClientRequestId;

const _seedPassword = String.fromEnvironment('SEED_PASSWORD');
// The expiry date is always 20 days ahead, so the check does not go stale.
final _expiry = ammanNow(DateTime.now().toUtc()).today.add(const Duration(days: 20));
String _iso(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
final _demo = '20 kg rice and 3 boxes of milk expiring ${_iso(_expiry)}';

Future<String> _code(Future<Object?> call) async {
  try {
    await call;
  } on ApiException catch (e) {
    return e.code;
  }
  return 'OK';
}

Future<Extraction> _until(ApiExtractionRepository repo, String id, ExtractionStatus status) async {
  for (var i = 0; i < 60; i++) {
    final e = (await repo.extraction(id)).extraction;
    if (e.status == status) return e;
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
  fail('extraction $id never reached ${status.api}');
}

void main() {
  test('demo: description → two Drafts → save → confirm one into an Available offer; failure path; others refused', () async {
    expect(_seedPassword, isNotEmpty, reason: 'pass --dart-define=SEED_PASSWORD=…');
    final tokens = MemoryTokenStore();
    final client = ApiClient(tokenStore: tokens, baseUrl: AppConfig.apiBaseUrl);
    await ApiAuthRepository(client, tokens).login('donator@ne3meh.test', _seedPassword);
    final repo = ApiExtractionRepository(client);

    // FR-AIDIE-01: accepted at once; a repeat returns the same extraction.
    try {
      await repo.submit('   ', clientRequestId: newClientRequestId());
      fail('expected DESCRIPTION_REQUIRED');
    } on ApiException catch (e) {
      expect(e.fields.single.code, 'DESCRIPTION_REQUIRED');
    }
    final crid = newClientRequestId();
    final submitted = await repo.submit(_demo, clientRequestId: crid);
    expect(submitted.attempts, 1);
    expect((await repo.submit('other', clientRequestId: crid)).id, submitted.id);

    // The worker finishes it: two Drafts in order.
    final done = await _until(repo, submitted.id, ExtractionStatus.completed);
    expect(done.draftsCount, 2);
    final detail = await repo.extraction(submitted.id);
    expect(detail.description, _demo);
    expect(detail.drafts.map((d) => d.itemName), ['rice', 'milk']);
    final mine = await repo.drafts();
    expect(mine.items.where((d) => d.aiSourceId == submitted.id).map((d) => d.incomplete), [true, true]);

    // Review the milk Draft: description beside it, hints from the AI.
    final milkId = detail.drafts[1].id;
    final milk = await repo.draft(milkId);
    expect(milk.description, _demo);
    expect(milk.draft.hints['item_name'], FieldHint.aiFilled);
    expect(milk.draft.expiryDate, _expiry);

    final today = ammanNow(DateTime.now().toUtc()).today;
    DateTime day(int n) => today.add(Duration(days: n));
    final input = OfferInput(
      itemName: 'milk', category: OfferCategory.packagedFood, quantity: '4', unit: OfferUnit.boxes, expiryDate: _expiry,
      availabilityStart: day(0), availabilityEnd: day(3), pickupAddress: '12 Rainbow St, Amman',
      pickupLatitude: 31.95, pickupLongitude: 35.92, windows: [OfferWindow(date: day(1), start: '10:00', end: '12:00')],
    );
    final saved = await repo.save(milkId, expectedVersion: 1, input: input);
    expect(saved.version, 2);
    expect(saved.hints.containsKey('quantity'), isFalse); // changed → no longer "Suggested by AI"
    expect(await _code(repo.save(milkId, expectedVersion: 1, input: input)), 'OFFER_CHANGED');

    // Confirm: the same id becomes an Available offer.
    final offer = await repo.confirm(milkId, expectedVersion: 2, input: input);
    expect((offer.id, offer.status, offer.origin, offer.quantity), (milkId, OfferStatus.available, 'AI', '4.00'));
    expect(await _code(repo.draft(milkId)), 'NOT_FOUND');

    // Deleting the last Draft keeps the description: an offer comes from it.
    expect(await repo.deleteDraft(detail.drafts[0].id), isFalse);
    expect((await repo.extraction(submitted.id)).offers.single.id, milkId);

    // Failure path: Failed → Try again → Failed → discard.
    final failing = await repo.submit('FAIL please', clientRequestId: newClientRequestId());
    final failed = await _until(repo, failing.id, ExtractionStatus.failed);
    expect(failed.failureCode, FailureCode.aiUnavailable);
    expect((await repo.attention(status: ExtractionStatus.failed)).items.map((a) => a.id), contains(failing.id));
    expect((await repo.retry(failing.id)).attempts, 2);
    await _until(repo, failing.id, ExtractionStatus.failed);
    await repo.discard(failing.id);
    expect(await _code(repo.extraction(failing.id)), 'NOT_FOUND');

    // Receivers and administrators have no access (GR-02, PFR-AIDIE-01).
    final rTokens = MemoryTokenStore();
    final rClient = ApiClient(tokenStore: rTokens, baseUrl: AppConfig.apiBaseUrl);
    await ApiAuthRepository(rClient, rTokens).login('receiver@ne3meh.test', _seedPassword);
    expect(await _code(ApiExtractionRepository(rClient).drafts()), 'FORBIDDEN');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
