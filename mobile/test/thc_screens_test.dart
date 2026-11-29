import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/features/dcc/data/mock_donation_store.dart';
import 'package:ne3meh/features/dcc/data/models.dart';
import 'package:ne3meh/features/dcm/data/models.dart' show OfferStatus;
import 'package:ne3meh/features/ovam/data/mock_backend.dart';
import 'package:ne3meh/l10n/app_localizations.dart';

import 'helpers.dart';

/// Module 2.7 screens against the MockRepository (STEP 3). The clock is 2026-11-28 09:00 in Amman.
void main() {
  setUpAll(initDates);

  late AppLocalizations ar;
  late AppLocalizations en;
  setUpAll(() async {
    ar = await AppLocalizations.delegate.load(const Locale('ar'));
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  final nowUtc = DateTime.utc(2026, 11, 28, 6);

  Future<MockDonationStore> open(WidgetTester tester, String email) async {
    final backend = MockBackend(clock: () => nowUtc);
    final store = MockDonationStore(backend);
    await pumpApp(tester, backend: backend, donations: store);
    await logIn(tester, email);
    return store;
  }

  Future<void> go(WidgetTester tester, String path) async {
    GoRouter.of(tester.element(find.byType(Scaffold).first)).push(path);
    await tester.pumpAndSettle();
  }

  void as(MockDonationStore store, String email) => store.backend.login(email, MockBackend.password);

  group('confirmations (FR-THC-04/06, AC-THC-01)', () {
    testWidgets('FR-THC-04: no confirmation before the arrangement is agreed', (tester) async {
      await open(tester, 'donator@ne3meh.test');
      await go(tester, '/donations/mock-match-4');
      expect(find.byKey(const Key('handoff-wait')), findsOneWidget);
      expect(find.byKey(const Key('confirm-handed-over')), findsNothing);
    });

    testWidgets('AC-THC-01: Handed over → Collected; Received 9 of 10 with a note → Completed', (tester) async {
      final store = await open(tester, 'donator@ne3meh.test');
      await go(tester, '/donations/mock-donation-5');
      await tapVisible(tester, find.byKey(const Key('confirm-handed-over')));
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(find.text(ar.handoffDone), findsOneWidget);
      expect(find.byKey(const Key('confirm-handed-over')), findsNothing); // once
      expect(store.get('mock-donation-5').offerStatus, OfferStatus.collected);

      as(store, 'receiver@ne3meh.test');
      expect(() => store.confirm('mock-donation-5', ConfirmationAnswer.received, receivedQuantity: '9'),
          throwsA(isA<ApiException>().having((e) => e.fields.single.field, 'field', 'note'))); // a note is required when it differs
      final done = store.confirm('mock-donation-5', ConfirmationAnswer.received, receivedQuantity: '9', note: 'One box was damaged.');
      expect((done.offerStatus, done.outcome?.outcome, done.received), (OfferStatus.completed, 'COMPLETED', '9.00'));
      expect(() => store.confirm('mock-donation-5', ConfirmationAnswer.didNotHappen, reason: 'x'),
          throwsA(isA<ApiException>().having((e) => e.code, 'code', 'ALREADY_RESPONDED')));
    });

    testWidgets('FR-THC-04: the charity enters the received quantity in the offer\'s unit; more than offered is refused', (tester) async {
      await open(tester, 'receiver@ne3meh.test');
      await go(tester, '/donations/mock-donation-5');
      await tapVisible(tester, find.byKey(const Key('confirm-received')));
      await tester.enterText(find.byKey(const Key('received-qty')), '11');
      await tapVisible(tester, find.byKey(const Key('received-send')));
      expect(find.text(ar.fieldReceivedRange), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('confirm-received')));
      await tester.enterText(find.byKey(const Key('received-qty')), '١٠'); // Eastern Arabic digits are normalized
      await tapVisible(tester, find.byKey(const Key('received-send')));
      expect(find.byKey(const Key('handoff-mine')), findsOneWidget);
    });

    testWidgets('FR-THC-06: Did not happen → Under Review at once, with the banner', (tester) async {
      final store = await open(tester, 'receiver@ne3meh.test');
      await go(tester, '/donations/mock-donation-5');
      await tapVisible(tester, find.byKey(const Key('confirm-did-not-happen')));
      await tester.enterText(find.byKey(const Key('dnh-reason')), 'Nobody came at 08:00.');
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(find.byKey(const Key('under-review-banner')), findsOneWidget);
      expect(find.text(ar.routeDidNotHappen), findsOneWidget);
      expect(store.get('mock-donation-5').underReview?.route, 'DID_NOT_HAPPEN');
    });

    testWidgets('FR-THC-06: while Under Review the missing positive confirmation… stays Under Review when it conflicts', (tester) async {
      final store = await open(tester, 'donator@ne3meh.test');
      await go(tester, '/donations/mock-donation-4'); // the charity said Did not happen
      expect(find.byKey(const Key('under-review-banner')), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('confirm-handed-over')));
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(store.get('mock-donation-4').offerStatus, OfferStatus.underReview); // conflict: an administrator decides
    });
  });

  group('administrators (FR-THC-06, AC-THC-03)', () {
    testWidgets('FR-THC-06: the Under Review list shows age and highlights after 5 days', (tester) async {
      await open(tester, 'admin@ne3meh.test');
      await tapVisible(tester, find.byKey(const Key('admin-under-review-list')));
      expect(find.byKey(const Key('ur-mock-donation-4')), findsOneWidget);
      expect(find.byKey(const Key('ur-highlight-mock-donation-4')), findsOneWidget);
      expect(find.textContaining(en.underReviewAge('144')), findsOneWidget);
    });

    testWidgets('AC-THC-03: an administrator cancels with a reason → Failed collection; a reason is required', (tester) async {
      final store = await open(tester, 'admin@ne3meh.test');
      await go(tester, '/admin/donations/mock-donation-4');
      expect(find.byKey(const Key('admin-extend')), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('admin-cancel')));
      await tapVisible(tester, find.byKey(const Key('dialog-confirm'))); // no reason
      expect(store.get('mock-donation-4').offerStatus, OfferStatus.underReview);
      await tapVisible(tester, find.byKey(const Key('admin-cancel')));
      await tester.enterText(find.byKey(const Key('admin-reason')), 'The donor confirmed it did not happen.');
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(find.byKey(const Key('outcome-FAILED_COLLECTION')), findsOneWidget);
      expect(store.get('mock-donation-4').offerStatus, OfferStatus.cancelled);
      expect(store.backend.unreadFor('receiver@ne3meh.test'), greaterThan(0));
    });

    testWidgets('FR-THC-06: extend keeps Under Review with a new deadline; complete resolves it', (tester) async {
      final store = await open(tester, 'admin@ne3meh.test');
      store.extend('mock-donation-4', 'Waiting for the donor.');
      expect(store.get('mock-donation-4').underReview!.deadline, nowUtc.add(const Duration(hours: 48)));
      final done = store.complete('mock-donation-4', 'Both confirmed by phone.');
      expect((done.offerStatus, done.outcome?.actorType), (OfferStatus.completed, 'ADMIN'));
    });

    testWidgets('D-25: moving to Under Review needs an open report', (tester) async {
      final store = await open(tester, 'admin@ne3meh.test');
      expect(() => store.moveUnderReview('mock-match-4', 'Check'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'NO_OPEN_REPORT')));
      final d = store.moveUnderReview('mock-donation-2', 'Handling the report.'); // has an open report
      expect(d.underReview?.route, 'ADMIN_REPORT');
    });
  });

  testWidgets('FR-BIA-02: the donation page with the handoff card is RTL and fits 360 dp at 200% text', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 740 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, 'receiver@ne3meh.test');
    await go(tester, '/donations/mock-donation-4');
    expect(directionOf(tester), TextDirection.rtl);
    expect(tester.takeException(), isNull);
  });
}
