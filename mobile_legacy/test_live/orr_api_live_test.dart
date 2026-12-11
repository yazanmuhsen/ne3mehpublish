// Live integration check for module 2.13 (STEP 7): ApiReviewRepository against a running backend. Run after the 2.7
// live check so a completed donation exists; each run reviews one completed donation that neither side reviewed yet.
//
//   cd backend; uvicorn app.main:app
//   cd mobile;  flutter test test_live/orr_api_live_test.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1 \
//                 --dart-define=SEED_PASSWORD=<the value of SEED_PASSWORD in backend/app/seed.py>
import 'package:flutter_test/flutter_test.dart';
import 'package:ne3meh/core/api/api_client.dart';
import 'package:ne3meh/core/config.dart';
import 'package:ne3meh/core/storage/token_store.dart';
import 'package:ne3meh/features/auth/data/api_auth_repository.dart';
import 'package:ne3meh/features/dcc/data/api_donation_repository.dart';
import 'package:ne3meh/features/dcc/data/models.dart';
import 'package:ne3meh/features/dcm/providers/dcm_providers.dart' show newClientRequestId;
import 'package:ne3meh/features/orr/data/api_review_repository.dart';
import 'package:ne3meh/features/orr/data/models.dart';

const _seedPassword = String.fromEnvironment('SEED_PASSWORD');

Future<(ApiReviewRepository, ApiDonationRepository)> _repos(String email) async {
  final tokens = MemoryTokenStore();
  final client = ApiClient(tokenStore: tokens, baseUrl: AppConfig.apiBaseUrl);
  await ApiAuthRepository(client, tokens).login(email, _seedPassword);
  return (ApiReviewRepository(client), ApiDonationRepository(client));
}

void main() {
  test('demo: both parties review a completed donation; the rating shows on the profile; an administrator removes a reported review',
      () async {
    expect(_seedPassword, isNotEmpty, reason: 'pass --dart-define=SEED_PASSWORD=…');
    final (charityReviews, charityDonations) = await _repos('receiver@ne3meh.test');
    Donation? target;
    for (final s in (await charityDonations.list(view: DonationView.completed)).items) {
      final d = await charityDonations.get(s.id);
      if (d.can(DonationAction.review)) {
        target = d;
        break;
      }
    }
    expect(target, isNotNull, reason: 'run the 2.7 live check first: no completed donation left to review');
    final d = target!;

    // Charity → donor (FR-ORR-01/02): quantity matched prefilled from received vs offered (C3).
    final received = double.tryParse(d.received ?? '');
    final matched = received == null || received >= double.parse(d.offer.quantity);
    final byCharity = await charityReviews.submit(d.id, ReviewInput(ratings: {
      for (final f in RatingField.of(ReviewDirection.receiverReviewsDonor, food: d.offer.category.isFood)) f: 4,
      RatingField.overall: 5,
    }, quantityMatched: matched, comment: 'وصلت التبرعات بحالة ممتازة.'), clientRequestId: newClientRequestId());
    expect(byCharity.direction, ReviewDirection.receiverReviewsDonor);
    expect((await charityDonations.get(d.id)).can(DonationAction.review), isFalse); // once per side (FR-ORR-04)

    // Donor → charity (FR-ORR-03).
    final (donorReviews, donorDonations) = await _repos('donator@ne3meh.test');
    expect((await donorDonations.get(d.id)).can(DonationAction.review), isTrue);
    final byDonor = await donorReviews.submit(d.id, ReviewInput(ratings: {
      for (final f in RatingField.of(ReviewDirection.donorReviewsReceiver, food: false)) f: 3,
    }), clientRequestId: newClientRequestId());
    expect(byDonor.reviewee.id, d.receiver.id);

    // The rating appears on the donor's profile (FR-ORR-05/06).
    final profile = await charityReviews.organizationReviews(d.donor.id);
    expect(profile.rating, isNotNull);
    expect(profile.items.first.id, byCharity.id); // newest first

    // The charity reports the donor's review of it; an administrator removes it (FR-ORR-07/09).
    await charityReviews.report(byDonor.id, 'The punctuality rating is unfair: the time was changed by phone.',
        clientRequestId: newClientRequestId());
    final (adminReviews, _) = await _repos('admin@ne3meh.test');
    final open = await adminReviews.reviewReports(status: ReportStatus.open);
    final report = open.items.firstWhere((r) => r.reviewId == byDonor.id);
    final (detail, review) = await adminReviews.reviewReport(report.id);
    expect((detail.type, review?.id), ('REVIEW', byDonor.id));
    final removed = await adminReviews.moderate(byDonor.id, ModerationDecision.remove, 'The rating describes a change both agreed to.');
    expect(removed.visibility, ReviewVisibility.removed);
    final charityPage = await donorReviews.organizationReviews(d.receiver.id);
    expect(charityPage.items.map((r) => r.id), isNot(contains(byDonor.id))); // visible only to administrators
    final adminPage = await adminReviews.organizationReviews(d.receiver.id);
    expect(adminPage.items.firstWhere((r) => r.id == byDonor.id).removed, isTrue);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
