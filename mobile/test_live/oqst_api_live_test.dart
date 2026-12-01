// Live integration check for module 2.15 (STEP 7): ApiTagRepository against a running backend. Run after the 2.13 live
// check (the seeded Donator then has a visible 5-star review and a completed donation). Three steps:
//
//   1. flutter test test_live/oqst_api_live_test.dart --plain-name "1 lower" …   (an administrator lowers two tag criteria)
//   2. cd backend; python -m app.modules.oqst.jobs                               (one reassessment now)
//   3. flutter test test_live/oqst_api_live_test.dart --plain-name "2 check" …   (Highly Rated gained, Premium approved, tags on
//                                                                                 the profile and browse; criteria restored)
//   with --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1 --dart-define=SEED_PASSWORD=<SEED_PASSWORD in backend/app/seed.py>
import 'package:flutter_test/flutter_test.dart';
import 'package:ne3meh/core/api/api_client.dart';
import 'package:ne3meh/core/config.dart';
import 'package:ne3meh/core/storage/token_store.dart';
import 'package:ne3meh/features/aidm/data/api_match_repository.dart';
import 'package:ne3meh/features/auth/data/api_auth_repository.dart';
import 'package:ne3meh/features/oqst/data/api_tag_repository.dart';
import 'package:ne3meh/features/oqst/data/models.dart';
import 'package:ne3meh/features/ovam/data/api_ovam_repository.dart';

const _seedPassword = String.fromEnvironment('SEED_PASSWORD');

Future<(ApiClient, String, MemoryTokenStore)> _client(String email) async {
  final tokens = MemoryTokenStore();
  final client = ApiClient(tokenStore: tokens, baseUrl: AppConfig.apiBaseUrl);
  final me = await ApiAuthRepository(client, tokens).login(email, _seedPassword);
  return (client, me.id, tokens);
}

Future<void> _set(ApiTagRepository repo, String code, TagMode mode, Map<String, num> criteria) async {
  final t = (await repo.tags()).firstWhere((t) => t.code == code);
  await repo.updateTag(code, mode: mode, criteria: criteria, expectedVersion: t.version);
}

void main() {
  test('1 lower: an administrator lowers the Highly Rated and Premium criteria (applied at the next reassessment)', () async {
    expect(_seedPassword, isNotEmpty, reason: 'pass --dart-define=SEED_PASSWORD=…');
    final admin = ApiTagRepository((await _client('admin@ne3meh.test')).$1);
    await _set(admin, 'HIGHLY_RATED', TagMode.automatic, {'min_average': 4.5, 'min_reviews': 1});
    await _set(admin, 'PREMIUM', TagMode.recommended, {'min_average': 4.5, 'min_reviews': 1, 'min_completed': 1});
    final tags = {for (final t in await admin.tags()) t.code: t};
    expect(tags['HIGHLY_RATED']!.criteria['min_reviews'], 1);
  });

  test('2 check: the Donator gained Highly Rated; Premium approved from the queue; tags on the profile and browse', () async {
    final (adminClient, _, _) = await _client('admin@ne3meh.test');
    final admin = ApiTagRepository(adminClient);
    final (_, donorId, _) = await _client('donator@ne3meh.test');
    final (charityClient, _, charityTokens) = await _client('receiver@ne3meh.test');
    final ovam = ApiOvamRepository(charityClient, charityTokens);

    var profile = await ovam.organization(donorId);
    expect(profile.tags.map((t) => t.code), containsAll(['VERIFIED', 'HIGHLY_RATED']));
    expect(profile.tags.map((t) => t.code), isNot(contains('PREMIUM'))); // recommended, not assigned

    final queue = await admin.recommendations();
    final premium = queue.items.firstWhere((r) => r.organization.id == donorId && r.tag.code == 'PREMIUM' && r.add);
    expect((await admin.approve(premium.id)).status, 'APPROVED');

    profile = await ovam.organization(donorId);
    expect(profile.tags.map((t) => t.code), containsAll(['VERIFIED', 'HIGHLY_RATED', 'PREMIUM']));
    expect(profile.tags.first.code, 'VERIFIED'); // quality first
    final browse = await ApiMatchRepository(charityClient).browse();
    for (final o in browse.items.where((o) => o.donor.id == donorId)) {
      expect(o.donor.tags.map((t) => t.code), contains('PREMIUM'));
    }

    // put the defaults back (Part I §6)
    await _set(admin, 'HIGHLY_RATED', TagMode.automatic, {'min_average': 4.5, 'min_reviews': 5});
    await _set(admin, 'PREMIUM', TagMode.recommended, {'min_average': 4.5, 'min_reviews': 10, 'min_completed': 20});
  });
}
