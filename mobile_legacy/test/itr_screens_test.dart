import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/features/dcm/data/models.dart' show OfferCategory;
import 'package:ne3meh/features/itr/data/mock_impact_store.dart';
import 'package:ne3meh/features/itr/data/models.dart';
import 'package:ne3meh/features/itr/widgets/impact_widgets.dart';
import 'package:ne3meh/features/ovam/data/mock_backend.dart';
import 'package:ne3meh/l10n/app_localizations.dart';

import 'helpers.dart';

/// Module 2.10 screens against the MockRepository (STEP 3). Clock: 2026-11-28 09:00 in Amman.
void main() {
  setUpAll(initDates);

  late AppLocalizations ar;
  late AppLocalizations en;
  setUpAll(() async {
    ar = await AppLocalizations.delegate.load(const Locale('ar'));
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  final nowUtc = DateTime.utc(2026, 11, 28, 6);
  final shared = <(String, String, int)>[];

  Future<MockImpactStore> open(WidgetTester tester, String email) async {
    shared.clear();
    final backend = MockBackend(clock: () => nowUtc);
    final store = MockImpactStore(backend);
    await pumpApp(tester, backend: backend, impact: store, share: (bytes, name, type) async => shared.add((name, type, bytes.length)));
    await logIn(tester, email);
    return store;
  }

  Future<void> go(WidgetTester tester, String path) async {
    GoRouter.of(tester.element(find.byType(Scaffold).first)).push(path);
    await tester.pumpAndSettle();
  }

  test('FR-ITR-02: the default period is the previous calendar month', () {
    expect(lastMonth(nowUtc), (DateTime(2026, 10, 1), DateTime(2026, 10, 31)));
    expect(lastMonth(DateTime.utc(2026, 1, 15, 9)), (DateTime(2025, 12, 1), DateTime(2025, 12, 31)));
  });

  testWidgets('FR-ITR-02/05: my impact for last month shows counts, Verified totals and Estimated figures with formula and factors',
      (tester) async {
    await open(tester, 'donator@ne3meh.test');
    await tester.scrollUntilVisible(find.byKey(const Key('home-impact')), 200);
    await tapVisible(tester, find.byKey(const Key('home-impact')));
    expect(find.byKey(const Key('impact-title')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('stat-completed')), matching: find.text('3')), findsOneWidget);
    expect(find.byKey(const Key('verified-KG-PACKAGED_FOOD')), findsOneWidget);
    expect(find.text(ar.labelVerified), findsWidgets);
    expect(find.byKey(const Key('estimate-MEALS-null')), findsOneWidget);
    expect(find.text(ar.labelEstimated), findsWidgets);
    expect(find.text(ar.impactFormula(ar.formulaMeals)), findsOneWidget);
  });

  testWidgets('FR-ITR-04 / D-32: exporting a PDF and a CSV hands the backend file to the phone\'s share sheet', (tester) async {
    await open(tester, 'donator@ne3meh.test');
    await go(tester, '/impact');
    await tapVisible(tester, find.byKey(const Key('export-pdf')));
    await tapVisible(tester, find.byKey(const Key('export-csv')));
    expect(shared.map((s) => (s.$1, s.$2)), [
      ('ne3meh-impact-2026-10-01-2026-10-31.pdf', 'application/pdf'),
      ('ne3meh-impact-2026-10-01-2026-10-31.csv', 'text/csv'),
    ]);
  });

  testWidgets('FR-ITR-03: the administrator overview shows accounts, offers, requests and the completion rate', (tester) async {
    await open(tester, 'admin@ne3meh.test');
    await openAdminMenu(tester, 'admin-impact');
    expect(find.byKey(const Key('overview-title')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('stat-rate')), matching: find.text('80.0%')), findsOneWidget);
    expect(find.byKey(const Key('acc-DONATOR-APPROVED')), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('export-pdf')));
    expect(shared.single.$2, 'application/pdf');
    expect(find.text(en.overviewTitle), findsOneWidget);
  });

  testWidgets('FR-ITR-05: administrators add a factor version; a duplicate is refused', (tester) async {
    final store = await open(tester, 'admin@ne3meh.test');
    await openAdminMenu(tester, 'admin-factors');
    expect(find.byKey(const Key('factor-mock-factor-1')), findsOneWidget);
    final input = FactorInput(kind: FactorKind.co2PerKg, name: 'CO2 bread', value: '2.5', unit: 'kg CO2/kg', source: 'FAO',
        effectiveDate: DateTime(2026, 11, 1));
    expect(() => store.addFactor(input), throwsA(isA<ApiException>().having((e) => e.fields.single.field, 'field', 'category')));
    final withCategory = FactorInput(kind: input.kind, name: input.name, value: input.value, unit: input.unit, source: input.source,
        effectiveDate: input.effectiveDate, category: OfferCategory.packagedFood);
    store.addFactor(withCategory);
    expect(() => store.addFactor(withCategory), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'ALREADY_EXISTS')));
  });

  testWidgets('FR-ITR-05: organizations can\'t open the factors or the overview', (tester) async {
    final store = await open(tester, 'receiver@ne3meh.test');
    expect(() => store.factors(), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'FORBIDDEN')));
    expect(() => store.overview(DateTime(2026, 10, 1), DateTime(2026, 10, 31)), throwsA(isA<ApiException>()));
    expect(() => store.createReport(platform: true, from: DateTime(2026, 10, 1), to: DateTime(2026, 10, 31), format: ReportFormat.pdf,
        clientRequestId: 'x'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'FORBIDDEN')));
  });

  testWidgets('FR-BIA-02: the impact screen is RTL and fits 360 dp at 200% text', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 740 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, 'donator@ne3meh.test');
    await go(tester, '/impact');
    expect(directionOf(tester), TextDirection.rtl);
    expect(tester.takeException(), isNull);
  });
}
