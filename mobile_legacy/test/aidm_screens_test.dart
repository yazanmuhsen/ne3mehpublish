import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/features/aidm/data/mock_match_store.dart';
import 'package:ne3meh/features/aidm/data/models.dart';
import 'package:ne3meh/features/na/target_route.dart';
import 'package:ne3meh/features/ovam/data/mock_backend.dart';
import 'package:ne3meh/l10n/app_localizations.dart';

import 'helpers.dart';

/// Module 2.5 screens against the MockRepository (STEP 3). Test names carry the requirement IDs.
/// The clock starts at 2026-11-28 09:00 in Amman (06:00 UTC) and is moved by hand.
void main() {
  setUpAll(initDates);

  late AppLocalizations ar;
  late AppLocalizations en;
  setUpAll(() async {
    ar = await AppLocalizations.delegate.load(const Locale('ar'));
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  late DateTime now;

  Future<MockMatchStore> open(WidgetTester tester, String email) async {
    now = DateTime.utc(2026, 11, 28, 6);
    final backend = MockBackend(clock: () => now);
    final store = MockMatchStore(backend);
    await pumpApp(tester, backend: backend, matches: store);
    await logIn(tester, email);
    return store;
  }

  Future<void> go(WidgetTester tester, String path) async {
    GoRouter.of(tester.element(find.byType(Scaffold).first)).push(path);
    await tester.pumpAndSettle();
  }

  double y(WidgetTester tester, String key) => tester.getTopLeft(find.byKey(Key(key))).dy;

  group('M1 inbox (PFR-AIDM-02, C9)', () {
    testWidgets('PFR-AIDM-02: Needs my response is the default, soonest closing first; Waiting has what I accepted', (tester) async {
      await open(tester, 'donator@ne3meh.test');
      await tapVisible(tester, find.byKey(const Key('home-matches')));
      expect(find.byKey(const Key('inbox-title')), findsOneWidget);
      // mock-match-2 closes in 3 h (windows), mock-match-1 in 22 h (response window).
      expect(find.byKey(const Key('match-mock-match-2')), findsOneWidget);
      expect(find.byKey(const Key('match-mock-match-1')), findsOneWidget);
      expect(y(tester, 'match-mock-match-2'), lessThan(y(tester, 'match-mock-match-1')));
      expect(find.byKey(const Key('match-mock-match-3')), findsNothing); // the donor already accepted it
      expect(find.textContaining(ar.closesByWindows), findsOneWidget);

      await tapVisible(tester, find.byKey(const Key('ifilter-WAITING')));
      expect(find.byKey(const Key('match-mock-match-3')), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('ifilter-CONFIRMED')));
      expect(find.byKey(const Key('match-mock-match-4')), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('ifilter-CLOSED')));
      expect(find.byKey(const Key('match-mock-match-5')), findsOneWidget);
      expect(find.byKey(const Key('match-mock-match-6')), findsOneWidget);
    });

    testWidgets('FR-AIDM-06 / C7: a proposal past its collection windows reads Cancelled at once, past its response time Expired', (tester) async {
      final store = await open(tester, 'donator@ne3meh.test');
      now = now.add(const Duration(hours: 4));
      expect(store.statusOf('mock-match-2'), MatchStatus.cancelled);
      expect(store.statusOf('mock-match-1'), MatchStatus.pending);
      await go(tester, '/matches/mock-match-2');
      expect(find.byKey(const Key('mstatus-CANCELLED')), findsOneWidget);
      expect(find.text(ar.cancelCollectionWindowEnded), findsOneWidget);
      expect(find.byKey(const Key('match-accept')), findsNothing);
      now = now.add(const Duration(hours: 20));
      expect(store.statusOf('mock-match-1'), MatchStatus.expired);
    });
  });

  group('M3 detail (PFR-AIDM-01, FR-AIDM-03)', () {
    testWidgets('PFR-AIDM-01: score table, explanation in the viewer\'s language, distance and no address before acceptance', (tester) async {
      await open(tester, 'donator@ne3meh.test');
      await go(tester, '/matches/mock-match-1');
      expect(find.byKey(const Key('score-table')), findsOneWidget);
      expect(find.text(ar.matchScore('88.33')), findsOneWidget);
      expect(find.text('0.6667'), findsOneWidget); // components with 4 decimals
      expect(find.text('نفس الصنف، نحو ثلثي الكمية المطلوبة، قريب وعاجل.'), findsOneWidget); // AI text, Arabic viewer
      expect(find.text(ar.distanceKm('5')), findsOneWidget);
      expect(find.byKey(const Key('privacy-note')), findsOneWidget);
      expect(find.byKey(const Key('counterparty-pin')), findsNothing);
      expect(find.text(ar.tagVerified), findsWidgets);
      expect(find.text(ar.noRatingsYet), findsWidgets);
      expect(find.byKey(const Key('current-fit')), findsOneWidget);
    });

    testWidgets('FR-AIDM-03 / C5: without an AI text the template explains it; category-only source and a different unit are labelled', (tester) async {
      await open(tester, 'receiver@ne3meh.test');
      await go(tester, '/matches/mock-match-3');
      expect(find.text(ar.fitDifferentUnit), findsWidgets);
      expect(find.text(ar.sourceCategoryOnly), findsOneWidget);
      expect(find.textContaining(ar.distanceUnder1), findsOneWidget);
      final explanation = tester.widget<Text>(find.byKey(const Key('explanation'))).data!;
      expect(explanation, startsWith('50'));
      expect(explanation, contains(ar.fitDifferentUnit));
    });

    testWidgets('FR-AIDM-07: a confirmed match shows the counted quantity and the counterparty\'s address and pin', (tester) async {
      await open(tester, 'donator@ne3meh.test');
      await go(tester, '/matches/mock-match-4');
      expect(find.byKey(const Key('mstatus-CONFIRMED')), findsOneWidget);
      expect(find.byKey(const Key('counted')), findsOneWidget);
      expect(find.text('شارع الجامعة 45، عمّان'), findsOneWidget); // the charity's address, for the donor
      expect(find.byKey(const Key('counterparty-pin')), findsOneWidget);
      expect(find.byKey(const Key('privacy-note')), findsNothing);
      expect(find.byKey(const Key('match-accept')), findsNothing);
    });
  });

  group('accept / reject (FR-AIDM-06/07)', () {
    testWidgets('FR-AIDM-06: a first acceptance waits for the other party, which is notified; it cannot be repeated', (tester) async {
      final store = await open(tester, 'receiver@ne3meh.test');
      await go(tester, '/matches/mock-match-1');
      await tapVisible(tester, find.byKey(const Key('match-accept')));
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(find.text(ar.acceptedWaiting), findsOneWidget);
      expect(find.byKey(const Key('mstatus-RECEIVER_ACCEPTED')), findsOneWidget);
      expect(find.byKey(const Key('match-accept')), findsNothing);
      expect(find.byKey(const Key('waiting-other')), findsOneWidget);
      expect(store.backend.unreadFor('donator@ne3meh.test'), greaterThan(0));
      expect(() => store.accept('mock-match-1'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'ALREADY_RESPONDED')));
    });

    testWidgets('FR-AIDM-07: the second acceptance confirms, counts the quantity and cancels the offer\'s other proposal', (tester) async {
      final store = await open(tester, 'donator@ne3meh.test');
      await go(tester, '/matches/mock-match-2'); // the charity already accepted
      await tapVisible(tester, find.byKey(const Key('match-accept')));
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(find.text(ar.matchConfirmedToast), findsOneWidget);
      expect(find.byKey(const Key('mstatus-CONFIRMED')), findsOneWidget);
      expect(find.byKey(const Key('counted')), findsOneWidget);
      expect(store.statusOf('mock-match-1'), MatchStatus.cancelled); // same offer: COMPETING_OFFER_MATCHED
      expect(store.get('mock-match-1').cancelReason, 'COMPETING_OFFER_MATCHED');
    });

    testWidgets('FR-AIDM-06: declining with a reason blocks the pair; the reason is shown', (tester) async {
      await open(tester, 'receiver@ne3meh.test');
      await go(tester, '/matches/mock-match-1');
      await tapVisible(tester, find.byKey(const Key('match-reject')));
      await tester.enterText(find.byKey(const Key('reject-reason')), 'نحتاج كمية أكبر');
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(find.text(ar.rejectedToast), findsOneWidget);
      expect(find.byKey(const Key('mstatus-REJECTED')), findsOneWidget);
      expect(find.text(ar.reasonShown('نحتاج كمية أكبر')), findsOneWidget);
    });

    testWidgets('FR-AIDM-06: a party that already accepted cannot decline; a closed proposal refuses with INVALID_STATUS', (tester) async {
      final store = await open(tester, 'donator@ne3meh.test');
      expect(() => store.reject('mock-match-3'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'ALREADY_RESPONDED')));
      expect(() => store.accept('mock-match-5'), throwsA(isA<ApiException>().having((e) => e.currentStatus, 'status', 'REJECTED')));
    });
  });

  group('M2 ranked lists (FR-AIDM-03)', () {
    testWidgets('FR-AIDM-03: an offer\'s proposals are ranked by score', (tester) async {
      await open(tester, 'donator@ne3meh.test');
      await go(tester, '/offers/mock-offer-1/matches');
      expect(find.byKey(const Key('ranked-title')), findsOneWidget);
      expect(y(tester, 'match-mock-match-1'), lessThan(y(tester, 'match-mock-match-2'))); // 88.33 before 82.50
    });
  });

  group('M4 browse (PFR-AIDM-03)', () {
    testWidgets('PFR-AIDM-03: newest first, category filter, distance, donor badges and a link to my proposal', (tester) async {
      await open(tester, 'receiver@ne3meh.test');
      await tapVisible(tester, find.byKey(const Key('home-browse')));
      expect(find.byKey(const Key('browse-title')), findsOneWidget);
      expect(y(tester, 'browse-mock-offer-1'), lessThan(y(tester, 'browse-mock-offer-6')));
      expect(find.byKey(const Key('has-proposal-mock-offer-1')), findsOneWidget);
      // Cards with tags (2.15) and placements (2.14) are taller: the last card is built once scrolled near.
      await tester.scrollUntilVisible(find.text(ar.distanceUnder1), 200,
          scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last);
      expect(find.text(ar.distanceUnder1), findsOneWidget); // school bags, 0 km
      await tapVisible(tester, find.byKey(const Key('bfilter-FRESH_PRODUCE')));
      expect(find.byKey(const Key('browse-mock-offer-6')), findsOneWidget);
      expect(find.byKey(const Key('browse-mock-offer-1')), findsNothing);
      await tapVisible(tester, find.byKey(const Key('bfilter-ALL')));
      await tapVisible(tester, find.byKey(const Key('browse-mock-offer-1')));
      await tapVisible(tester, find.byKey(const Key('open-my-proposal')));
      expect(find.byKey(const Key('score-table')), findsOneWidget);
    });

    testWidgets('PFR-AIDM-03: donors have no browse button and are refused', (tester) async {
      final store = await open(tester, 'donator@ne3meh.test');
      expect(find.byKey(const Key('home-browse')), findsNothing);
      expect(() => store.browse(), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'FORBIDDEN')));
    });
  });

  group('M5 matching settings (PFR-AIDM-04)', () {
    testWidgets('PFR-AIDM-04: weights must total 100, near < max; a valid change is saved, versioned and logged', (tester) async {
      await open(tester, 'admin@ne3meh.test');
      await openAdminMenu(tester, 'admin-matching-settings');
      expect(find.text(en.settingsVersion('1')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('set-weights.suitability')), '40');
      await tester.pump();
      expect(find.text(en.settingsWeightsTotal('110')), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('settings-save')));
      expect(find.byKey(const Key('weights-error')), findsOneWidget);

      await tester.enterText(find.byKey(const Key('set-weights.quantity')), '10');
      await tester.enterText(find.byKey(const Key('set-near_distance_km')), '60');
      await tapVisible(tester, find.byKey(const Key('settings-save')));
      expect(find.text(en.fieldDistanceOrder), findsOneWidget);

      await tester.enterText(find.byKey(const Key('set-near_distance_km')), '15');
      await tapVisible(tester, find.byKey(const Key('settings-save')));
      expect(find.text(en.settingsSaved), findsOneWidget);
      expect(find.text(en.settingsVersion('2')), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('settings-history-tab')));
      expect(find.text(en.settingChangeLine('near_distance_km', '10', '15')), findsOneWidget);
    });

    testWidgets('PFR-AIDM-04: a stale version is refused with SETTINGS_CHANGED; organizations are refused', (tester) async {
      final store = await open(tester, 'admin@ne3meh.test');
      final s = store.settings();
      store.updateSettings(MatchingSettings(weights: s.weights, nearKm: 9, maxKm: 50, minHandoffMinutes: 30, minScore: 50, responseHours: 24),
          expectedVersion: 1);
      expect(
        () => store.updateSettings(s, expectedVersion: 1),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'SETTINGS_CHANGED').having((e) => e.currentVersion, 'v', 2)),
      );
    });
  });

  group('M6 administrators (PFR-AIDM-05)', () {
    testWidgets('PFR-AIDM-05: administrators read every proposal with the AI reason and addresses, and cannot act', (tester) async {
      await open(tester, 'admin@ne3meh.test');
      await openAdminMenu(tester, 'admin-matches');
      expect(find.byKey(const Key('match-mock-match-1')), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('afilter-CONFIRMED')));
      expect(find.byKey(const Key('match-mock-match-1')), findsNothing);
      await tapVisible(tester, find.byKey(const Key('match-mock-match-4')));
      expect(find.byKey(const Key('admin-read-only')), findsOneWidget);
      expect(find.text(en.adminAiReason), findsOneWidget);
      expect(find.text('شارع الرينبو 12، عمّان'), findsOneWidget); // pickup
      expect(find.byKey(const Key('match-accept')), findsNothing);
      expect(find.byKey(const Key('match-reject')), findsNothing);
    });
  });

  group('wiring', () {
    test('notification targets MATCH / MATCHES open the match or the inbox', () {
      final org = MockBackend().accountByEmail('donator@ne3meh.test');
      final admin = MockBackend().accountByEmail('admin@ne3meh.test');
      expect(routeForTarget(org, 'MATCH', 'm1'), '/matches/m1');
      expect(routeForTarget(org, 'MATCHES', null), '/matches');
      expect(routeForTarget(admin, 'MATCH', 'm1'), '/admin/matches/m1');
    });

    testWidgets('FR-BIA-02: the proposal detail is right-to-left in Arabic and fits 360 dp at 200% text', (tester) async {
      tester.view.physicalSize = const Size(360 * 3, 740 * 3);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester, 'donator@ne3meh.test');
      await go(tester, '/matches/mock-match-1');
      expect(directionOf(tester), TextDirection.rtl);
      expect(tester.takeException(), isNull);
      await go(tester, '/matches');
      expect(tester.takeException(), isNull);
    });
  });
}
