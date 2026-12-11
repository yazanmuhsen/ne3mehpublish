import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/features/aidm/data/mock_match_store.dart';
import 'package:ne3meh/features/auth/data/models.dart';
import 'package:ne3meh/features/ora/data/mock_recognition_store.dart';
import 'package:ne3meh/features/ora/data/models.dart';
import 'package:ne3meh/features/ovam/data/mock_backend.dart';
import 'package:ne3meh/l10n/app_localizations.dart';

import 'helpers.dart';

/// Module 2.14 screens against the MockRepository (STEP 3). The clock is 2026-12-01 09:00 in Amman.
void main() {
  setUpAll(initDates);

  late AppLocalizations ar;
  late AppLocalizations en;
  setUpAll(() async {
    ar = await AppLocalizations.delegate.load(const Locale('ar'));
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  final nowUtc = DateTime.utc(2026, 12, 1, 6);
  final today = DateTime(2026, 12, 1);

  Future<MockRecognitionStore> open(WidgetTester tester, String email, {List<DateTime>? picks}) async {
    final backend = MockBackend(clock: () => nowUtc);
    final matches = MockMatchStore(backend);
    final store = MockRecognitionStore(backend, matches: matches);
    final queue = [...?picks];
    await pumpApp(tester, backend: backend, matches: matches, recognition: store,
        datePicker: picks == null ? null : (context, {required initial, required first, required last}) async => queue.removeAt(0));
    await logIn(tester, email);
    return store;
  }

  Future<void> go(WidgetTester tester, String path) async {
    GoRouter.of(tester.element(find.byType(Scaffold).first)).push(path);
    await tester.pumpAndSettle();
  }

  void as(MockRecognitionStore store, String email) => store.backend.login(email, MockBackend.password);

  PlacementInput input(String org, {PlacementLabel label = PlacementLabel.featured, int startIn = 0, int days = 6}) => PlacementInput(
      organizationId: org, label: label, startDate: today.add(Duration(days: startIn)), endDate: today.add(Duration(days: startIn + days)));

  group('top donors (FR-ORA-01/02/08)', () {
    testWidgets('FR-ORA-02: an Approved organization opens the top donors of this month; score and the figures behind it', (tester) async {
      await open(tester, 'receiver@ne3meh.test');
      await tester.scrollUntilVisible(find.byKey(const Key('home-top-donors')), 200);
      await tapVisible(tester, find.byKey(const Key('home-top-donors')));
      expect(find.byKey(const Key('top-donors-title')), findsOneWidget);
      expect(find.text(ar.rankingScore('91')), findsOneWidget);
      expect(find.byKey(const Key('rank-mock-2')), findsOneWidget);
      expect(find.text(ar.rankingCharities('3')), findsOneWidget); // distinct charities (FR-ORA-01)
      expect(find.text(ar.noRatings), findsOneWidget); // no rating counts as 0 (FR-ORA-08)
      await tapVisible(tester, find.byKey(const Key('period-QUARTER')));
      expect(find.byKey(const Key('ranking-period')), findsOneWidget);
    });

    testWidgets('FR-ORA-02: a custom period uses the two chosen dates; the end is capped at today', (tester) async {
      final store = await open(tester, 'donator@ne3meh.test', picks: [DateTime(2026, 11, 1), DateTime(2026, 11, 30)]);
      await go(tester, '/recognition');
      await tapVisible(tester, find.byKey(const Key('period-CUSTOM')));
      final custom = store.topContributors(RankingPeriod.custom, from: DateTime(2026, 11, 1), to: DateTime(2026, 11, 30));
      expect((custom.from, custom.to), (DateTime(2026, 11, 1), DateTime(2026, 11, 30)));
      expect(store.topContributors(RankingPeriod.year).to, today);
      expect(() => store.topContributors(RankingPeriod.custom, from: DateTime(2026, 11, 30), to: DateTime(2026, 11, 1)),
          throwsA(isA<ApiException>().having((e) => e.fields.single.field, 'field', 'to')));
    });
  });

  group('placements shown (FR-ORA-04/06/07)', () {
    testWidgets('FR-ORA-04: an active placement shows on every Approved account\'s home and in the Receiver browse slot', (tester) async {
      await open(tester, 'receiver@ne3meh.test');
      expect(find.byKey(const Key('placement-mock-placement-0')), findsOneWidget);
      expect(find.text(ar.placementFeatured), findsWidgets);
      await tester.scrollUntilVisible(find.byKey(const Key('home-browse')), 200);
      await tapVisible(tester, find.byKey(const Key('home-browse')));
      expect(find.byKey(const Key('featured-slot')), findsOneWidget);
      expect(find.byKey(const Key('placement-mock-placement-0')), findsOneWidget);
    });

    testWidgets('FR-ORA-04: a Volunteer Provider sees it too; Sponsored is labeled "Sponsored" (FR-ORA-07)', (tester) async {
      final store = await open(tester, 'school@ne3meh.test');
      expect(find.byKey(const Key('placement-mock-placement-0')), findsOneWidget);
      as(store, 'admin@ne3meh.test');
      final s = store.createPlacement(input('mock-4', label: PlacementLabel.sponsored));
      as(store, 'school@ne3meh.test');
      expect(store.activePlacements().map((p) => (p.id, p.label)), contains((s.id, PlacementLabel.sponsored)));
      expect(store.activePlacements().first.label, PlacementLabel.featured); // Featured first
    });

    testWidgets('FR-ORA-06: hidden while the organization is restricted; ends automatically after its end date', (tester) async {
      final store = await open(tester, 'receiver@ne3meh.test');
      store.backend.setStatus('donator@ne3meh.test', AccountStatus.suspended);
      expect(store.activePlacements(), isEmpty);
      store.backend.setStatus('donator@ne3meh.test', AccountStatus.approved);
      expect(store.activePlacements(), hasLength(1));
      var clock = nowUtc;
      final later = MockRecognitionStore(MockBackend(clock: () => clock));
      later.backend.login('receiver@ne3meh.test', MockBackend.password);
      expect(later.activePlacements(), hasLength(1));
      clock = nowUtc.add(const Duration(days: 6));
      expect(later.activePlacements(), isEmpty); // ended yesterday: no job needed (GR-09)
    });
  });

  group('administrators (FR-ORA-03/06/09)', () {
    testWidgets('FR-ORA-09: "Feature" on a suggestion opens the form prefilled; saving shows it on home and browse', (tester) async {
      final store = await open(tester, 'admin@ne3meh.test');
      store.removePlacement('mock-placement-0');
      await go(tester, '/admin/placements');
      expect(find.byKey(const Key('suggestions-panel')), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('feature-mock-2')));
      expect(find.text('مطعم الياسمين'), findsWidgets); // prefilled organization
      await tapVisible(tester, find.byKey(const Key('placement-save')));
      expect(find.text(en.placementSaved), findsOneWidget);
      expect(store.placementCount, 1);
      as(store, 'receiver@ne3meh.test');
      expect(store.activePlacements().single.organization.id, 'mock-2');
    });

    testWidgets('FR-ORA-06: at most 5 active — a 6th is refused on any day of its range', (tester) async {
      final store = await open(tester, 'admin@ne3meh.test');
      for (var i = 0; i < 4; i++) {
        store.createPlacement(input('mock-2', startIn: 1));
      }
      expect(() => store.createPlacement(input('mock-2', startIn: 3)), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'LIMIT_REACHED')));
      expect(store.createPlacement(input('mock-2', startIn: 8, days: 2)).label, PlacementLabel.featured); // after the others end
    });

    testWidgets('FR-ORA-03/06: rules — Approved organization, Featured only for Donators, no past start, end after start', (tester) async {
      final store = await open(tester, 'admin@ne3meh.test');
      expect(() => store.createPlacement(input('mock-3')),
          throwsA(isA<ApiException>().having((e) => e.fields.single.field, 'field', 'organization_id'))); // a charity
      expect(store.createPlacement(input('mock-3', label: PlacementLabel.sponsored)).label, PlacementLabel.sponsored);
      expect(() => store.createPlacement(input('mock-7', label: PlacementLabel.sponsored)),
          throwsA(isA<ApiException>().having((e) => e.currentStatus, 'status', 'PENDING')));
      expect(() => store.createPlacement(input('mock-2', startIn: -1)),
          throwsA(isA<ApiException>().having((e) => e.fields.single.field, 'field', 'start_date')));
      expect(() => store.createPlacement(PlacementInput(organizationId: 'mock-2', label: PlacementLabel.featured, startDate: today.add(const Duration(days: 3)),
          endDate: today.add(const Duration(days: 1)))), throwsA(isA<ApiException>().having((e) => e.fields.single.field, 'field', 'end_date')));
    });

    testWidgets('FR-ORA-06: edit needs the current version; remove stops it showing at once', (tester) async {
      final store = await open(tester, 'admin@ne3meh.test');
      final p = store.adminPlacements().items.single;
      final edited = store.updatePlacement(p.id, PlacementInput(label: PlacementLabel.sponsored, startDate: p.startDate,
          endDate: p.endDate.add(const Duration(days: 7)), expectedVersion: p.version));
      expect((edited.label, edited.version), (PlacementLabel.sponsored, 2));
      expect(() => store.updatePlacement(p.id, PlacementInput(label: PlacementLabel.featured, startDate: p.startDate, endDate: p.endDate,
          expectedVersion: 1)), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'PLACEMENT_CHANGED')));
      await go(tester, '/admin/placements');
      await tester.scrollUntilVisible(find.byKey(Key('placement-menu-${p.id}')), 300);
      await tapVisible(tester, find.byKey(Key('placement-menu-${p.id}')));
      await tester.tap(find.byKey(Key('placement-remove-${p.id}')));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(find.text(en.placementRemoved), findsOneWidget);
      as(store, 'receiver@ne3meh.test');
      expect(store.activePlacements(), isEmpty);
    });
  });

  testWidgets('FR-BIA-02: top donors and the home placements are RTL and fit 360 dp at 200% text', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 740 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, 'receiver@ne3meh.test');
    expect(directionOf(tester), TextDirection.rtl);
    expect(tester.takeException(), isNull);
    await go(tester, '/recognition');
    expect(tester.takeException(), isNull);
  });
}
