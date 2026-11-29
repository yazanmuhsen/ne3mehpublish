import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/features/aidm/data/models.dart' show MatchSide;
import 'package:ne3meh/features/dcc/data/mock_donation_store.dart';
import 'package:ne3meh/features/dcc/data/models.dart';
import 'package:ne3meh/features/dcm/data/models.dart' show OfferStatus;
import 'package:ne3meh/features/dcm/providers/dcm_providers.dart' show DatePick;
import 'package:ne3meh/features/ovam/data/mock_backend.dart';
import 'package:ne3meh/l10n/app_localizations.dart';

import 'helpers.dart';

/// Module 2.6 screens against the MockRepository (STEP 3). The clock is 2026-11-28 09:00 in Amman.
void main() {
  setUpAll(initDates);

  late AppLocalizations ar;
  late AppLocalizations en;
  setUpAll(() async {
    ar = await AppLocalizations.delegate.load(const Locale('ar'));
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  final nowUtc = DateTime.utc(2026, 11, 28, 6);
  final today = DateTime(2026, 11, 28);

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

  Future<void> go(WidgetTester tester, String path) async {
    GoRouter.of(tester.element(find.byType(Scaffold).first)).push(path);
    await tester.pumpAndSettle();
  }

  Future<void> sendProposal(WidgetTester tester) async {
    await tapVisible(tester, find.byKey(const Key('arr-propose')));
    await tapVisible(tester, find.byKey(const Key('arr-submit')));
  }

  group('D1 list', () {
    testWidgets('FR-DCC-01: My donations lists the active ones; completed ones are on their tab', (tester) async {
      await open(tester, 'donator@ne3meh.test');
      await tapVisible(tester, find.byKey(const Key('home-donations')));
      expect(find.byKey(const Key('donation-mock-match-4')), findsOneWidget);
      expect(find.byKey(const Key('donation-mock-donation-2')), findsOneWidget);
      expect(find.byKey(const Key('donation-mock-donation-3')), findsNothing);
      await tapVisible(tester, find.byKey(const Key('dview-COMPLETED')));
      expect(find.byKey(const Key('donation-mock-donation-3')), findsOneWidget);
    });
  });

  group('conversation (FR-DCC-01, AC-DCC-01/02)', () {
    testWidgets('FR-DCC-01: both parties see the messages; a new one is sent and the other side is notified', (tester) async {
      final store = await open(tester, 'donator@ne3meh.test');
      await go(tester, '/donations/mock-match-4');
      expect(find.text('شكراً لكم! متى يناسبكم الاستلام؟'), findsOneWidget);
      final before = store.backend.unreadFor('receiver@ne3meh.test');
      await tester.enterText(find.byKey(const Key('message-input')), 'سنكون جاهزين الساعة العاشرة');
      await tapVisible(tester, find.byKey(const Key('message-send')));
      expect(find.text('سنكون جاهزين الساعة العاشرة'), findsOneWidget);
      expect(store.backend.unreadFor('receiver@ne3meh.test'), before + 1);
    });

    testWidgets('AC-DCC-01: after Completed the conversation is read-only and posting is refused', (tester) async {
      final store = await open(tester, 'donator@ne3meh.test');
      await go(tester, '/donations/mock-donation-3');
      expect(find.byKey(const Key('conversation-closed')), findsOneWidget);
      expect(find.byKey(const Key('message-input')), findsNothing);
      expect(() => store.post('mock-donation-3', 'hi', clientRequestId: 'c1'),
          throwsA(isA<ApiException>().having((e) => e.currentStatus, 'status', 'COMPLETED')));
    });

    testWidgets('AC-DCC-02: an administrator reads only with an open report; posts as Administrator', (tester) async {
      await open(tester, 'admin@ne3meh.test');
      await go(tester, '/admin/donations/mock-match-4');
      expect(find.byKey(const Key('conversation-no-access')), findsOneWidget);
      await go(tester, '/admin/donations/mock-donation-2'); // the charity has an open report
      expect(find.byKey(const Key('message-input')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('message-input')), 'We are looking into it.');
      await tapVisible(tester, find.byKey(const Key('message-send')));
      expect(find.text(en.administrator), findsWidgets);
      expect(find.byKey(const Key('contact-DONOR')), findsOneWidget);
      expect(find.byKey(const Key('arr-accept')), findsNothing);
    });
  });

  group('arrangement (FR-DCC-02/03/04, AC-DCC-03)', () {
    testWidgets('FR-DCC-02: a proposal is prefilled from the best overlap and the pickup; it waits for the other side', (tester) async {
      await open(tester, 'donator@ne3meh.test');
      await go(tester, '/donations/mock-match-4');
      expect(find.byKey(const Key('arrangement-none')), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('arr-propose')));
      final location = tester.widget<TextField>(find.byKey(const Key('arr-location'))).controller!.text;
      expect(location, 'شارع الرينبو 12، عمّان'); // Charity collects → pickup
      await tapVisible(tester, find.byKey(const Key('method-DONOR_DELIVERS')));
      expect(tester.widget<TextField>(find.byKey(const Key('arr-location'))).controller!.text, 'شارع الجامعة 45، عمّان');
      await tapVisible(tester, find.byKey(const Key('arr-submit')));
      expect(find.text(ar.arrangementProposedByMe), findsOneWidget);
      expect(find.byKey(const Key('arr-accept')), findsNothing); // nobody accepts their own
    });

    testWidgets('FR-DCC-02: food can\'t be collected after its expiry date', (tester) async {
      await open(tester, 'donator@ne3meh.test', picked: [today.add(const Duration(days: 3))]);
      await go(tester, '/donations/mock-match-4'); // cooked meals expire in 2 days
      await tapVisible(tester, find.byKey(const Key('arr-propose')));
      await tapVisible(tester, find.byKey(const Key('arr-date')));
      await tapVisible(tester, find.byKey(const Key('arr-submit')));
      expect(find.text(ar.fieldExpiredFood), findsOneWidget);
    });

    testWidgets('FR-DCC-02: counter-propose, then the other side accepts → Agreed with both contacts shown', (tester) async {
      final store = await open(tester, 'donator@ne3meh.test');
      await go(tester, '/donations/mock-donation-2'); // the charity proposed 10:30
      expect(find.text(ar.arrangementProposedByOther), findsOneWidget);
      expect(find.byKey(const Key('arr-accept')), findsOneWidget);
      await sendProposal(tester); // counter-proposal replaces it
      expect(find.text(ar.arrangementProposedByMe), findsOneWidget);
      // The charity accepts the counter-proposal (as its own session would).
      store.backend.login('receiver@ne3meh.test', MockBackend.password);
      final version = store.get('mock-donation-2').arrangement!.version;
      final agreed = store.accept('mock-donation-2', expectedVersion: version);
      expect(agreed.status, ArrangementStatus.agreed);
      expect(agreed.agreed!.method, TransportMethod.charityCollects);
      expect(() => store.accept('mock-donation-2', expectedVersion: version),
          throwsA(isA<ApiException>().having((e) => e.code, 'code', 'INVALID_STATUS')));
    });

    testWidgets('FR-DCC-03: accepting needs my handoff contact (HANDOFF_CONTACT_REQUIRED); with it the arrangement is Agreed', (tester) async {
      final store = await open(tester, 'donator@ne3meh.test');
      store.clearContact('mock-donation-2', MatchSide.donor);
      await go(tester, '/donations/mock-donation-2');
      await tapVisible(tester, find.byKey(const Key('arr-accept')));
      expect(find.text(ar.errorHandoffContactRequired), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('contact-edit')));
      await tester.enterText(find.byKey(const Key('contact-name')), 'سامي');
      await tester.enterText(find.byKey(const Key('contact-phone')), '0791234567');
      await tapVisible(tester, find.byKey(const Key('contact-save')));
      expect(find.text(ar.contactSaved), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('arr-accept')));
      expect(find.byKey(const Key('arrangement-agreed')), findsOneWidget);
      expect(find.byKey(const Key('pickup-location')), findsOneWidget);
      expect(find.textContaining('+962781112233'), findsOneWidget); // their contact
    });

    testWidgets('AC-DCC-03: changing an Agreed arrangement sets it back to Proposed, keeps the last agreed values and notifies', (tester) async {
      final store = await open(tester, 'donator@ne3meh.test');
      await go(tester, '/donations/mock-donation-2');
      await tapVisible(tester, find.byKey(const Key('arr-accept')));
      expect(find.byKey(const Key('arrangement-agreed')), findsOneWidget);
      final before = store.backend.unreadFor('receiver@ne3meh.test');
      await tapVisible(tester, find.byKey(const Key('arr-propose')));
      expect(find.byKey(const Key('change-note')), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('arr-submit')));
      expect(find.byKey(const Key('arrangement-proposed')), findsOneWidget);
      expect(find.text(ar.arrangementLastAgreed), findsOneWidget);
      expect(store.backend.unreadFor('receiver@ne3meh.test'), before + 1);
    });

    testWidgets('FR-DCC-04: changes only while the offer is Matched', (tester) async {
      final store = await open(tester, 'donator@ne3meh.test');
      store.setOfferStatus('mock-match-4', OfferStatus.collected);
      await go(tester, '/donations/mock-match-4');
      expect(find.byKey(const Key('arr-propose')), findsNothing);
      expect(find.byKey(const Key('message-input')), findsOneWidget); // posting still allowed while Collected
    });
  });

  group('problem report (FR-DCC-06)', () {
    testWidgets('FR-DCC-06: a report is received once; the button then shows the open report', (tester) async {
      final store = await open(tester, 'donator@ne3meh.test');
      await go(tester, '/donations/mock-match-4');
      await tapVisible(tester, find.byKey(const Key('report-problem')));
      await tapVisible(tester, find.byKey(const Key('problem-QUALITY_ISSUE')));
      await tester.enterText(find.byKey(const Key('report-description')), 'Some meals were cold and opened.');
      await tapVisible(tester, find.byKey(const Key('report-send')));
      expect(find.text(ar.reportReceived), findsOneWidget);
      expect(find.byKey(const Key('report-open')), findsOneWidget);
      expect(find.byKey(const Key('report-problem')), findsNothing);
      expect(() => store.report('mock-match-4', ProblemType.other, 'Another problem here', clientRequestId: 'x'),
          throwsA(isA<ApiException>().having((e) => e.code, 'code', 'ALREADY_EXISTS')));
      expect(store.reportCount('mock-match-4'), 1);
    });
  });

  group('wiring', () {
    testWidgets('FR-BIA-02: the donation page is right-to-left in Arabic and fits 360 dp at 200% text', (tester) async {
      tester.view.physicalSize = const Size(360 * 3, 740 * 3);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester, 'receiver@ne3meh.test');
      await go(tester, '/donations/mock-donation-2');
      expect(directionOf(tester), TextDirection.rtl);
      expect(tester.takeException(), isNull);
      await go(tester, '/donations/mock-donation-2/arrangement');
      expect(tester.takeException(), isNull);
    });

    testWidgets('D-19: a confirmed match opens its donation page', (tester) async {
      await open(tester, 'donator@ne3meh.test');
      await go(tester, '/matches/mock-match-4');
      await tapVisible(tester, find.byKey(const Key('open-donation')));
      expect(find.byKey(const Key('arrangement-card')), findsOneWidget);
    });
  });
}
