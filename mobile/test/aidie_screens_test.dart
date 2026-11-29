import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/features/aidie/data/mock_extraction_store.dart';
import 'package:ne3meh/features/aidie/data/models.dart';
import 'package:ne3meh/features/aidie/widgets/aidie_labels.dart';
import 'package:ne3meh/features/dcm/data/mock_offer_store.dart';
import 'package:ne3meh/features/dcm/data/models.dart';
import 'package:ne3meh/features/dcm/providers/dcm_providers.dart' show DatePick;
import 'package:ne3meh/features/na/target_route.dart';
import 'package:ne3meh/features/ovam/data/mock_backend.dart';
import 'package:ne3meh/l10n/app_localizations.dart';

import 'helpers.dart';

/// Module 2.3 screens against the MockRepository (STEP 3). Test names carry the requirement IDs.
/// The clock is fixed: 2026-11-28 09:00 in Amman (06:00 UTC).
void main() {
  setUpAll(initDates);

  final nowUtc = DateTime.utc(2026, 11, 28, 6);
  final today = DateTime(2026, 11, 28);
  DateTime day(int n) => today.add(Duration(days: n));
  const demo = '20 kg rice and 3 boxes of milk expiring 2026-12-01';

  late AppLocalizations ar;
  setUpAll(() async => ar = await AppLocalizations.delegate.load(const Locale('ar')));

  DatePick dates(List<DateTime> answers) {
    final q = List.of(answers);
    return (context, {required initial, required first, required last}) async => q.isEmpty ? null : q.removeAt(0);
  }

  /// [instant] = the fake worker answers on the first read; otherwise it stays PROCESSING until [MockExtractionStore.process].
  Future<MockExtractionStore> open(WidgetTester tester, {bool instant = true, List<DateTime> pickedDates = const []}) async {
    final backend = MockBackend(clock: () => nowUtc);
    final store = MockExtractionStore(backend, MockOfferStore(backend),
        processingTime: instant ? Duration.zero : const Duration(days: 1));
    await pumpApp(tester, backend: backend, extractions: store, datePicker: dates(pickedDates));
    await logIn(tester, 'donator@ne3meh.test'); // an Arabic Approved Donator with a profile pin
    return store;
  }

  Future<void> describe(WidgetTester tester, String text, {bool settle = true}) async {
    await tapVisible(tester, find.byKey(const Key('home-describe')));
    await fill(tester, ar.describeLabel, text);
    if (settle) return tapVisible(tester, find.byKey(const Key('describe-send')));
    await tester.ensureVisible(find.byKey(const Key('describe-send')));
    await tester.tap(find.byKey(const Key('describe-send')));
    await settleExceptSpinner(tester);
  }

  group('A1 describe (FR-AIDIE-01)', () {
    testWidgets('FR-AIDIE-01: an empty description is refused on the field; nothing is sent', (tester) async {
      final store = await open(tester);
      final before = store.attention().total;
      await describe(tester, '    ');
      expect(find.text(ar.fieldDescriptionRequired), findsOneWidget);
      expect(store.attention().total, before);
    });

    testWidgets('FR-AIDIE-01 / PFR-AIDIE-01: a description is accepted at once as Processing', (tester) async {
      final store = await open(tester, instant: false);
      await describe(tester, demo, settle: false); // the Processing spinner never settles
      expect(find.byKey(const Key('xstatus-PROCESSING')), findsOneWidget);
      expect(find.text(ar.extractionProcessingNote), findsOneWidget); // continues if the app closes
      expect(find.text(demo), findsOneWidget); // stored verbatim, shown as written
      final id = store.attention(status: ExtractionStatus.processing).items.single.id;
      expect(store.ex(id).attempts, 1);
    });

    testWidgets('FR-AIDIE-01: too long → DESCRIPTION_TOO_LONG from the backend', (tester) async {
      final store = await open(tester);
      expect(() => store.submit('x' * 1001, 'crid-1'),
          throwsA(isA<ApiException>().having((e) => e.fields.single.code, 'code', 'DESCRIPTION_TOO_LONG')));
      expect(store.submit('x' * 1000, 'crid-2').status, ExtractionStatus.processing);
      expect(store.submit('other', 'crid-2').id, store.submit('x', 'crid-2').id); // GR-08 repeat
    });

    testWidgets('FR-AIDIE-06: the manual form is always one tap away', (tester) async {
      await open(tester);
      await tapVisible(tester, find.byKey(const Key('home-describe')));
      await tapVisible(tester, find.byKey(const Key('describe-manual')));
      expect(find.byKey(const Key('offer-form-title')), findsOneWidget);
    });
  });

  group('demo: two Drafts → confirm one (FR-AIDIE-02/03)', () {
    testWidgets('FR-AIDIE-03: the demo description gives two Drafts; one is confirmed into an Available offer with the same id',
        (tester) async {
      final store = await open(tester, pickedDates: [day(0), day(2), day(1)]);
      await describe(tester, demo);
      expect(find.byKey(const Key('xstatus-COMPLETED')), findsOneWidget);
      expect(find.text('rice'), findsOneWidget);
      expect(find.text('milk'), findsOneWidget);
      final exId = store.drafts().items.first.aiSourceId!;
      final milkId = store.draftIdsOf(exId)[1];
      await tapVisible(tester, find.byKey(Key('xdraft-$milkId')));
      // The original description is on the same screen; AI-filled fields are marked.
      expect(find.byKey(const Key('draft-description')), findsOneWidget);
      expect(find.byKey(const Key('ai-item_name')), findsOneWidget);
      expect(find.byKey(const Key('ai-quantity')), findsOneWidget);
      expect(find.byKey(const Key('ai-unit')), findsOneWidget);
      expect(find.byKey(const Key('ai-expiry_date')), findsOneWidget);
      expect(find.text('شارع الرينبو 12، جبل عمّان'), findsOneWidget); // pickup from the profile, never from the AI
      await tapVisible(tester, find.byKey(const Key('draft-start')));
      await tapVisible(tester, find.byKey(const Key('draft-end')));
      await tapVisible(tester, find.byKey(const Key('dadd-window')));
      await tapVisible(tester, find.byKey(const Key('draft-confirm')));
      expect(find.text(ar.draftConfirmMessage), findsOneWidget); // a dialog per Draft, no Confirm All
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(find.text(ar.draftConfirmed), findsOneWidget);
      expect(find.byKey(const Key('status-AVAILABLE')), findsOneWidget);
      final offer = store.offers.offer(milkId); // same id
      expect((offer.status, offer.origin, offer.quantity, offer.unit, offer.expiryDate), (OfferStatus.available, 'AI', '3.00', OfferUnit.boxes, day(3)));
      expect(store.draftExists(milkId), isFalse);
      expect(store.drafts().items.where((d) => d.aiSourceId == exId).map((d) => d.itemName), ['rice']); // the other stays a Draft
      expect(store.extraction(exId).offers.single.id, milkId);
    });

    testWidgets('FR-AIDIE-03: confirming with missing details shows field errors and leaves the Draft unchanged', (tester) async {
      final store = await open(tester);
      await describe(tester, demo);
      final exId = store.drafts().items.first.aiSourceId!;
      final riceId = store.draftIdsOf(exId)[0];
      await tapVisible(tester, find.byKey(Key('xdraft-$riceId')));
      await tapVisible(tester, find.byKey(const Key('draft-confirm')));
      expect(find.text(ar.fieldRequired), findsWidgets);
      expect(find.text(ar.draftConfirmMessage), findsNothing); // nothing sent while a field is invalid
      expect(store.draftExists(riceId), isTrue);
      expect(store.draft(riceId).draft.version, 1);
    });
  });

  group('A4 hints and clarification (FR-AIDIE-04)', () {
    testWidgets('AC-AIDIE-14: ambiguous quantity and expiry stay empty and ask a fixed question; "Suggested by AI" goes once changed',
        (tester) async {
      final store = await open(tester);
      final exId = store.seedCompleted('about 10 or 12 kg of rice, expires tomorrow', [
        (
          const OfferInput(itemName: 'rice', category: OfferCategory.packagedFood, quantity: '', unit: OfferUnit.kg,
              availabilityStart: null, availabilityEnd: null, pickupAddress: '', pickupLatitude: null, pickupLongitude: null, windows: []),
          {'item_name': FieldHint.aiFilled, 'quantity': FieldHint.ambiguous, 'unit': FieldHint.aiFilled, 'category': FieldHint.aiFilled,
           'expiry_date': FieldHint.ambiguous, 'notes': FieldHint.notStated},
        ),
      ]);
      final id = store.draftIdsOf(exId).single;
      final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
      router.push('/drafts/$id');
      await tester.pumpAndSettle();
      expect(find.text(ar.hintAmbiguous(ar.offerQuantity)), findsOneWidget);
      expect(find.text(ar.hintAmbiguous(ar.offerExpiry)), findsOneWidget);
      expect(find.byKey(const Key('ask-notes')), findsNothing); // notes aren't needed for confirmation
      expect(find.byKey(const Key('ai-item_name')), findsOneWidget);
      await fill(tester, ar.offerItemName, 'white rice');
      expect(find.byKey(const Key('ai-item_name')), findsNothing); // changed → no longer "Suggested by AI"
      await fill(tester, ar.offerQuantity, '11');
      expect(find.byKey(const Key('ask-quantity')), findsNothing); // answered by filling the field
    });

    testWidgets('FR-AIDIE-04: a field the description did not state asks the "not stated" question', (tester) async {
      final store = await open(tester);
      final exId = store.draftIdsOf('mock-extraction-1');
      await tapVisible(tester, find.byKey(const Key('home-drafts')));
      await tapVisible(tester, find.byKey(Key('draft-${exId.first}')));
      expect(find.text(ar.hintNotStated(ar.offerExpiry)), findsOneWidget);
    });

    testWidgets('FR-AIDIE-06: saving keeps the Draft (format checks only) and removes changed hints', (tester) async {
      final store = await open(tester);
      final id = store.draftIdsOf('mock-extraction-1').first;
      await tapVisible(tester, find.byKey(const Key('home-drafts')));
      await tapVisible(tester, find.byKey(Key('draft-$id')));
      await fill(tester, ar.offerQuantity, '16');
      await tapVisible(tester, find.byKey(const Key('draft-save')));
      expect(find.text(ar.draftSaved), findsOneWidget);
      final saved = store.draft(id).draft;
      expect((saved.quantity, saved.version), ('16', 2));
      expect(saved.hints.containsKey('quantity'), isFalse);
      expect(saved.hints['item_name'], FieldHint.aiFilled);
    });

    testWidgets('GR-08: a stale Draft version shows "changed elsewhere" and reloads', (tester) async {
      final store = await open(tester);
      final id = store.draftIdsOf('mock-extraction-1').first;
      await tapVisible(tester, find.byKey(const Key('home-drafts')));
      await tapVisible(tester, find.byKey(Key('draft-$id')));
      final d = store.draft(id).draft;
      store.save(id, 1, OfferInput(itemName: d.itemName!, category: d.category, quantity: d.quantity!, unit: d.unit, notes: 'من جهاز آخر',
          availabilityStart: null, availabilityEnd: null, pickupAddress: '', pickupLatitude: null, pickupLongitude: null, windows: const []));
      await fill(tester, ar.offerQuantity, '9');
      await tapVisible(tester, find.byKey(const Key('draft-save')));
      expect(find.text(ar.errorOfferChanged), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(find.text('من جهاز آخر'), findsOneWidget);
    });
  });

  group('A2 needs attention (PFR-AIDIE-01, FR-AIDIE-06, BR-AIDIE-03)', () {
    testWidgets('FR-AIDIE-06: a Failed extraction shows its reason and Try again starts attempt 2', (tester) async {
      final store = await open(tester, instant: false);
      await tapVisible(tester, find.byKey(const Key('home-attention')));
      expect(find.byKey(const Key('attention-mock-extraction-2')), findsOneWidget);
      expect(find.byKey(const Key('attention-mock-extraction-3')), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('xfilter-FAILED')));
      expect(find.byKey(const Key('attention-mock-extraction-3')), findsNothing);
      await tapVisible(tester, find.byKey(const Key('attention-mock-extraction-2')));
      expect(find.text(ar.failureAiTimeout), findsOneWidget);
      expect(find.byKey(const Key('extraction-manual')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('extraction-retry')));
      await tester.tap(find.byKey(const Key('extraction-retry')));
      await settleExceptSpinner(tester); // Processing shows a spinner that never settles
      expect(find.byKey(const Key('xstatus-PROCESSING')), findsOneWidget);
      expect(find.text(ar.extractionAttempt('2')), findsOneWidget);
      expect(store.ex('mock-extraction-2').attempts, 2);
    });

    testWidgets('BR-AIDIE-03: a No-items extraction can be discarded; it is deleted', (tester) async {
      final store = await open(tester);
      await tapVisible(tester, find.byKey(const Key('home-attention')));
      await tapVisible(tester, find.byKey(const Key('attention-mock-extraction-3')));
      expect(find.byKey(const Key('no-items')), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('extraction-discard')));
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(find.text(ar.extractionDiscarded), findsOneWidget);
      expect(store.exists('mock-extraction-3'), isFalse);
      expect(() => store.discard('mock-extraction-1'), // COMPLETED: only FAILED / NO_ITEMS can be discarded
          throwsA(isA<ApiException>().having((e) => e.code, 'code', 'INVALID_STATUS')));
    });

    testWidgets('FR-AIDIE-06: a failed processing keeps the description and creates no Draft', (tester) async {
      final store = await open(tester, instant: false);
      final e = store.submit(demo, 'crid-x');
      store.nextFailure = FailureCode.saveFailed;
      store.process(e.id);
      expect(store.ex(e.id).status, ExtractionStatus.failed);
      expect(store.ex(e.id).failureCode, FailureCode.saveFailed);
      expect(store.draftIdsOf(e.id), isEmpty);
      expect(store.extraction(e.id).description, demo);
    });
  });

  group('A3 drafts and retention (FR-AIDIE-05, PFR-AIDIE-01)', () {
    testWidgets('FR-AIDIE-05: deleting the last Draft deletes the description when no offer exists', (tester) async {
      final store = await open(tester);
      final exId = store.seedCompleted('5 kg sugar', [
        (const OfferInput(itemName: 'sugar', category: null, quantity: '5', unit: OfferUnit.kg, availabilityStart: null,
            availabilityEnd: null, pickupAddress: '', pickupLatitude: null, pickupLongitude: null, windows: []), const {}),
      ]);
      final id = store.draftIdsOf(exId).single;
      await tapVisible(tester, find.byKey(const Key('home-drafts')));
      expect(find.byKey(Key('incomplete-$id')), findsOneWidget);
      await tapVisible(tester, find.byKey(Key('draft-$id')));
      await tapVisible(tester, find.byKey(const Key('draft-delete')));
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(find.text(ar.draftDeleted), findsOneWidget);
      expect(store.exists(exId), isFalse);
      expect(find.byKey(Key('draft-$id')), findsNothing);
    });

    testWidgets('PFR-AIDIE-01: administrators and Receivers have no access; notifications for extractions skip admins', (tester) async {
      final store = await open(tester);
      store.backend.logout();
      store.backend.login('receiver@ne3meh.test', MockBackend.password);
      expect(() => store.drafts(), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'FORBIDDEN')));
      final admin = store.backend.login('admin@ne3meh.test', MockBackend.password);
      expect(() => store.attention(), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'FORBIDDEN')));
      expect(routeForTarget(admin, 'EXTRACTION', 'x'), isNull);
      final donor = store.backend.login('donator@ne3meh.test', MockBackend.password);
      expect(routeForTarget(donor, 'EXTRACTION', 'x'), '/extractions/x');
    });

    testWidgets('FR-BIA-02: the Draft review is right-to-left in Arabic and fits 360 dp at 200% text', (tester) async {
      tester.view.physicalSize = const Size(360 * 3, 740 * 3);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final store = await open(tester);
      final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
      router.push('/drafts/${store.draftIdsOf('mock-extraction-1').first}');
      await tester.pumpAndSettle();
      expect(directionOf(tester), TextDirection.rtl);
      expect(tester.takeException(), isNull);
    });
  });

  group('mock extractor and labels', () {
    test('the demo text gives two items in order (rice, milk with its expiry)', () {
      final items = MockExtractionStore.fakeExtract(demo);
      expect(items.map((i) => i.$1.itemName), ['rice', 'milk']);
      expect(items[1].$1.expiryDate, DateTime(2026, 12, 1));
      expect(items[0].$2['expiry_date'], FieldHint.notStated);
    });

    test('FR-AIDIE-04: one fixed question per hint wording', () async {
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      expect(en.clarification('quantity', FieldHint.notStated), "The description doesn't say the Quantity. What is it?");
      expect(en.clarification('quantity', FieldHint.ambiguous), contains("isn't clear"));
      expect(en.clarification('quantity', FieldHint.aiFilled), isNull);
    });
  });
}

/// Pumps until the screen is idle apart from an indeterminate progress spinner.
Future<void> settleExceptSpinner(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
