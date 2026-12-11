// Live integration check for module 2.9 (STEP 7): history views, filters, sort and timeline through the app's
// ApiDonationRepository against a running backend that already holds donations (run the 2.6/2.7 live checks first).
//
//   cd backend; uvicorn app.main:app
//   cd mobile;  flutter test test_live/dht_api_live_test.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1 \
//                 --dart-define=SEED_PASSWORD=<the value of SEED_PASSWORD in backend/app/seed.py>
import 'package:flutter_test/flutter_test.dart';
import 'package:ne3meh/core/api/api_client.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/core/config.dart';
import 'package:ne3meh/core/storage/token_store.dart';
import 'package:ne3meh/features/auth/data/api_auth_repository.dart';
import 'package:ne3meh/features/dcc/data/api_donation_repository.dart';
import 'package:ne3meh/features/dcc/data/models.dart';
import 'package:ne3meh/features/dcm/data/models.dart';
import 'package:ne3meh/features/dcm/data/offer_rules.dart';

const _seedPassword = String.fromEnvironment('SEED_PASSWORD');

void main() {
  test('demo: Active / Completed / Cancelled, category and date filters, sort, a timeline', () async {
    expect(_seedPassword, isNotEmpty, reason: 'pass --dart-define=SEED_PASSWORD=…');
    final tokens = MemoryTokenStore();
    final client = ApiClient(tokenStore: tokens, baseUrl: AppConfig.apiBaseUrl);
    await ApiAuthRepository(client, tokens).login('donator@ne3meh.test', _seedPassword);
    final repo = ApiDonationRepository(client);
    final today = ammanNow(DateTime.now().toUtc()).today;

    final completed = await repo.list(filters: const HistoryFilters(view: DonationView.completed));
    expect(completed.items, isNotEmpty, reason: 'run the 2.7 live check first');
    expect(completed.items.every((d) => d.view == DonationView.completed), isTrue);
    final cancelled = await repo.list(filters: const HistoryFilters(view: DonationView.cancelled));
    expect(cancelled.items.every((d) => d.view == DonationView.cancelled), isTrue);
    final active = await repo.list();
    expect(active.items.every((d) => d.view == DonationView.active), isTrue);

    // Filters combine; sort reverses.
    final packaged = await repo.list(filters: const HistoryFilters(view: DonationView.completed, category: OfferCategory.packagedFood));
    expect(packaged.items.every((d) => d.category == OfferCategory.packagedFood), isTrue);
    final day = ammanNow(completed.items.first.confirmedAt).today;
    final oneDay = await repo.list(filters: HistoryFilters(view: DonationView.completed, from: day, to: day));
    expect(oneDay.items.map((d) => d.id), contains(completed.items.first.id));
    final future = await repo.list(filters: HistoryFilters(view: DonationView.completed, from: today.add(const Duration(days: 1))));
    expect(future.total, 0);
    final asc = await repo.list(filters: const HistoryFilters(view: DonationView.completed, ascending: true));
    final desc = await repo.list(filters: const HistoryFilters(view: DonationView.completed));
    if (asc.total <= 20) expect(asc.items.map((d) => d.id).toList(), desc.items.map((d) => d.id).toList().reversed.toList());
    try {
      await repo.list(filters: HistoryFilters(from: today, to: today.subtract(const Duration(days: 1))));
      fail('expected VALIDATION_ERROR');
    } on ApiException catch (e) {
      expect(e.fields.single.field, 'to');
    }

    // The detail and its merged timeline (FR-DHT-03).
    final d = await repo.get(completed.items.first.id);
    expect(d.timeline.map((t) => t.source).toSet(), containsAll(['MATCH', 'CONFIRMATION', 'OUTCOME']));
    expect(d.timeline.last.event, 'PROPOSED');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
