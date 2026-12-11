// Live integration check for module 2.14 (STEP 7): ApiRecognitionRepository against a running backend. Run after the
// 2.7 live check so completed donations exist.
//
//   cd backend; uvicorn app.main:app
//   cd mobile;  flutter test test_live/ora_api_live_test.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1 \
//                 --dart-define=SEED_PASSWORD=<the value of SEED_PASSWORD in backend/app/seed.py>
import 'package:flutter_test/flutter_test.dart';
import 'package:ne3meh/core/api/api_client.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/core/config.dart';
import 'package:ne3meh/core/storage/token_store.dart';
import 'package:ne3meh/features/aidm/data/api_match_repository.dart';
import 'package:ne3meh/features/auth/data/api_auth_repository.dart';
import 'package:ne3meh/features/dcm/data/offer_rules.dart' show ammanNow;
import 'package:ne3meh/features/ora/data/api_recognition_repository.dart';
import 'package:ne3meh/features/ora/data/models.dart';

const _seedPassword = String.fromEnvironment('SEED_PASSWORD');

Future<ApiClient> _client(String email) async {
  final tokens = MemoryTokenStore();
  final client = ApiClient(tokenStore: tokens, baseUrl: AppConfig.apiBaseUrl);
  await ApiAuthRepository(client, tokens).login(email, _seedPassword);
  return client;
}

void main() {
  test('demo: top donors for this month; an administrator features one from the suggestions; it shows on home and browse', () async {
    expect(_seedPassword, isNotEmpty, reason: 'pass --dart-define=SEED_PASSWORD=…');
    final today = ammanNow(DateTime.now().toUtc()).today;

    final charityClient = await _client('receiver@ne3meh.test');
    final charity = ApiRecognitionRepository(charityClient);
    final month = await charity.topContributors(RankingPeriod.month);
    expect(month.from, DateTime(today.year, today.month));
    expect(month.to, today);
    for (final e in month.entries) {
      expect(e.score, inInclusiveRange(0, 100));
      expect(e.completed, greaterThan(0));
    }

    final admin = ApiRecognitionRepository(await _client('admin@ne3meh.test'));
    final suggestions = await admin.suggestions();
    final year = await admin.topContributors(RankingPeriod.year);
    final pick = (suggestions.isNotEmpty ? suggestions : year.entries).firstOrNull;
    expect(pick, isNotNull, reason: 'run the 2.7 live check first: no completed donation this year');
    Placement? placement;
    try {
      placement = await admin.createPlacement(PlacementInput(organizationId: pick!.organization.id, label: PlacementLabel.featured,
          startDate: today, endDate: today.add(const Duration(days: 6))));
    } on ApiException catch (e) {
      expect(e.code, 'LIMIT_REACHED', reason: 'only the cap may refuse it on a re-run');
      placement = (await admin.adminPlacements()).items.firstWhere((p) => p.organization.id == pick!.organization.id);
    }
    expect(placement.activeToday, isTrue);

    final onHome = await charity.activePlacements();
    expect(onHome.map((p) => p.id), contains(placement.id));
    final browse = await ApiMatchRepository(charityClient).browse();
    expect(browse.featured.map((f) => f['id']), contains(placement.id));

    await admin.removePlacement(placement.id); // leave the demo database as it was
    expect((await charity.activePlacements()).map((p) => p.id), isNot(contains(placement.id)));
  }, timeout: const Timeout(Duration(minutes: 2)));
}
