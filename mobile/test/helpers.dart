import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ne3meh/app.dart';
import 'package:ne3meh/core/l10n/language.dart';
import 'package:ne3meh/features/auth/data/auth_repository.dart';
import 'package:ne3meh/features/auth/data/mock_auth_repository.dart';
import 'package:ne3meh/features/auth/providers/auth_controller.dart';
import 'package:ne3meh/features/aidie/data/mock_extraction_repository.dart';
import 'package:ne3meh/features/aidm/data/mock_match_repository.dart';
import 'package:ne3meh/features/aidm/data/mock_match_store.dart';
import 'package:ne3meh/features/aidm/providers/aidm_providers.dart';
import 'package:ne3meh/features/aidie/data/mock_extraction_store.dart';
import 'package:ne3meh/features/aidie/providers/aidie_providers.dart';
import 'package:ne3meh/features/cnm/data/mock_request_repository.dart';
import 'package:ne3meh/features/dcc/data/mock_donation_repository.dart';
import 'package:ne3meh/features/dcc/data/mock_donation_store.dart';
import 'package:ne3meh/features/dcc/providers/dcc_providers.dart';
import 'package:ne3meh/features/itr/data/mock_impact_repository.dart';
import 'package:ne3meh/features/itr/data/mock_impact_store.dart';
import 'package:ne3meh/features/itr/providers/itr_providers.dart';
import 'package:ne3meh/features/itr/screens/impact_screens.dart' show reportPollProvider;
import 'package:ne3meh/features/am/data/mock_admin_repository.dart';
import 'package:ne3meh/features/am/data/mock_admin_store.dart';
import 'package:ne3meh/features/am/providers/am_providers.dart';
import 'package:ne3meh/features/oqst/data/mock_tag_repository.dart';
import 'package:ne3meh/features/usvr/data/mock_volunteer_repository.dart';
import 'package:ne3meh/features/usvr/data/mock_volunteer_store.dart';
import 'package:ne3meh/features/usvr/providers/usvr_providers.dart';
import 'package:ne3meh/features/oqst/data/mock_tag_store.dart';
import 'package:ne3meh/features/oqst/providers/oqst_providers.dart';
import 'package:ne3meh/features/ora/data/mock_recognition_repository.dart';
import 'package:ne3meh/features/ora/data/mock_recognition_store.dart';
import 'package:ne3meh/features/ora/providers/ora_providers.dart';
import 'package:ne3meh/features/orr/data/mock_review_repository.dart';
import 'package:ne3meh/features/orr/data/mock_review_store.dart';
import 'package:ne3meh/features/orr/providers/orr_providers.dart';
import 'package:ne3meh/features/thc/data/mock_thc_repository.dart';
import 'package:ne3meh/features/thc/providers/thc_providers.dart';
import 'package:ne3meh/features/cnm/data/mock_request_store.dart';
import 'package:ne3meh/features/cnm/providers/cnm_providers.dart';
import 'package:ne3meh/features/dcm/data/mock_offer_repository.dart';
import 'package:ne3meh/features/dcm/data/mock_offer_store.dart';
import 'package:ne3meh/features/dcm/providers/dcm_providers.dart';
import 'package:ne3meh/features/na/data/mock_notification_repository.dart';
import 'package:ne3meh/features/na/data/push_service.dart';
import 'package:ne3meh/features/na/providers/na_providers.dart';
import 'package:ne3meh/features/ovam/data/mock_backend.dart';
import 'package:ne3meh/features/ovam/data/mock_ovam_repository.dart';
import 'package:ne3meh/features/ovam/data/models.dart';
import 'package:ne3meh/features/ovam/providers/ovam_providers.dart';
import 'package:ne3meh/features/ovam/providers/pickers.dart';

Future<void> initDates() async {
  await initializeDateFormatting('ar');
  await initializeDateFormatting('en');
}

/// Files and map points the fake pickers hand back (no file system, no map tiles in tests).
class FakePickers {
  PickedFile? nextFile = PickedFile(name: 'licence.pdf', bytes: MockBackend.samplePdf);
  GeoPoint? nextPoint = const GeoPoint(31.9539, 35.9106);
  int fileCalls = 0;
}

/// Pumps the whole app against the MockRepositories (CLAUDE.md §9), sharing one [MockBackend].
Future<ProviderContainer> pumpApp(
  WidgetTester tester, {
  MockBackend? backend,
  AuthRepository? repository,
  AppLanguage? deviceLanguage = AppLanguage.en,
  MemoryLanguageStore? store,
  FakePickers? pickers,
  FakePushService? push,
  MockOfferStore? offers,
  MockRequestStore? requests,
  MockExtractionStore? extractions,
  MockMatchStore? matches,
  MockDonationStore? donations,
  MockImpactStore? impact,
  MockReviewStore? reviews,
  MockRecognitionStore? recognition,
  MockTagStore? tags,
  MockVolunteerStore? volunteering,
  MockAdminStore? administration,
  ShareFile? share,
  DatePick? datePicker,
  TimePick? timePicker,
}) async {
  final b = backend ?? MockBackend();
  final offerStore = offers ?? extractions?.offers ?? MockOfferStore(b);
  final p = pickers ?? FakePickers();
  final donationStore = donations ?? reviews?.donations ?? MockDonationStore(b);
  final reviewStore = reviews ?? MockReviewStore(donationStore);
  final tagStore = tags ?? MockTagStore(b);
  final matchStore = matches ?? MockMatchStore(b);
  final recognitionStore = recognition ?? MockRecognitionStore(b, matches: matchStore);
  final languageStore = store ?? MemoryLanguageStore(deviceLanguage);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        mockBackendProvider.overrideWithValue(b),
        authRepositoryProvider.overrideWithValue(repository ?? MockAuthRepository(b)),
        ovamRepositoryProvider.overrideWithValue(MockOvamRepository(b)),
        notificationRepositoryProvider.overrideWithValue(MockNotificationRepository(b)),
        mockOfferStoreProvider.overrideWithValue(offerStore),
        offerRepositoryProvider.overrideWithValue(MockOfferRepository(offerStore)),
        extractionRepositoryProvider.overrideWithValue(MockExtractionRepository(extractions ?? MockExtractionStore(b, offerStore))),
        extractionPollProvider.overrideWithValue(null),
        requestRepositoryProvider.overrideWithValue(MockRequestRepository(requests ?? MockRequestStore(b))),
        matchRepositoryProvider.overrideWithValue(MockMatchRepository(matchStore)),
        tagRepositoryProvider.overrideWithValue(MockTagRepository(tagStore)),
        adminRepositoryProvider.overrideWithValue(MockAdminRepository(administration ?? MockAdminStore(b, donationStore))),
        volunteerRepositoryProvider.overrideWithValue(MockVolunteerRepository(volunteering ?? MockVolunteerStore(b))),
        recognitionRepositoryProvider.overrideWithValue(MockRecognitionRepository(recognitionStore)),
        donationRepositoryProvider.overrideWithValue(MockDonationRepository(donationStore)),
        thcRepositoryProvider.overrideWithValue(MockThcRepository(donationStore)),
        reviewRepositoryProvider.overrideWithValue(MockReviewRepository(reviewStore)),
        impactRepositoryProvider.overrideWithValue(MockImpactRepository(impact ?? MockImpactStore(b))),
        shareFileProvider.overrideWithValue(share ?? (bytes, name, type) async {}),
        reportPollProvider.overrideWithValue(Duration.zero),
        offerNowProvider.overrideWithValue(() => b.now),
        if (datePicker != null) datePickerProvider.overrideWithValue(datePicker),
        if (timePicker != null) timePickerProvider.overrideWithValue(timePicker),
        pushServiceProvider.overrideWithValue(push ?? FakePushService()),
        languageStoreProvider.overrideWithValue(languageStore),
        filePickerProvider.overrideWithValue(({required bool allowPdf}) async {
          p.fileCalls++;
          return p.nextFile;
        }),
        locationPickerProvider.overrideWithValue((_, _) async => p.nextPoint),
      ],
      child: const Ne3mehApp(),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(Ne3mehApp)));
}

Future<void> logIn(WidgetTester tester, String email, {String password = MockAuthRepository.password}) async {
  if (find.byKey(const Key('go-to-login')).evaluate().isNotEmpty) {
    await tapVisible(tester, find.byKey(const Key('go-to-login')));
  }
  await tester.enterText(find.descendant(of: find.byKey(const Key('email')), matching: find.byType(EditableText)), email);
  await tester.enterText(find.descendant(of: find.byKey(const Key('password')), matching: find.byType(EditableText)), password);
  await tapVisible(tester, find.byKey(const Key('login-submit')));
}

/// Scrolls the widget into view first (large text sizes and long forms push it below the fold).
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  // Lazy lists (home at large text, 2.14 placements above the buttons) build a widget only once it is near view.
  final vertical = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
  if (finder.evaluate().isEmpty && vertical.evaluate().isNotEmpty) {
    await tester.scrollUntilVisible(finder, 200, scrollable: vertical.first);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  // A toast at the bottom can cover a target scrolled to the edge (2.11 forms): bring it to the middle when possible.
  final inScroll = find.ancestor(of: finder, matching: find.byType(Scrollable));
  if (inScroll.evaluate().isNotEmpty) {
    await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
    await tester.pumpAndSettle();
  }
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// The text field whose label is [label].
Finder fieldByLabel(String label) => find.widgetWithText(TextFormField, label);

Future<void> fill(WidgetTester tester, String label, String text) async {
  final f = fieldByLabel(label);
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.enterText(f, text);
  await tester.pump();
}

TextDirection directionOf(WidgetTester tester) =>
    Directionality.of(tester.element(find.byType(Scaffold).first));

/// Opens an administrator screen from the app bar's menu (2.5–2.10 entries).
Future<void> openAdminMenu(WidgetTester tester, String key) async {
  await tapVisible(tester, find.byKey(const Key('admin-menu')));
  await tester.ensureVisible(find.byKey(Key(key))); // the menu scrolls once it is taller than the screen
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}
