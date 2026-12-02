import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/features/am/data/mock_admin_store.dart';
import 'package:ne3meh/features/dcc/data/mock_donation_store.dart';
import 'package:ne3meh/features/ovam/data/mock_backend.dart';
import 'package:ne3meh/l10n/app_localizations.dart';

import 'helpers.dart';

/// Module 2.11 screens against the MockRepository (STEP 3). The admin account uses English.
void main() {
  setUpAll(initDates);

  late AppLocalizations en;
  setUpAll(() async {
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  final nowUtc = DateTime.utc(2026, 11, 28, 6);

  Future<MockAdminStore> open(WidgetTester tester, {String email = 'admin@ne3meh.test'}) async {
    final backend = MockBackend(clock: () => nowUtc);
    final donations = MockDonationStore(backend);
    final store = MockAdminStore(backend, donations);
    await pumpApp(tester, backend: backend, donations: donations, administration: store);
    await logIn(tester, email);
    return store;
  }

  Future<void> go(WidgetTester tester, String path) async {
    GoRouter.of(tester.element(find.byType(Scaffold).first)).push(path);
    await tester.pumpAndSettle();
  }

  testWidgets('FR-AM-01: the administrator home shows live counts, Under Review with age and the last actions; the menu links it',
      (tester) async {
    await open(tester);
    await openAdminMenu(tester, 'admin-home');
    expect(find.byKey(const Key('admin-home-title')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('dash-registrations')), matching: find.text('3')), findsOneWidget); // 3 pending in the mock
    expect(find.descendant(of: find.byKey(const Key('dash-reports')), matching: find.text('2')), findsOneWidget);
    expect(find.byKey(const Key('dash-ur-mock-donation-4')), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const Key('action-mock-action-a')), 200,
        scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last);
    expect(find.text('ACCOUNT_APPROVED'), findsOneWidget);
  });

  testWidgets('FR-AM-01/06: organization search by name (any case), filtered by category, opens the 2.1 account page', (tester) async {
    await open(tester);
    await go(tester, '/admin/home');
    await tester.enterText(find.byKey(const Key('org-search')), 'amman');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('org-result-mock-4')), findsOneWidget); // "Amman Model School"
    await tapVisible(tester, find.byKey(const Key('search-cat-CHARITY')));
    expect(find.byKey(const Key('org-result-mock-4')), findsNothing);
    await tester.enterText(find.byKey(const Key('org-search-field')), 'الخير');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tapVisible(tester, find.byKey(const Key('org-result-mock-3')));
    expect(find.byKey(const Key('account-status')), findsOneWidget);
  });

  testWidgets('FR-AM-02/03: a donation report — notes, investigate, resolve with required text; reporter and other party notified',
      (tester) async {
    final store = await open(tester);
    await openAdminMenu(tester, 'admin-reports');
    await tapVisible(tester, find.byKey(const Key('rep-type-DONATION')));
    expect(find.byKey(const Key('rep-mock-report-r1')), findsNothing);
    await tapVisible(tester, find.byKey(const Key('rep-mock-report-d1')));
    expect(find.byKey(const Key('report-open-donation')), findsOneWidget);
    expect(find.byKey(const Key('party-mock-2')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('note-input')), 'Called the donor.');
    await tapVisible(tester, find.byKey(const Key('note-add')));
    expect(find.text('Called the donor.'), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('report-investigate')));
    expect(store.reportStatus('mock-report-d1'), 'UNDER_INVESTIGATION');
    await tester.pump(const Duration(seconds: 5)); // let the toast go: it covers the bottom of this short page
    await tester.pumpAndSettle();
    await tapVisible(tester, find.byKey(const Key('report-resolve')));
    await tapVisible(tester, find.byKey(const Key('dialog-confirm'))); // no text
    expect(store.reportStatus('mock-report-d1'), 'UNDER_INVESTIGATION');
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.byKey(const Key('report-resolve')));
    await tester.enterText(find.byKey(const Key('resolution-text')), 'The donor delivers tomorrow at 10:00.');
    await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
    expect(find.byKey(const Key('report-resolution')), findsOneWidget);
    expect(store.backend.unreadFor('donator@ne3meh.test'), greaterThan(0));
    expect(store.backend.unreadFor('receiver@ne3meh.test'), greaterThan(0));
    expect(() => store.investigate('mock-report-d1'), throwsA(isA<ApiException>().having((e) => e.currentStatus, 's', 'RESOLVED')));
  });

  testWidgets('FR-AM-02: a review report opens the linked review and the 2.13 moderation', (tester) async {
    await open(tester);
    await go(tester, '/admin/reports/mock-report-r1');
    expect(find.byKey(const Key('review-mock-review-c')), findsOneWidget);
    expect(find.byKey(const Key('report-moderate')), findsOneWidget);
    expect(find.byKey(const Key('note-mock-note-0')), findsOneWidget);
  });

  testWidgets('FR-AM-04: every administrator write is in the action log, filterable by action', (tester) async {
    final store = await open(tester);
    store.resolve('mock-report-d1', 'Done.');
    await openAdminMenu(tester, 'admin-action-log');
    expect(find.text('REPORT_RESOLVED'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('action-filter')), 'placement');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('REPORT_RESOLVED'), findsNothing);
    expect(find.text('PLACEMENT_CREATED'), findsOneWidget);
  });

  testWidgets('FR-AM-05: monitoring for a period', (tester) async {
    await open(tester);
    await openAdminMenu(tester, 'admin-monitoring');
    expect(find.descendant(of: find.byKey(const Key('mon-rate')), matching: find.text('60%')), findsOneWidget);
    expect(find.byKey(const Key('mon-reg-BUSINESS')), findsOneWidget);
  });

  testWidgets('Part I §6: change a reminder setting — version-checked, logged with old and new values; weights must total 100',
      (tester) async {
    final store = await open(tester);
    await openAdminMenu(tester, 'admin-settings');
    expect(find.byKey(const Key('settings-fixed')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('set-collection_reminder_first_hours')), '12');
    await tapVisible(tester, find.byKey(const Key('settings-save')));
    expect(find.text(en.amSettingsSaved), findsOneWidget);
    expect(store.settings().values['collection_reminder_first_hours'], 12);
    expect(find.byKey(const Key('history-v2')), findsOneWidget);
    expect(find.textContaining('24 → 12'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('set-weight_rating')), '30');
    await tapVisible(tester, find.byKey(const Key('settings-save')));
    expect(find.text(en.amWeightsTotal), findsOneWidget);
    final values = store.settings().values;
    expect(() => store.updateSettings(values, 'MONTHLY', expectedVersion: 1),
        throwsA(isA<ApiException>().having((e) => e.code, 'c', 'SETTINGS_CHANGED')));
  });

  testWidgets('FR-AM-01: organizations cannot reach the administrator screens', (tester) async {
    final store = await open(tester, email: 'receiver@ne3meh.test');
    expect(() => store.dashboard(), throwsA(isA<ApiException>().having((e) => e.code, 'c', 'FORBIDDEN')));
  });

  testWidgets('FR-BIA-02: the administrator home and settings fit 360 dp at 200% text', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 740 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester);
    await go(tester, '/admin/home');
    expect(tester.takeException(), isNull);
    await go(tester, '/admin/settings');
    expect(tester.takeException(), isNull);
    await go(tester, '/admin/reports/mock-report-d1');
    expect(tester.takeException(), isNull);
  });
}
