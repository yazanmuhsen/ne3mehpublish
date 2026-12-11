import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ne3meh/core/router.dart';
import 'package:ne3meh/features/dcm/data/mock_offer_store.dart';
import 'package:ne3meh/features/dcm/data/models.dart';
import 'package:ne3meh/features/dcm/data/offer_rules.dart';
import 'package:ne3meh/features/dcm/providers/dcm_providers.dart' show DatePick;
import 'package:ne3meh/features/ovam/data/mock_backend.dart';
import 'package:ne3meh/features/ovam/data/models.dart' show PickedFile;
import 'package:ne3meh/l10n/app_localizations.dart';

import 'helpers.dart';

/// Module 2.2 screens against the MockRepository (STEP 3). Test names carry the requirement IDs.
/// The clock is fixed: 2026-11-28 09:00 in Amman (06:00 UTC).
void main() {
  setUpAll(initDates);

  final nowUtc = DateTime.utc(2026, 11, 28, 6);
  final today = DateTime(2026, 11, 28);
  DateTime day(int n) => today.add(Duration(days: n));

  late AppLocalizations ar;
  setUpAll(() async => ar = await AppLocalizations.delegate.load(const Locale('ar')));

  /// Date picker that answers from a queue (one date per tap on a date field).
  ({List<DateTime> queue, DatePick pick}) dates(List<DateTime> answers) {
    final q = List.of(answers);
    return (queue: q, pick: (context, {required initial, required first, required last}) async => q.isEmpty ? null : q.removeAt(0));
  }

  Future<(MockBackend, MockOfferStore)> open(WidgetTester tester, {List<DateTime> pickedDates = const [], FakePickers? pickers}) async {
    final backend = MockBackend(clock: () => nowUtc);
    final store = MockOfferStore(backend);
    await pumpApp(tester, backend: backend, offers: store, datePicker: dates(pickedDates).pick, pickers: pickers);
    await logIn(tester, 'donator@ne3meh.test'); // an Arabic Approved Donator with a profile pin
    return (backend, store);
  }

  Future<void> choose(WidgetTester tester, String dropdownKey, String text) async {
    await tapVisible(tester, find.byKey(Key(dropdownKey)));
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Future<void> fillFood(WidgetTester tester) async {
    await fill(tester, ar.offerItemName, 'وجبات أرز');
    await choose(tester, 'offer-category', ar.catCookedFood);
    await fill(tester, ar.offerQuantity, '40');
    await choose(tester, 'offer-unit', ar.unitPieces);
    await tapVisible(tester, find.byKey(const Key('offer-expiry')));
    await tapVisible(tester, find.byKey(const Key('offer-start')));
    await tapVisible(tester, find.byKey(const Key('offer-end')));
  }

  group('D2 create (FR-DCM-01..03)', () {
    testWidgets('FR-DCM-01: a Donator publishes an offer with two windows; it is Available', (tester) async {
      final (_, store) = await open(tester, pickedDates: [day(3), day(0), day(2), day(1), day(2)]);
      await tapVisible(tester, find.byKey(const Key('home-new-offer')));
      expect(find.text('شارع الرينبو 12، جبل عمّان'), findsOneWidget); // pickup prefilled from the profile (Part I §5)
      await fillFood(tester);
      await tapVisible(tester, find.byKey(const Key('add-window')));
      await tapVisible(tester, find.byKey(const Key('add-window')));
      await tapVisible(tester, find.byKey(const Key('offer-submit')));
      expect(find.text(ar.offerCreated), findsOneWidget);
      expect(find.byKey(const Key('status-AVAILABLE')), findsOneWidget);
      expect(find.text('وجبات أرز'), findsOneWidget);
      final mine = store.mine().items.where((o) => o.itemName == 'وجبات أرز').single;
      final offer = store.offer(mine.id);
      expect(offer.windows, hasLength(2));
      expect(offer.quantity, '40.00');
    });

    testWidgets('FR-DCM-02: nothing is sent while fields are invalid; each field says why', (tester) async {
      final (_, store) = await open(tester);
      final before = store.mine().total;
      await tapVisible(tester, find.byKey(const Key('home-new-offer')));
      await tapVisible(tester, find.byKey(const Key('offer-submit')));
      expect(find.text(ar.fieldRequired), findsWidgets);
      expect(find.byKey(const Key('windows-error')), findsOneWidget);
      expect(store.mine().total, before);
    });

    testWidgets('FR-DCM-02: pieces need a whole number', (tester) async {
      await open(tester);
      await tapVisible(tester, find.byKey(const Key('home-new-offer')));
      await choose(tester, 'offer-unit', ar.unitPieces);
      await fill(tester, ar.offerQuantity, '2.5');
      await tapVisible(tester, find.byKey(const Key('offer-submit')));
      expect(find.text(ar.fieldQuantityWhole), findsOneWidget);
    });

    testWidgets('Part I §5: overlapping windows are refused on the later window', (tester) async {
      await open(tester, pickedDates: [day(3), day(0), day(2), day(1), day(1)]);
      await tapVisible(tester, find.byKey(const Key('home-new-offer')));
      await fillFood(tester);
      await tapVisible(tester, find.byKey(const Key('add-window')));
      await tapVisible(tester, find.byKey(const Key('add-window'))); // same date, same 10:00–12:00
      await tapVisible(tester, find.byKey(const Key('offer-submit')));
      expect(find.text(ar.fieldWindowOverlap), findsOneWidget);
      expect(find.byKey(const Key('window-1-error')), findsOneWidget);
    });

    testWidgets('FR-DCM-02: food expiry in the past and end before start', (tester) async {
      await open(tester, pickedDates: [day(-1), day(2), day(1)]);
      await tapVisible(tester, find.byKey(const Key('home-new-offer')));
      await choose(tester, 'offer-category', ar.catFreshProduce);
      await tapVisible(tester, find.byKey(const Key('offer-expiry')));
      await tapVisible(tester, find.byKey(const Key('offer-start')));
      await tapVisible(tester, find.byKey(const Key('offer-end')));
      await tapVisible(tester, find.byKey(const Key('offer-submit')));
      expect(find.text(ar.fieldInPast), findsOneWidget);
      expect(find.text(ar.fieldEndNotBeforeStart), findsOneWidget);
    });
  });

  group('D1 list, D3 detail (PFR-DCM-01, FR-DCM-06)', () {
    testWidgets('PFR-DCM-01: own offers newest first; the filter uses the effective status', (tester) async {
      await open(tester);
      await tapVisible(tester, find.byKey(const Key('home-my-offers')));
      expect(find.byKey(const Key('offer-mock-offer-1')), findsOneWidget);
      expect(find.byKey(const Key('offer-mock-offer-2')), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('filter-EXPIRED')));
      expect(find.byKey(const Key('offer-mock-offer-2')), findsOneWidget); // stored AVAILABLE, end date passed
      expect(find.byKey(const Key('offer-mock-offer-1')), findsNothing);
      await tapVisible(tester, find.byKey(const Key('filter-AVAILABLE')));
      expect(find.byKey(const Key('offer-mock-offer-2')), findsNothing);
      expect(find.byKey(const Key('offer-mock-offer-1')), findsOneWidget);
    });

    testWidgets('AC-DCM-40: an offer past its end date shows Expired at once and cannot be edited', (tester) async {
      await open(tester);
      await tapVisible(tester, find.byKey(const Key('home-my-offers')));
      await tapVisible(tester, find.byKey(const Key('offer-mock-offer-2')));
      expect(find.byKey(const Key('status-EXPIRED')), findsOneWidget);
      expect(find.byKey(const Key('expired-note')), findsOneWidget);
      expect(find.byKey(const Key('offer-edit')), findsNothing);
      expect(find.byKey(const Key('offer-cancel')), findsNothing);
      expect(find.byKey(const Key('add-photo')), findsNothing);
    });

    testWidgets('PFR-DCM-01: detail shows windows, open-proposal count and allowed actions', (tester) async {
      await open(tester);
      await tapVisible(tester, find.byKey(const Key('home-my-offers')));
      await tapVisible(tester, find.byKey(const Key('offer-mock-offer-1')));
      expect(find.byKey(const Key('status-AVAILABLE')), findsOneWidget);
      expect(find.text('10:00 – 12:00'), findsOneWidget);
      expect(find.text(ar.offerOpenProposals('0')), findsOneWidget);
      expect(find.byKey(const Key('offer-edit')), findsOneWidget);
      expect(find.byKey(const Key('offer-cancel')), findsOneWidget);
    });
  });

  group('FR-DCM-04 edit and cancel', () {
    testWidgets('FR-DCM-04: editing the quantity saves and the history shows old → new', (tester) async {
      final (_, store) = await open(tester);
      await tapVisible(tester, find.byKey(const Key('home-my-offers')));
      await tapVisible(tester, find.byKey(const Key('offer-mock-offer-1')));
      await tapVisible(tester, find.byKey(const Key('offer-edit')));
      expect(find.byKey(const Key('edit-warning')), findsOneWidget); // saving cancels open proposals
      await fill(tester, ar.offerQuantity, '35');
      await tapVisible(tester, find.byKey(const Key('offer-submit')));
      expect(find.text(ar.offerSaved), findsOneWidget);
      expect(store.offer('mock-offer-1').quantity, '35.00');
      expect(store.offer('mock-offer-1').version, 2);
      await tapVisible(tester, find.byKey(const Key('offer-history')));
      expect(find.text(ar.historyChange(ar.offerQuantity, '40.00', '35.00')), findsOneWidget);
    });

    testWidgets('GR-08: saving without changes changes nothing', (tester) async {
      final (_, store) = await open(tester);
      await tapVisible(tester, find.byKey(const Key('home-my-offers')));
      await tapVisible(tester, find.byKey(const Key('offer-mock-offer-1')));
      await tapVisible(tester, find.byKey(const Key('offer-edit')));
      await tapVisible(tester, find.byKey(const Key('offer-submit')));
      expect(find.text(ar.offerNoChanges), findsOneWidget);
      expect(store.offer('mock-offer-1').version, 1);
    });

    testWidgets('GR-08: a stale version shows "changed elsewhere" and reloads', (tester) async {
      final (_, store) = await open(tester);
      await tapVisible(tester, find.byKey(const Key('home-my-offers')));
      await tapVisible(tester, find.byKey(const Key('offer-mock-offer-1')));
      await tapVisible(tester, find.byKey(const Key('offer-edit')));
      // The same donor saves from another device meanwhile.
      store.update('mock-offer-1', 1, store.offer('mock-offer-1').toInput().copyNotes('من جهاز آخر'));
      await fill(tester, ar.offerQuantity, '30');
      await tapVisible(tester, find.byKey(const Key('offer-submit')));
      expect(find.text(ar.errorOfferChanged), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(find.text('من جهاز آخر'), findsOneWidget); // reloaded
      expect(store.offer('mock-offer-1').quantity, '40.00');
    });

    testWidgets('FR-DCM-04: cancel with an optional reason; the history keeps it', (tester) async {
      final (_, store) = await open(tester);
      await tapVisible(tester, find.byKey(const Key('home-my-offers')));
      await tapVisible(tester, find.byKey(const Key('offer-mock-offer-1')));
      await tapVisible(tester, find.byKey(const Key('offer-cancel')));
      expect(find.text(ar.offerCancelWarning), findsOneWidget);
      await tester.enterText(find.byKey(const Key('reason-field')), 'تم توزيعها');
      await tapVisible(tester, find.byKey(const Key('reason-confirm')));
      expect(find.text(ar.offerCancelled), findsOneWidget);
      expect(find.byKey(const Key('status-CANCELLED')), findsOneWidget);
      expect(store.offer('mock-offer-1').status, OfferStatus.cancelled);
      await tapVisible(tester, find.byKey(const Key('offer-history')));
      expect(find.textContaining('تم توزيعها'), findsOneWidget);
    });

    testWidgets('FR-DCM-04: a Matched offer can be cancelled (warning names the charity), not edited', (tester) async {
      await open(tester);
      await tapVisible(tester, find.byKey(const Key('home-my-offers')));
      await tapVisible(tester, find.byKey(const Key('offer-mock-offer-3')));
      expect(find.byKey(const Key('offer-edit')), findsNothing);
      await tapVisible(tester, find.byKey(const Key('offer-cancel')));
      expect(find.text(ar.offerCancelMatchedWarning), findsOneWidget);
      final confirm = tester.widget<FilledButton>(find.descendant(of: find.byKey(const Key('reason-confirm')), matching: find.byType(FilledButton)));
      expect(confirm.onPressed, isNotNull); // the reason is optional
    });
  });

  group('FR-DCM-07 photos', () {
    testWidgets('FR-DCM-07: add a photo, remove it with confirmation; 5 at most', (tester) async {
      final pickers = FakePickers()..nextFile = PickedFile(name: 'p.png', bytes: MockBackend.samplePng);
      final (_, store) = await open(tester, pickers: pickers);
      await tapVisible(tester, find.byKey(const Key('home-my-offers')));
      await tapVisible(tester, find.byKey(const Key('offer-mock-offer-1')));
      await tapVisible(tester, find.byKey(const Key('add-photo')));
      expect(find.text(ar.offerPhotoAdded), findsOneWidget);
      expect(store.offer('mock-offer-1').photos, hasLength(1));
      expect(store.offer('mock-offer-1').version, 1); // photos do not change the version
      for (var i = 0; i < 4; i++) {
        await tapVisible(tester, find.byKey(const Key('add-photo')));
      }
      expect(find.byKey(const Key('add-photo')), findsNothing); // 5/5
      final first = store.offer('mock-offer-1').photos.first.id;
      await tapVisible(tester, find.byKey(Key('remove-photo-$first')));
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(store.offer('mock-offer-1').photos, hasLength(4));
    });

    testWidgets('FR-DCM-07: a PDF is refused as a photo', (tester) async {
      final (_, store) = await open(tester); // the default fake file is a PDF
      await tapVisible(tester, find.byKey(const Key('home-my-offers')));
      await tapVisible(tester, find.byKey(const Key('offer-mock-offer-1')));
      await tapVisible(tester, find.byKey(const Key('add-photo')));
      expect(store.offer('mock-offer-1').photos, isEmpty);
    });
  });

  group('admin and routing', () {
    testWidgets('PFR-DCM-01: an administrator reads any offer, including pickup, without actions', (tester) async {
      final backend = MockBackend(clock: () => nowUtc);
      final container = await pumpApp(tester, backend: backend, offers: MockOfferStore(backend));
      await logIn(tester, 'admin@ne3meh.test');
      container.read(routerProvider).go('/admin/offers/mock-offer-1');
      await tester.pumpAndSettle();
      expect(find.text('وجبات أرز ودجاج'), findsOneWidget);
      expect(find.text('شارع الرينبو 12، جبل عمّان'), findsOneWidget);
      expect(find.byKey(const Key('offer-edit')), findsNothing);
      expect(find.byKey(const Key('offer-cancel')), findsNothing);
      await tapVisible(tester, find.byKey(const Key('offer-history')));
      expect(find.byKey(const Key('history-title')), findsOneWidget);
    });

    testWidgets('FR-BIA-02: the offer form is right-to-left in Arabic and fits 360 dp at 200% text', (tester) async {
      tester.view.physicalSize = const Size(360 * 3, 740 * 3);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester);
      final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
      router.push('/offers/mock-offer-1/edit');
      await tester.pumpAndSettle();
      expect(directionOf(tester), TextDirection.rtl);
      expect(tester.takeException(), isNull);
    });
  });

  group('rules (shared by the form and the mock)', () {
    test('GR-09: the end date itself is still available; the day after is expired', () {
      expect(effectiveStatus(OfferStatus.available, today, nowUtc), OfferStatus.available);
      expect(effectiveStatus(OfferStatus.available, day(-1), nowUtc), OfferStatus.expired);
      expect(effectiveStatus(OfferStatus.matched, day(-1), nowUtc), OfferStatus.matched);
    });

    test('Part I §5: touching windows are allowed; an unchanged ended window is kept', () {
      final base = OfferInput(
        itemName: 'Blankets', category: OfferCategory.clothing, quantity: '5', unit: OfferUnit.pieces,
        availabilityStart: day(-1), availabilityEnd: day(2), pickupAddress: 'Amman', pickupLatitude: 31.9, pickupLongitude: 35.9,
        windows: [OfferWindow(date: day(-1), start: '10:00', end: '11:00'), OfferWindow(date: day(1), start: '10:00', end: '11:00'),
          OfferWindow(date: day(1), start: '11:00', end: '12:00')],
      );
      final stored = [OfferWindow(date: day(-1), start: '10:00', end: '11:00')];
      expect(validateOffer(base, nowUtc: nowUtc, existingWindows: stored, storedStart: day(-1)), isEmpty);
      expect(validateOffer(base, nowUtc: nowUtc)['collection_windows[0]'], 'START_IN_PAST'); // a new window that has ended
    });

    test('Part I §5: a window in progress today is accepted', () {
      final i = OfferInput(
        itemName: 'Bread', category: OfferCategory.other, quantity: '1', unit: OfferUnit.kg,
        availabilityStart: today, availabilityEnd: day(1), pickupAddress: 'Amman', pickupLatitude: 31.9, pickupLongitude: 35.9,
        windows: [OfferWindow(date: today, start: '08:00', end: '10:00')], // 09:00 now
      );
      expect(validateOffer(i, nowUtc: nowUtc), isEmpty);
    });

    test('FR-DCM-02: quantity rules per unit', () {
      expect(parseQuantity('12.25', OfferUnit.kg).code, isNull);
      expect(parseQuantity('12.255', OfferUnit.kg).code, 'INVALID_FORMAT');
      expect(parseQuantity('3.5', OfferUnit.boxes).code, 'INVALID_FORMAT');
      expect(parseQuantity('0', OfferUnit.kg).code, 'VALUE_OUT_OF_RANGE');
      expect(parseQuantity('100001', OfferUnit.kg).code, 'VALUE_OUT_OF_RANGE');
      expect(parseQuantity('١٢', OfferUnit.pieces).code, isNull); // Eastern Arabic digits (BR-BIA-01)
    });
  });
}

extension on OfferInput {
  OfferInput copyNotes(String notes) => OfferInput(
    itemName: itemName, category: category, quantity: quantity, unit: unit, expiryDate: expiryDate,
    availabilityStart: availabilityStart, availabilityEnd: availabilityEnd, notes: notes, pickupAddress: pickupAddress,
    pickupLatitude: pickupLatitude, pickupLongitude: pickupLongitude, handling: handling, windows: windows,
  );
}
