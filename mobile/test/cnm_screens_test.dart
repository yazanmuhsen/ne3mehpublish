import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ne3meh/core/router.dart';
import 'package:ne3meh/features/cnm/data/mock_request_store.dart';
import 'package:ne3meh/features/cnm/data/models.dart';
import 'package:ne3meh/features/cnm/data/request_rules.dart';
import 'package:ne3meh/features/dcm/data/models.dart';
import 'package:ne3meh/features/dcm/providers/dcm_providers.dart' show DatePick;
import 'package:ne3meh/features/ovam/data/mock_backend.dart';
import 'package:ne3meh/l10n/app_localizations.dart';

import 'helpers.dart';

/// Module 2.4 screens against the MockRepository (STEP 3). Test names carry the requirement IDs.
/// The clock is fixed: 2026-11-28 09:00 in Amman (06:00 UTC).
void main() {
  setUpAll(initDates);

  final nowUtc = DateTime.utc(2026, 11, 28, 6);
  final today = DateTime(2026, 11, 28);
  DateTime day(int n) => today.add(Duration(days: n));

  late AppLocalizations ar;
  setUpAll(() async => ar = await AppLocalizations.delegate.load(const Locale('ar')));

  DatePick dates(List<DateTime> answers) {
    final q = List.of(answers);
    return (context, {required initial, required first, required last}) async => q.isEmpty ? null : q.removeAt(0);
  }

  Future<(MockBackend, MockRequestStore)> open(WidgetTester tester, {List<DateTime> pickedDates = const []}) async {
    final backend = MockBackend(clock: () => nowUtc);
    final store = MockRequestStore(backend);
    await pumpApp(tester, backend: backend, requests: store, datePicker: dates(pickedDates));
    await logIn(tester, 'receiver@ne3meh.test'); // an Arabic Approved Receiver with a profile pin
    return (backend, store);
  }

  Future<void> choose(WidgetTester tester, String dropdownKey, String text) async {
    await tapVisible(tester, find.byKey(Key(dropdownKey)));
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Future<void> openRequest(WidgetTester tester, String id) async {
    await tapVisible(tester, find.byKey(const Key('home-my-requests')));
    await tapVisible(tester, find.byKey(Key('request-$id')));
  }

  String text(WidgetTester tester, String key) => (tester.widget<Text>(find.byKey(Key(key)))).data!;

  group('R2 create (FR-CNM-01, FR-CNM-02)', () {
    testWidgets('FR-CNM-01: a High-urgency request needs needed-by; once given it is published Open', (tester) async {
      final (_, store) = await open(tester, pickedDates: [day(5), day(3), day(2)]);
      final before = store.mine().total;
      await tapVisible(tester, find.byKey(const Key('home-new-request')));
      expect(find.text('شارع الجامعة 45، عمّان'), findsOneWidget); // location prefilled from the profile
      await fill(tester, ar.requestItemNameOptional, 'معلبات');
      await choose(tester, 'request-category', ar.catPackagedFood);
      await fill(tester, ar.offerQuantity, '12');
      await choose(tester, 'request-unit', ar.unitBoxes);
      await tapVisible(tester, find.byKey(const Key('urgency-HIGH')));
      await tapVisible(tester, find.byKey(const Key('request-submit')));
      expect(find.text(ar.fieldRequired), findsWidgets); // needed-by and open-until
      expect(store.mine().total, before); // nothing sent
      await tapVisible(tester, find.byKey(const Key('request-needed-by')));
      await tapVisible(tester, find.byKey(const Key('request-open-until')));
      await tapVisible(tester, find.byKey(const Key('radd-window')));
      await tapVisible(tester, find.byKey(const Key('req-fridge')));
      await tapVisible(tester, find.byKey(const Key('request-submit')));
      expect(find.text(ar.requestCreated), findsOneWidget);
      expect(find.byKey(const Key('rstatus-OPEN')), findsOneWidget);
      expect(text(tester, 'qty-requested'), contains('12'));
      expect(text(tester, 'qty-matched'), contains('0'));
      expect(text(tester, 'qty-remaining'), contains('12'));
      final item = store.mine().items.firstWhere((r) => r.itemName == 'معلبات');
      final r = store.request(item.id);
      expect(r.urgency, Urgency.high);
      expect(r.neededBy, day(5));
      expect(r.handling.refrigerated, isTrue);
      expect(r.windows, hasLength(1));
    });

    testWidgets('FR-CNM-02: open-until after needed-by is refused on the field', (tester) async {
      final (_, store) = await open(tester, pickedDates: [day(3), day(5), day(2)]);
      final before = store.mine().total;
      await tapVisible(tester, find.byKey(const Key('home-new-request')));
      await choose(tester, 'request-category', ar.catClothing);
      await fill(tester, ar.offerQuantity, '10');
      await choose(tester, 'request-unit', ar.unitPieces);
      await tapVisible(tester, find.byKey(const Key('request-needed-by')));
      await tapVisible(tester, find.byKey(const Key('request-open-until')));
      await tapVisible(tester, find.byKey(const Key('radd-window')));
      await tapVisible(tester, find.byKey(const Key('request-submit')));
      expect(find.text(ar.fieldOpenUntilAfterNeededBy), findsOneWidget);
      expect(store.mine().total, before);
    });

    testWidgets('FR-CNM-02: at least one collection window is required', (tester) async {
      final (_, store) = await open(tester, pickedDates: [day(3)]);
      final before = store.mine().total;
      await tapVisible(tester, find.byKey(const Key('home-new-request')));
      await choose(tester, 'request-category', ar.catClothing);
      await fill(tester, ar.offerQuantity, '10');
      await choose(tester, 'request-unit', ar.unitPieces);
      await tapVisible(tester, find.byKey(const Key('request-open-until')));
      await tapVisible(tester, find.byKey(const Key('request-submit')));
      expect(find.byKey(const Key('rwindows-error')), findsOneWidget);
      expect(store.mine().total, before);
    });
  });

  group('R1 / R3 list and detail (PFR-CNM-01)', () {
    testWidgets('PFR-CNM-01: the filter uses the effective status (open-until passed → Expired)', (tester) async {
      await open(tester);
      await tapVisible(tester, find.byKey(const Key('home-my-requests')));
      expect(find.byKey(const Key('request-mock-request-1')), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('rfilter-EXPIRED')));
      expect(find.byKey(const Key('request-mock-request-4')), findsOneWidget);
      expect(find.byKey(const Key('request-mock-request-1')), findsNothing);
      await tapVisible(tester, find.byKey(const Key('rfilter-OPEN')));
      expect(find.byKey(const Key('request-mock-request-4')), findsNothing);
      expect(find.byKey(const Key('request-mock-request-1')), findsOneWidget);
    });

    testWidgets('FR-CNM-04: detail shows requested / matched / remaining and the confirmed match', (tester) async {
      await open(tester);
      await openRequest(tester, 'mock-request-1');
      expect(text(tester, 'qty-requested'), contains('8'));
      expect(text(tester, 'qty-matched'), contains('6'));
      expect(text(tester, 'qty-remaining'), contains('2'));
      expect(find.byKey(const Key('ledger-mock-match-9')), findsOneWidget);
      expect(find.byKey(const Key('request-edit')), findsOneWidget);
      expect(find.byKey(const Key('request-close')), findsOneWidget);
    });

    testWidgets('FR-CNM-06 / T8: a request past open-until shows Expired at once with no actions', (tester) async {
      await open(tester);
      await tapVisible(tester, find.byKey(const Key('home-my-requests')));
      await tapVisible(tester, find.byKey(const Key('rfilter-EXPIRED')));
      await tapVisible(tester, find.byKey(const Key('request-mock-request-4')));
      expect(find.byKey(const Key('rstatus-EXPIRED')), findsOneWidget);
      expect(find.byKey(const Key('request-expired-note')), findsOneWidget);
      expect(find.byKey(const Key('request-edit')), findsNothing);
      expect(find.byKey(const Key('request-close')), findsNothing);
    });

    testWidgets('FR-CNM-03: a Matched request can be closed but not edited', (tester) async {
      await open(tester);
      await openRequest(tester, 'mock-request-2');
      expect(find.byKey(const Key('rstatus-MATCHED')), findsOneWidget);
      expect(find.byKey(const Key('request-edit')), findsNothing);
      expect(find.byKey(const Key('request-close')), findsOneWidget);
    });
  });

  group('R2 edit (FR-CNM-03)', () {
    testWidgets('AC-CNM-43: with a confirmed match item, category and unit are locked', (tester) async {
      await open(tester);
      await openRequest(tester, 'mock-request-1');
      await tapVisible(tester, find.byKey(const Key('request-edit')));
      expect(find.byKey(const Key('request-edit-warning')), findsOneWidget);
      expect(find.byKey(const Key('locked-note')), findsOneWidget);
      final unit = tester.widget<DropdownButtonFormField<OfferUnit>>(find.byKey(const Key('request-unit')));
      expect(unit.onChanged, isNull);
      final category = tester.widget<DropdownButtonFormField<OfferCategory>>(find.byKey(const Key('request-category')));
      expect(category.onChanged, isNull);
    });

    testWidgets('AC-CNM-46: quantity below the matched amount is refused', (tester) async {
      final (_, store) = await open(tester);
      await openRequest(tester, 'mock-request-1');
      await tapVisible(tester, find.byKey(const Key('request-edit')));
      await fill(tester, ar.offerQuantity, '5');
      await tapVisible(tester, find.byKey(const Key('request-submit')));
      expect(find.text(ar.fieldQuantityBelowMatched('6')), findsOneWidget);
      expect(store.request('mock-request-1').quantity, '8.00');
    });

    testWidgets('AC-CNM-49 / T3: quantity edited to the matched amount moves the request to Matched', (tester) async {
      final (_, store) = await open(tester);
      await openRequest(tester, 'mock-request-1');
      await tapVisible(tester, find.byKey(const Key('request-edit')));
      await fill(tester, ar.offerQuantity, '6');
      await tapVisible(tester, find.byKey(const Key('request-submit')));
      expect(find.byKey(const Key('rstatus-MATCHED')), findsOneWidget);
      expect(store.request('mock-request-1').status, RequestStatus.matched);
      expect(text(tester, 'qty-remaining'), contains('0'));
    });

    testWidgets('FR-CNM-03: editing the quantity saves and the history shows old → new', (tester) async {
      await open(tester);
      await openRequest(tester, 'mock-request-1');
      await tapVisible(tester, find.byKey(const Key('request-edit')));
      await fill(tester, ar.offerQuantity, '10');
      await tapVisible(tester, find.byKey(const Key('request-submit')));
      expect(find.text(ar.offerSaved), findsOneWidget);
      expect(text(tester, 'qty-remaining'), contains('4'));
      await tapVisible(tester, find.byKey(const Key('request-history')));
      expect(find.byKey(const Key('rchange-quantity')), findsOneWidget);
    });

    testWidgets('GR-08: a stale version shows "changed elsewhere" and reloads', (tester) async {
      final (_, store) = await open(tester);
      await openRequest(tester, 'mock-request-1');
      await tapVisible(tester, find.byKey(const Key('request-edit')));
      final current = store.request('mock-request-1').toInput();
      store.update('mock-request-1', 1, RequestInput(
        itemName: current.itemName, category: current.category, quantity: current.quantity, unit: current.unit,
        urgency: current.urgency, neededBy: current.neededBy, openUntil: current.openUntil, notes: 'من جهاز آخر',
        address: current.address, latitude: current.latitude, longitude: current.longitude, handling: current.handling,
        windows: current.windows,
      ));
      await fill(tester, ar.offerQuantity, '9');
      await tapVisible(tester, find.byKey(const Key('request-submit')));
      expect(find.text(ar.errorRequestChanged), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(find.text('من جهاز آخر'), findsOneWidget); // reloaded
      expect(store.request('mock-request-1').quantity, '8.00');
    });
  });

  group('R4 close (FR-CNM-05)', () {
    testWidgets('FR-CNM-05: a Matched request closes with an optional reason; the history keeps it', (tester) async {
      final (_, store) = await open(tester);
      await openRequest(tester, 'mock-request-2');
      await tapVisible(tester, find.byKey(const Key('request-close')));
      expect(find.text(ar.requestCloseWarning), findsOneWidget);
      final confirm = tester.widget<FilledButton>(find.descendant(of: find.byKey(const Key('reason-confirm')), matching: find.byType(FilledButton)));
      expect(confirm.onPressed, isNotNull); // the reason is optional
      await tester.enterText(find.byKey(const Key('reason-field')), 'اكتفينا');
      await tapVisible(tester, find.byKey(const Key('reason-confirm')));
      expect(find.text(ar.requestClosed), findsOneWidget);
      expect(find.byKey(const Key('rstatus-CLOSED')), findsOneWidget);
      expect(store.request('mock-request-2').status, RequestStatus.closed);
      expect(find.byKey(const Key('ledger-mock-match-3')), findsOneWidget); // the confirmed match continues
      await tapVisible(tester, find.byKey(const Key('request-history')));
      expect(find.textContaining('اكتفينا'), findsOneWidget);
    });

    testWidgets('FR-CNM-05: closing without a reason works', (tester) async {
      final (_, store) = await open(tester);
      await openRequest(tester, 'mock-request-1');
      await tapVisible(tester, find.byKey(const Key('request-close')));
      await tapVisible(tester, find.byKey(const Key('reason-confirm')));
      expect(store.request('mock-request-1').status, RequestStatus.closed);
      expect(find.byKey(const Key('request-close')), findsNothing);
    });
  });

  group('admin and routing', () {
    testWidgets('PFR-CNM-01: an administrator reads any request without actions', (tester) async {
      final backend = MockBackend(clock: () => nowUtc);
      final container = await pumpApp(tester, backend: backend, requests: MockRequestStore(backend));
      await logIn(tester, 'admin@ne3meh.test');
      container.read(routerProvider).go('/admin/requests/mock-request-1');
      await tester.pumpAndSettle();
      expect(find.text('أرز'), findsOneWidget);
      expect(find.byKey(const Key('request-edit')), findsNothing);
      expect(find.byKey(const Key('request-close')), findsNothing);
      await tapVisible(tester, find.byKey(const Key('request-history')));
      expect(find.byKey(const Key('rhistory-title')), findsOneWidget);
    });

    testWidgets('FR-BIA-02: the request form is right-to-left in Arabic and fits 360 dp at 200% text', (tester) async {
      tester.view.physicalSize = const Size(360 * 3, 740 * 3);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester);
      final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
      router.push('/requests/mock-request-1/edit');
      await tester.pumpAndSettle();
      expect(directionOf(tester), TextDirection.rtl);
      expect(tester.takeException(), isNull);
    });
  });

  group('rules (shared by the form and the mock)', () {
    test('FR-CNM-06: open-until itself is still Open; the day after is Expired', () {
      expect(effectiveRequestStatus(RequestStatus.open, today, nowUtc), RequestStatus.open);
      expect(effectiveRequestStatus(RequestStatus.open, day(-1), nowUtc), RequestStatus.expired);
      expect(effectiveRequestStatus(RequestStatus.matched, day(-1), nowUtc), RequestStatus.matched); // T8 is from Open only
      expect(effectiveRequestStatus(RequestStatus.closed, day(-1), nowUtc), RequestStatus.closed);
    });

    test('FR-CNM-02: a window after needed-by is refused', () {
      final input = RequestInput(
        category: OfferCategory.clothing, quantity: '5', unit: OfferUnit.pieces, urgency: Urgency.high,
        neededBy: day(3), openUntil: day(2), address: 'Amman', latitude: 31.9, longitude: 35.9,
        windows: [OfferWindow(date: day(4), start: '10:00', end: '11:00')],
      );
      expect(validateRequest(input, nowUtc: nowUtc)['collection_windows[0].date'], 'VALUE_OUT_OF_RANGE');
    });
  });
}
