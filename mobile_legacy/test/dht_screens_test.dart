import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/features/dcc/data/mock_donation_store.dart';
import 'package:ne3meh/features/dcc/data/models.dart';
import 'package:ne3meh/features/dcm/providers/dcm_providers.dart' show DatePick;
import 'package:ne3meh/features/ovam/data/mock_backend.dart';
import 'package:ne3meh/l10n/app_localizations.dart';

import 'helpers.dart';

/// Module 2.9 screens against the MockRepository (STEP 3). Clock: 2026-11-28 09:00 in Amman (06:00 UTC).
void main() {
  setUpAll(initDates);

  late AppLocalizations ar;
  setUpAll(() async => ar = await AppLocalizations.delegate.load(const Locale('ar')));

  final nowUtc = DateTime.utc(2026, 11, 28, 6);

  DatePick dates(List<DateTime> answers) {
    final q = List.of(answers);
    return (context, {required initial, required first, required last}) async => q.isEmpty ? null : q.removeAt(0);
  }

  Future<MockDonationStore> open(WidgetTester tester, String email, {List<DateTime> picked = const []}) async {
    final backend = MockBackend(clock: () => nowUtc);
    final store = MockDonationStore(backend);
    await pumpApp(tester, backend: backend, donations: store, datePicker: dates(picked));
    await logIn(tester, email);
    return store;
  }

  double y(WidgetTester tester, String key) => tester.getTopLeft(find.byKey(Key(key))).dy;

  testWidgets('FR-DHT-02/04: Active is the default, newest confirmed first; the sort button reverses it', (tester) async {
    await open(tester, 'donator@ne3meh.test');
    await tapVisible(tester, find.byKey(const Key('home-donations')));
    expect(find.text(ar.historyTitle), findsOneWidget);
    expect(y(tester, 'donation-mock-match-4'), lessThan(y(tester, 'donation-mock-donation-2')));
    expect(find.byKey(const Key('donation-mock-donation-3')), findsNothing); // completed
    await tapVisible(tester, find.byKey(const Key('history-sort')));
    expect(y(tester, 'donation-mock-donation-2'), lessThan(y(tester, 'donation-mock-match-4')));
  });

  testWidgets('FR-DHT-04: category and confirmation-date filters combine with the view', (tester) async {
    await open(tester, 'donator@ne3meh.test', picked: [DateTime(2026, 11, 27)]);
    await tapVisible(tester, find.byKey(const Key('home-donations')));
    await tapVisible(tester, find.byKey(const Key('history-category')));
    await tapVisible(tester, find.byKey(const Key('hcat-PACKAGED_FOOD')));
    expect(find.byKey(const Key('donation-mock-donation-5')), findsOneWidget);
    expect(find.byKey(const Key('donation-mock-match-4')), findsNothing);
    await tapVisible(tester, find.byKey(const Key('history-from'))); // from 27 Nov: the milk (26 Nov) drops out
    expect(find.text(ar.historyEmptyFiltered), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('history-clear-dates')));
    expect(find.byKey(const Key('donation-mock-donation-5')), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('dview-COMPLETED')));
    expect(find.byKey(const Key('donation-mock-donation-3')), findsOneWidget); // completed rice, packaged food
  });

  testWidgets('FR-DHT-03: a completed donation opens its merged timeline', (tester) async {
    await open(tester, 'receiver@ne3meh.test');
    await tapVisible(tester, find.byKey(const Key('home-donations')));
    await tapVisible(tester, find.byKey(const Key('dview-COMPLETED')));
    await tapVisible(tester, find.byKey(const Key('donation-mock-donation-3')));
    await tapVisible(tester, find.byKey(const Key('donation-timeline')));
    expect(find.byKey(const Key('timeline-title')), findsOneWidget);
    expect(find.byKey(const Key('tl-0')), findsOneWidget);
    expect(find.textContaining(ar.timelineSourceMatch), findsWidgets);
  });

  testWidgets('FR-DHT-05: an administrator sees every donation', (tester) async {
    final store = await open(tester, 'admin@ne3meh.test');
    GoRouter.of(tester.element(find.byType(Scaffold).first)).push('/admin/donations');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('donation-mock-match-4')), findsOneWidget);
    expect(() => store.list(filters: HistoryFilters(from: DateTime(2026, 11, 28), to: DateTime(2026, 11, 1))),
        throwsA(isA<ApiException>().having((e) => e.fields.single.field, 'field', 'to')));
  });

  testWidgets('FR-BIA-02: the history screen is right-to-left in Arabic and fits 360 dp at 200% text', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 740 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, 'receiver@ne3meh.test');
    GoRouter.of(tester.element(find.byType(Scaffold).first)).push('/donations');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('history-sort')), findsOneWidget);
    expect(directionOf(tester), TextDirection.rtl);
    expect(tester.takeException(), isNull);
  });
}
