import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/features/dcc/data/mock_donation_store.dart';
import 'package:ne3meh/features/dcc/data/models.dart';
import 'package:ne3meh/features/orr/data/mock_review_store.dart';
import 'package:ne3meh/features/orr/data/models.dart';
import 'package:ne3meh/features/ovam/data/mock_backend.dart';
import 'package:ne3meh/l10n/app_localizations.dart';

import 'helpers.dart';

/// Module 2.13 screens against the MockRepository (STEP 3). The clock is 2026-11-28 09:00 in Amman.
void main() {
  setUpAll(initDates);

  late AppLocalizations ar;
  late AppLocalizations en;
  setUpAll(() async {
    ar = await AppLocalizations.delegate.load(const Locale('ar'));
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  final nowUtc = DateTime.utc(2026, 11, 28, 6);

  Future<MockReviewStore> open(WidgetTester tester, String email) async {
    final backend = MockBackend(clock: () => nowUtc);
    final store = MockReviewStore(MockDonationStore(backend));
    await pumpApp(tester, backend: backend, reviews: store);
    await logIn(tester, email);
    return store;
  }

  Future<void> go(WidgetTester tester, String path) async {
    GoRouter.of(tester.element(find.byType(Scaffold).first)).push(path);
    await tester.pumpAndSettle();
  }

  void as(MockReviewStore store, String email) => store.backend.login(email, MockBackend.password);

  Future<void> stars(WidgetTester tester, RatingField f, int n) => tapVisible(tester, find.byKey(Key('rating-${f.api}-$n')));

  group('reviewing a completed donation (FR-ORR-01…04, 08)', () {
    testWidgets('FR-ORR-01/02: the charity rates the donor — quality, condition, freshness for food, quantity matched; all required',
        (tester) async {
      final store = await open(tester, 'receiver@ne3meh.test');
      await go(tester, '/donations/mock-donation-3'); // Rice, packaged food, completed without a received quantity
      await tapVisible(tester, find.byKey(const Key('donation-review')));
      expect(find.text(ar.ratingFreshness), findsOneWidget); // food only
      expect(find.text(ar.ratingCommunication), findsNothing);
      expect(find.byKey(const Key('qty-prefill-note')), findsNothing); // nothing to prefill from (C3)
      await tapVisible(tester, find.byKey(const Key('review-submit')));
      expect(find.text(ar.ratingRequired), findsNWidgets(4));
      for (final f in [RatingField.overall, RatingField.quality, RatingField.condition, RatingField.freshness]) {
        await stars(tester, f, f == RatingField.freshness ? 4 : 5);
      }
      await tapVisible(tester, find.byKey(const Key('review-submit')));
      expect(find.text(ar.fieldRequired), findsOneWidget); // quantity matched
      await tapVisible(tester, find.byKey(const Key('qty-matched-yes')));
      await tester.enterText(find.byKey(const Key('review-comment')), '  أرز ممتاز ومغلف جيداً.  ');
      await tapVisible(tester, find.byKey(const Key('review-submit')));
      expect(find.byKey(const Key('donation-review')), findsNothing); // once per side (FR-ORR-04)
      final page = store.organizationReviews('mock-2');
      final mine = page.items.first;
      expect((mine.direction, mine.ratings[RatingField.freshness], mine.quantityMatched, mine.comment),
          (ReviewDirection.receiverReviewsDonor, 4, true, 'أرز ممتاز ومغلف جيداً.'));
      expect((page.rating!.average, page.rating!.count), (4.7, 3)); // (5 + 4 + 5) / 3, one decimal
    });

    testWidgets('C3: "quantity matched" is prefilled No when the charity received less than offered', (tester) async {
      final backend = MockBackend(clock: () => nowUtc);
      final donations = MockDonationStore(backend);
      final store = MockReviewStore(donations);
      await pumpApp(tester, backend: backend, reviews: store);
      await logIn(tester, 'donator@ne3meh.test');
      donations.confirm('mock-donation-5', ConfirmationAnswer.handedOver);
      as(store, 'receiver@ne3meh.test');
      donations.confirm('mock-donation-5', ConfirmationAnswer.received, receivedQuantity: '9', note: 'One box was damaged.');
      await go(tester, '/donations/mock-donation-5/review');
      expect(find.byKey(const Key('qty-prefill-note')), findsOneWidget);
      final no = tester.widget<ChoiceChip>(find.byKey(const Key('qty-matched-no')));
      expect(no.selected, isTrue);
    });

    testWidgets('FR-ORR-03: the donor rates the charity — communication, coordination, punctuality, overall', (tester) async {
      final store = await open(tester, 'donator@ne3meh.test');
      await go(tester, '/donations/mock-donation-3');
      await tapVisible(tester, find.byKey(const Key('donation-review')));
      expect(find.text(ar.ratingFreshness), findsNothing);
      expect(find.byKey(const Key('qty-matched-yes')), findsNothing);
      for (final f in [RatingField.overall, RatingField.communication, RatingField.coordination, RatingField.punctuality]) {
        await stars(tester, f, 4);
      }
      await tapVisible(tester, find.byKey(const Key('review-submit')));
      as(store, 'receiver@ne3meh.test');
      expect(store.organizationReviews('mock-3').rating!.average, 3.0); // (2 + 4) / 2
    });

    testWidgets('FR-ORR-04/08: once per side; only the two parties; only after completion', (tester) async {
      final store = await open(tester, 'donator@ne3meh.test');
      const input = ReviewInput(ratings: {RatingField.overall: 5, RatingField.communication: 5, RatingField.coordination: 5, RatingField.punctuality: 5});
      final first = store.submit('mock-donation-3', input, clientRequestId: 'c1');
      expect(store.submit('mock-donation-3', input, clientRequestId: 'c1').id, first.id); // a repeat returns the same review (GR-08)
      expect(() => store.submit('mock-donation-3', input, clientRequestId: 'c2'),
          throwsA(isA<ApiException>().having((e) => e.code, 'code', 'ALREADY_EXISTS')));
      expect(() => store.submit('mock-match-4', input, clientRequestId: 'c3'),
          throwsA(isA<ApiException>().having((e) => e.currentStatus, 'status', 'MATCHED')));
      expect(() => store.submit('mock-donation-3', const ReviewInput(ratings: {RatingField.overall: 5, RatingField.quality: 5}), clientRequestId: 'c4'),
          throwsA(isA<ApiException>()));
      as(store, 'school@ne3meh.test');
      expect(() => store.submit('mock-donation-3', input, clientRequestId: 'c5'),
          throwsA(isA<ApiException>().having((e) => e.code, 'code', 'NOT_FOUND')));
    });
  });

  group('profiles and reports (FR-ORR-05…07)', () {
    testWidgets('FR-ORR-05/06: the profile shows the average with the count and the reviews newest first with the reviewer\'s name',
        (tester) async {
      await open(tester, 'receiver@ne3meh.test');
      await go(tester, '/organizations/mock-2');
      expect(find.text(ar.ratingSummary('4.5', 2)), findsWidgets);
      final first = tester.getTopLeft(find.byKey(const Key('review-mock-review-b'))).dy;
      final second = tester.getTopLeft(find.byKey(const Key('review-mock-review-a'))).dy;
      expect(first, lessThan(second)); // newest first
      expect(find.text('جمعية الخير الخيرية'), findsWidgets);
    });

    testWidgets('FR-ORR-05: "No ratings yet" when there is no visible review', (tester) async {
      await open(tester, 'donator@ne3meh.test');
      await go(tester, '/organizations/mock-4');
      expect(find.text(ar.noRatings), findsWidgets);
      expect(find.byKey(const Key('reviews-empty')), findsOneWidget);
    });

    testWidgets('FR-ORR-07: any Approved organization that sees a review may report it with a reason; once while open', (tester) async {
      final store = await open(tester, 'school@ne3meh.test');
      await go(tester, '/organizations/mock-2');
      await tapVisible(tester, find.byKey(const Key('review-report-mock-review-a')));
      await tester.enterText(find.byKey(const Key('review-report-reason')), 'This review mentions a person by name.');
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(find.text(en.reviewReported), findsOneWidget);
      expect(store.reportCountFor('mock-review-a'), 1);
      expect(() => store.report('mock-review-a', 'Again', clientRequestId: 'x'),
          throwsA(isA<ApiException>().having((e) => e.code, 'code', 'ALREADY_EXISTS')));
      expect(() => store.report('mock-review-a', '   ', clientRequestId: 'y'), throwsA(isA<ApiException>()));
    });
  });

  group('moderation (FR-ORR-09, D-28)', () {
    testWidgets('FR-ORR-09: an administrator removes a reported review with a reason; it leaves the average; both are notified',
        (tester) async {
      final store = await open(tester, 'admin@ne3meh.test');
      await openAdminMenu(tester, 'admin-review-reports');
      await tapVisible(tester, find.byKey(const Key('rr-mock-review-report-0')));
      expect(find.byKey(const Key('review-mock-review-c')), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('review-remove')));
      await tapVisible(tester, find.byKey(const Key('dialog-confirm'))); // no reason
      expect(store.visibilityOf('mock-review-c'), 'VISIBLE');
      await tapVisible(tester, find.byKey(const Key('review-remove')));
      await tester.enterText(find.byKey(const Key('moderation-reason')), 'Personal remarks about volunteers.');
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(store.visibilityOf('mock-review-c'), 'REMOVED');
      expect(find.byKey(const Key('review-removed-mock-review-c')), findsOneWidget);
      expect(find.byKey(const Key('rr-resolution')), findsOneWidget);
      expect(find.byKey(const Key('review-remove')), findsNothing);
      expect(store.ratingOf('mock-3'), isNull); // removed reviews leave the average
      expect(store.backend.unreadFor('donator@ne3meh.test'), greaterThan(0)); // reviewer
      expect(store.backend.unreadFor('receiver@ne3meh.test'), greaterThan(0)); // reporter
      as(store, 'school@ne3meh.test');
      expect(store.organizationReviews('mock-3').items, isEmpty); // visible only to administrators
    });

    testWidgets('FR-ORR-09: keep leaves the review visible; a second decision needs a new report', (tester) async {
      final store = await open(tester, 'admin@ne3meh.test');
      final kept = store.moderate('mock-review-c', ModerationDecision.keep, 'Fair description of the delay.');
      expect(kept.visibility, ReviewVisibility.visible);
      expect(() => store.moderate('mock-review-c', ModerationDecision.remove, 'Changed my mind.'),
          throwsA(isA<ApiException>().having((e) => e.code, 'code', 'NO_OPEN_REPORT')));
      expect(store.ratingOf('mock-3')!.count, 1);
    });
  });

  testWidgets('FR-BIA-02: the review form and the profile reviews are RTL and fit 360 dp at 200% text', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 740 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, 'receiver@ne3meh.test');
    await go(tester, '/donations/mock-donation-3/review');
    expect(directionOf(tester), TextDirection.rtl);
    expect(tester.takeException(), isNull);
    await go(tester, '/organizations/mock-2');
    expect(tester.takeException(), isNull);
  });
}
