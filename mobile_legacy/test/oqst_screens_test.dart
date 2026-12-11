import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/features/auth/data/models.dart';
import 'package:ne3meh/features/oqst/data/mock_tag_store.dart';
import 'package:ne3meh/features/oqst/data/models.dart';
import 'package:ne3meh/features/ovam/data/mock_backend.dart';
import 'package:ne3meh/l10n/app_localizations.dart';

import 'helpers.dart';

/// Module 2.15 screens against the MockRepository (STEP 3).
void main() {
  setUpAll(initDates);

  late AppLocalizations en;
  setUpAll(() async {
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  final nowUtc = DateTime.utc(2026, 12, 1, 6);

  Future<MockTagStore> open(WidgetTester tester, String email) async {
    final backend = MockBackend(clock: () => nowUtc);
    final store = MockTagStore(backend);
    await pumpApp(tester, backend: backend, tags: store);
    await logIn(tester, email);
    return store;
  }

  Future<void> go(WidgetTester tester, String path) async {
    GoRouter.of(tester.element(find.byType(Scaffold).first)).push(path);
    await tester.pumpAndSettle();
  }

  void as(MockTagStore store, String email) => store.backend.login(email, MockBackend.password);

  group('display (FR-OQST-03/04/07)', () {
    testWidgets('FR-OQST-04/07: the profile shows name and icon, quality and contribution tags as separate groups', (tester) async {
      await open(tester, 'receiver@ne3meh.test');
      await go(tester, '/organizations/mock-2');
      expect(find.byKey(const Key('tag-VERIFIED')), findsOneWidget);
      expect(find.byKey(const Key('tag-TOP_CONTRIBUTOR')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('tags-quality')), matching: find.byKey(const Key('tag-VERIFIED'))), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('tags-contribution')), matching: find.byKey(const Key('tag-TOP_CONTRIBUTOR'))),
          findsOneWidget);
      expect(find.text('موثّقة'), findsOneWidget); // the Arabic name in the Arabic app
    });

    testWidgets('FR-OQST-04: tags show on the browse cards', (tester) async {
      await open(tester, 'receiver@ne3meh.test');
      await go(tester, '/browse');
      expect(find.byKey(const Key('tag-TOP_CONTRIBUTOR')), findsWidgets);
      expect(find.byKey(const Key('tag-VERIFIED')), findsWidgets);
    });

    testWidgets('FR-OQST-03: Verified is derived for every Approved account and disappears while restricted', (tester) async {
      final store = await open(tester, 'receiver@ne3meh.test');
      expect(store.holds('mock-4', 'VERIFIED'), isTrue); // a school
      store.backend.setStatus('donator@ne3meh.test', AccountStatus.suspended);
      expect(store.tagsFor('mock-2'), isEmpty);
    });
  });

  group('administrators (FR-OQST-01/02/03/06)', () {
    testWidgets('FR-OQST-03: approving the Premium recommendation adds the tag and notifies the organization', (tester) async {
      final store = await open(tester, 'admin@ne3meh.test');
      await openAdminMenu(tester, 'admin-tag-recommendations');
      expect(find.byKey(const Key('tagrec-mock-tag-rec-1')), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('tagrec-approve-mock-tag-rec-1')));
      expect(find.text(en.tagApproved), findsOneWidget);
      expect(find.text(en.noTagRecommendations), findsOneWidget);
      expect(store.holds('mock-2', 'PREMIUM'), isTrue);
      expect(store.backend.unreadFor('donator@ne3meh.test'), greaterThan(0));
      expect(() => store.approve('mock-tag-rec-1'), throwsA(isA<ApiException>().having((e) => e.currentStatus, 'status', 'APPROVED')));
    });

    testWidgets('FR-OQST-01/02: definitions by group; criteria and mode edited with the version; Verified is not editable', (tester) async {
      final store = await open(tester, 'admin@ne3meh.test');
      await openAdminMenu(tester, 'admin-tags');
      expect(find.byKey(const Key('tagdef-VERIFIED')), findsOneWidget);
      expect(find.byKey(const Key('tagdef-edit-VERIFIED')), findsNothing);
      await tapVisible(tester, find.byKey(const Key('tagdef-edit-HIGHLY_RATED')));
      await tester.enterText(find.byKey(const Key('criterion-min_reviews')), '6');
      await tapVisible(tester, find.byKey(const Key('tagmode-RECOMMENDED')));
      await tapVisible(tester, find.byKey(const Key('tag-save')));
      expect(find.text(en.tagSaved), findsOneWidget);
      final def = store.tags().firstWhere((t) => t.code == 'HIGHLY_RATED');
      expect((def.mode, def.criteria['min_reviews'], def.version), (TagMode.recommended, 6, 2));
      expect(() => store.updateTag('HIGHLY_RATED', mode: TagMode.automatic, criteria: {'min_average': 4.5, 'min_reviews': 5}, expectedVersion: 1),
          throwsA(isA<ApiException>().having((e) => e.code, 'code', 'TAG_CHANGED')));
      expect(() => store.updateTag('HIGHLY_RATED', mode: TagMode.automatic, criteria: {'min_average': 6, 'min_reviews': 5}, expectedVersion: 2),
          throwsA(isA<ApiException>().having((e) => e.fields.single.field, 'field', 'min_average')));
      expect(() => store.updateTag('VERIFIED', mode: TagMode.automatic, criteria: {}, expectedVersion: 1),
          throwsA(isA<ApiException>().having((e) => e.currentStatus, 'status', 'DERIVED')));
    });

    testWidgets('FR-OQST-06: revoke with a reason hides the tag; re-enable brings Verified back at once', (tester) async {
      final store = await open(tester, 'admin@ne3meh.test');
      await go(tester, '/admin/accounts/mock-2');
      await tapVisible(tester, find.byKey(const Key('tag-revoke-TOP_CONTRIBUTOR')));
      await tapVisible(tester, find.byKey(const Key('dialog-confirm'))); // no reason
      expect(store.holds('mock-2', 'TOP_CONTRIBUTOR'), isTrue);
      await tapVisible(tester, find.byKey(const Key('tag-revoke-TOP_CONTRIBUTOR')));
      await tester.enterText(find.byKey(const Key('tag-revoke-reason')), 'Under investigation.');
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(find.text(en.tagRevoked), findsOneWidget);
      expect(store.holds('mock-2', 'TOP_CONTRIBUTOR'), isFalse);
      expect(() => store.revoke('mock-2', 'TOP_CONTRIBUTOR', 'again'), throwsA(isA<ApiException>().having((e) => e.currentStatus, 's', 'REVOKED')));
      store.reEnable('mock-2', 'TOP_CONTRIBUTOR');
      expect(store.holds('mock-2', 'TOP_CONTRIBUTOR'), isFalse); // waits for the next reassessment (D-30)
      store.revoke('mock-2', 'VERIFIED', 'Document under review.');
      expect(store.holds('mock-2', 'VERIFIED'), isFalse);
      store.reEnable('mock-2', 'VERIFIED');
      expect(store.holds('mock-2', 'VERIFIED'), isTrue);
      expect(() => store.reEnable('mock-2', 'VERIFIED'), throwsA(isA<ApiException>().having((e) => e.currentStatus, 's', 'ACTIVE')));
      expect(() => store.revoke('mock-3', 'PREMIUM', 'x'), throwsA(isA<ApiException>().having((e) => e.fields.single.field, 'f', 'code')));
      as(store, 'receiver@ne3meh.test');
      expect(() => store.revoke('mock-2', 'VERIFIED', 'x'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'FORBIDDEN')));
    });
  });

  testWidgets('FR-BIA-02: the profile tags and the tag screens are RTL and fit 360 dp at 200% text', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 740 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, 'receiver@ne3meh.test');
    await go(tester, '/organizations/mock-2');
    expect(directionOf(tester), TextDirection.rtl);
    expect(tester.takeException(), isNull);
  });
}
