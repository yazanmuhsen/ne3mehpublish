import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ne3meh/core/l10n/language.dart';
import 'package:ne3meh/core/widgets/form_kit.dart' show ErrorBanner;
import 'package:ne3meh/features/ovam/data/mock_backend.dart';

import 'helpers.dart';

/// Integration phase (P16 STEP 3): the Arabic right-to-left pass on EVERY screen.
///
/// The list of screens is read from the router itself (`lib/core/router.dart`), so a screen added
/// later is covered, or this test fails until it is given a place below. Each screen is opened in
/// Arabic at 360 dp wide and 200% text (NFR-USAB-04) by the role that uses it, with mock data, and
/// must: be right-to-left (FR-BIA-02), lay out without overflow or any other exception, and show
/// its data (not an error state).
void main() {
  setUpAll(initDates);

  const donor = 'donator@ne3meh.test';
  const receiver = 'receiver@ne3meh.test';
  const school = 'school@ne3meh.test';
  const admin = 'admin@ne3meh.test';
  const rejected = 'rejected@ne3meh.test';

  // Route pattern → (who opens it, the path with real mock ids). `null` user = before login.
  // `@donor` / `@receiver` stand for the account id of that seeded organization.
  final plan = <String, (String?, String)>{
    '/welcome': (null, '/welcome'),
    '/login': (null, '/login'),
    '/register': (null, '/register'),
    '/reset': (null, '/reset'),
    '/reset/confirm': (null, '/reset/confirm'),
    '/status': (rejected, '/status'),
    '/status/edit': (rejected, '/status/edit'),
    '/home': (donor, '/home'),
    '/profile': (donor, '/profile'),
    '/profile/edit': (donor, '/profile/edit'),
    '/profile/change': (donor, '/profile/change'),
    '/organizations/:id': (receiver, '/organizations/@donor'),
    '/notifications': (donor, '/notifications'),
    '/offers': (donor, '/offers'),
    '/offers/new': (donor, '/offers/new'),
    '/offers/:id': (donor, '/offers/mock-offer-1'),
    '/offers/:id/edit': (donor, '/offers/mock-offer-1/edit'),
    '/offers/:id/history': (donor, '/offers/mock-offer-1/history'),
    '/offers/:id/matches': (donor, '/offers/mock-offer-1/matches'),
    '/admin/offers/:id': (admin, '/admin/offers/mock-offer-1'),
    '/admin/offers/:id/history': (admin, '/admin/offers/mock-offer-1/history'),
    '/describe': (donor, '/describe'),
    '/extractions': (donor, '/extractions'),
    '/extractions/:id': (donor, '/extractions/mock-extraction-1'),
    '/drafts': (donor, '/drafts'),
    '/drafts/:id': (donor, '/drafts/mock-draft-2'),
    '/requests': (receiver, '/requests'),
    '/requests/new': (receiver, '/requests/new'),
    '/requests/:id': (receiver, '/requests/mock-request-1'),
    '/requests/:id/edit': (receiver, '/requests/mock-request-1/edit'),
    '/requests/:id/history': (receiver, '/requests/mock-request-1/history'),
    '/requests/:id/matches': (receiver, '/requests/mock-request-1/matches'),
    '/admin/requests/:id': (admin, '/admin/requests/mock-request-1'),
    '/admin/requests/:id/history': (admin, '/admin/requests/mock-request-1/history'),
    '/matches': (donor, '/matches'),
    '/matches/:id': (donor, '/matches/mock-match-1'),
    '/browse': (receiver, '/browse'),
    '/browse/:id': (receiver, '/browse/mock-offer-1'),
    '/admin/matching-settings': (admin, '/admin/matching-settings'),
    '/admin/matches': (admin, '/admin/matches'),
    '/admin/matches/:id': (admin, '/admin/matches/mock-match-1'),
    '/donations': (donor, '/donations'),
    '/donations/:id': (donor, '/donations/mock-donation-2'),
    '/donations/:id/arrangement': (donor, '/donations/mock-donation-2/arrangement'),
    '/donations/:id/review': (donor, '/donations/mock-donation-3/review'),
    '/donations/:id/timeline': (donor, '/donations/mock-donation-2/timeline'),
    '/recognition': (donor, '/recognition'),
    '/admin/recognition': (admin, '/admin/recognition'),
    '/admin/placements': (admin, '/admin/placements'),
    '/admin/placements/new': (admin, '/admin/placements/new'),
    '/admin/placements/:id/edit': (admin, '/admin/placements/mock-placement-0/edit'),
    '/opportunities/mine': (receiver, '/opportunities/mine'),
    '/opportunities/new': (receiver, '/opportunities/new'),
    '/opportunities/:id': (receiver, '/opportunities/mock-opp-a'),
    '/opportunities/:id/edit': (receiver, '/opportunities/mock-opp-a/edit'),
    '/opportunities/:id/apply': (school, '/opportunities/mock-opp-a/apply'),
    '/volunteer': (school, '/volunteer'),
    '/applications/mine': (school, '/applications/mine'),
    '/admin/opportunities': (admin, '/admin/opportunities'),
    '/admin/opportunities/:id': (admin, '/admin/opportunities/mock-opp-a'),
    '/admin/home': (admin, '/admin/home'),
    '/admin/search': (admin, '/admin/search'),
    '/admin/reports': (admin, '/admin/reports'),
    '/admin/reports/:id': (admin, '/admin/reports/mock-report-d1'),
    '/admin/action-log': (admin, '/admin/action-log'),
    '/admin/monitoring': (admin, '/admin/monitoring'),
    '/admin/settings': (admin, '/admin/settings'),
    '/admin/tags': (admin, '/admin/tags'),
    '/admin/tag-recommendations': (admin, '/admin/tag-recommendations'),
    '/admin/review-reports': (admin, '/admin/review-reports'),
    '/admin/review-reports/:id': (admin, '/admin/review-reports/mock-review-report-0'),
    '/admin/donations': (admin, '/admin/donations'),
    '/admin/donations/:id': (admin, '/admin/donations/mock-donation-2'),
    '/admin/donations/:id/timeline': (admin, '/admin/donations/mock-donation-2/timeline'),
    '/admin/under-review': (admin, '/admin/under-review'),
    '/impact': (donor, '/impact'),
    '/admin/impact': (admin, '/admin/impact'),
    '/admin/impact-factors': (admin, '/admin/impact-factors'),
    '/admin': (admin, '/admin'),
    '/admin/accounts/:id': (admin, '/admin/accounts/@donor'),
    '/admin/change-requests/:id': (admin, '/admin/change-requests/mock-cr-1'),
  };

  List<String> routerPaths() {
    final source = File('lib/core/router.dart').readAsStringSync();
    return RegExp(r"GoRoute\(path: '([^']+)'").allMatches(source).map((m) => m.group(1)!).toList();
  }

  test('every screen of the router has a place in the right-to-left pass', () {
    final paths = routerPaths().where((p) => p != '/splash').toSet(); // the splash only waits for the session
    expect(paths.length, greaterThanOrEqualTo(80));
    expect(paths.difference(plan.keys.toSet()), isEmpty, reason: 'new screens: add them to the plan');
    expect(plan.keys.toSet().difference(paths), isEmpty, reason: 'screens no longer in the router');
  });

  final byUser = <String?, List<String>>{};
  for (final e in plan.entries) {
    byUser.putIfAbsent(e.value.$1, () => []).add(e.key);
  }

  for (final user in byUser.keys) {
    testWidgets('FR-BIA-02, NFR-USAB-04: Arabic right-to-left at 360 dp and 200% text — ${user ?? 'before login'}', (tester) async {
      tester.view.physicalSize = const Size(360 * 3, 740 * 3);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final backend = MockBackend(clock: () => DateTime.utc(2026, 11, 28, 6));
      final container = await pumpApp(tester, backend: backend, deviceLanguage: AppLanguage.ar);
      if (user != null) {
        await logIn(tester, user);
        // Login applies the account's saved language (Q-07): choose Arabic as the user would in settings.
        await container.read(languageProvider.notifier).set(AppLanguage.ar);
        await tester.pumpAndSettle();
      }
      final problems = <String>[];
      String real(String path) => path
          .replaceAll('@donor', backend.accountByEmail(donor).id)
          .replaceAll('@receiver', backend.accountByEmail(receiver).id);

      for (final pattern in byUser[user]!) {
        final path = real(plan[pattern]!.$2);
        final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
        router.push(path);
        await tester.pumpAndSettle();
        final problem = tester.takeException();
        if (problem != null) problems.add('$pattern ($path): ${problem.toString().split('\n').first}');
        if (directionOf(tester) != TextDirection.rtl) problems.add('$pattern: not right-to-left');
        if (router.state.matchedLocation != path.split('?').first) problems.add('$pattern: redirected to ${router.state.matchedLocation}');
        final errors = find.byType(ErrorBanner).evaluate().length;
        if (const bool.fromEnvironment('RTL_DUMP')) {
          final texts = find.byType(Text).evaluate().map((e) => (e.widget as Text).data ?? '').where((t) => t.isNotEmpty).take(7).join(' | ');
          debugPrint('$pattern errors=$errors :: $texts');
        }
        if (errors != 0) problems.add('$pattern ($path): shows an error state');
        if (router.canPop()) {
          router.pop();
          await tester.pumpAndSettle();
          tester.takeException();
        }
      }
      if (const bool.fromEnvironment('RTL_DUMP')) {
        for (final x in problems) {
          debugPrint('PROBLEM[$user] $x');
        }
      }
      expect(problems, isEmpty, reason: problems.join('\n'));
    });
  }
}
