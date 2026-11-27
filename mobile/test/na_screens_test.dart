import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/features/na/data/models.dart';
import 'package:ne3meh/features/na/data/push_service.dart';
import 'package:ne3meh/features/na/event_titles.dart';
import 'package:ne3meh/features/na/notification_text.dart';
import 'package:ne3meh/features/ovam/data/mock_backend.dart';
import 'package:ne3meh/features/ovam/data/models.dart' show AdminAction;
import 'package:ne3meh/l10n/app_localizations.dart';

import 'helpers.dart';

/// Module 2.8 screens against the MockRepository (STEP 3). Test names carry the requirement IDs.
void main() {
  setUpAll(initDates);

  Future<void> openCenter(WidgetTester tester) => tapVisible(tester, find.byKey(const Key('open-notifications')));

  String badge(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('unread-badge'))).data!;

  bool badgeShown(WidgetTester tester) =>
      tester.widget<Badge>(find.descendant(of: find.byKey(const Key('open-notifications')), matching: find.byType(Badge))).isLabelVisible;

  Future<void> logOut(WidgetTester tester) async {
    await tapVisible(tester, find.byKey(const Key('open-settings')));
    await tapVisible(tester, find.byKey(const Key('logout')));
    await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
  }

  group('FR-NA-05 notification center', () {
    testWidgets('FR-NA-05: the badge shows the unread count; the center lists newest first with unread marked', (tester) async {
      await pumpApp(tester);
      await logIn(tester, 'donator@ne3meh.test'); // Arabic account: 2 unread, 1 read
      expect(badge(tester), '2');
      await openCenter(tester);
      final tiles = tester.widgetList<ListTile>(find.byType(ListTile)).map((t) => t.key).toList();
      // NEW_MESSAGE (10 min ago) → MATCH_PROPOSED (1 h) → ACCOUNT_APPROVED (17 days).
      expect(tiles, [const Key('notification-mock-n-3'), const Key('notification-mock-n-2'), const Key('notification-mock-n-1')]);
      expect(find.byKey(const Key('unread-dot-mock-n-3')), findsOneWidget);
      expect(find.byKey(const Key('unread-dot-mock-n-2')), findsOneWidget);
      expect(find.byKey(const Key('read-dot-mock-n-1')), findsOneWidget);
      expect(find.text('رسالة جديدة'), findsOneWidget); // NEW_MESSAGE in the app language
      expect(find.text('من جمعية الخير الخيرية'), findsOneWidget); // the sender as entered
      expect(directionOf(tester), TextDirection.rtl);
    });

    testWidgets('FR-NA-05: tapping marks it read, lowers the badge and opens the related screen', (tester) async {
      final backend = MockBackend();
      await pumpApp(tester, backend: backend);
      await logIn(tester, 'school@ne3meh.test');
      backend.notify('mock-4', 'ACCOUNT_REACTIVATED', {}, targetType: 'ACCOUNT', targetId: 'mock-4');
      await openCenter(tester);
      expect(backend.unreadFor('school@ne3meh.test'), 2);
      await tapVisible(tester, find.text('Your account was reactivated'));
      expect(find.byKey(const Key('profile-name')), findsOneWidget); // ACCOUNT → own profile
      expect(backend.unreadFor('school@ne3meh.test'), 1);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('read-dot-mock-n-7')), findsOneWidget);
      // A target whose module has no screen yet keeps the center open (and still marks it read).
      await tapVisible(tester, find.text('New volunteer opportunity'));
      expect(find.byKey(const Key('notifications-title')), findsOneWidget);
      expect(backend.unreadFor('school@ne3meh.test'), 0);
    });

    testWidgets('FR-NA-05: mark all read clears the badge and disables the button', (tester) async {
      final backend = MockBackend();
      await pumpApp(tester, backend: backend);
      await logIn(tester, 'donator@ne3meh.test');
      await openCenter(tester);
      await tapVisible(tester, find.byKey(const Key('mark-all-read')));
      expect(backend.unreadFor('donator@ne3meh.test'), 0);
      expect(find.byKey(const Key('unread-dot-mock-n-3')), findsNothing);
      expect(tester.widget<IconButton>(find.byKey(const Key('mark-all-read'))).onPressed, isNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(badgeShown(tester), isFalse);
    });

    testWidgets('FR-NA-05: empty and error states', (tester) async {
      final backend = MockBackend();
      await pumpApp(tester, backend: backend);
      await logIn(tester, 'university@ne3meh.test'); // no notifications
      expect(badgeShown(tester), isFalse);
      await openCenter(tester);
      expect(find.text('No notifications yet'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      backend.failNext = const ApiException(ApiException.networkError);
      await openCenter(tester);
      expect(find.text('Retry'), findsOneWidget);
      await tapVisible(tester, find.text('Retry'));
      expect(find.text('No notifications yet'), findsOneWidget);
    });

    testWidgets('FR-NA-05: Pending and Rejected accounts reach the center from the status screen', (tester) async {
      await pumpApp(tester);
      await logIn(tester, 'rejected@ne3meh.test');
      expect(badge(tester), '1');
      await openCenter(tester);
      expect(find.text('Your registration was not approved'), findsOneWidget);
      expect(find.text('Reason: The licence image is unreadable. Please upload a clear copy.'), findsOneWidget);
    });

    testWidgets('FR-NA-05: the badge caps at 99+', (tester) async {
      final backend = MockBackend();
      for (var i = 0; i < 120; i++) {
        backend.notify('mock-5', 'NEW_MESSAGE', {});
      }
      await pumpApp(tester, backend: backend);
      await logIn(tester, 'university@ne3meh.test');
      expect(badge(tester), '99+');
    });
  });

  group('2.1 account events through 2.8', () {
    testWidgets('demo: an admin approves an org → its badge shows 1 and the center lists the approval', (tester) async {
      final backend = MockBackend();
      await pumpApp(tester, backend: backend);
      await logIn(tester, 'admin@ne3meh.test');
      await tapVisible(tester, find.byKey(const Key('account-mock-9')));
      await tapVisible(tester, find.byKey(const Key('action-approve')));
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await logOut(tester);
      await logIn(tester, 'hope@ne3meh.test');
      expect(badge(tester), '1');
      await openCenter(tester);
      expect(find.text('Your account was approved'), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('mark-all-read')));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(badgeShown(tester), isFalse);
    });

    testWidgets('FR-NA-04.1: an approved change request shows previous and new values', (tester) async {
      final backend = MockBackend();
      await pumpApp(tester, backend: backend);
      await logIn(tester, 'admin@ne3meh.test');
      await tapVisible(tester, find.text('Profile changes'));
      await tapVisible(tester, find.byKey(const Key('change-mock-cr-1')));
      await tapVisible(tester, find.byKey(const Key('cr-approve')));
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await logOut(tester);
      await logIn(tester, 'receiver@ne3meh.test'); // Arabic account
      await openCenter(tester);
      expect(find.text('تمت الموافقة على تعديل ملفك'), findsOneWidget);
      expect(find.text('تغيّر الاسم من جمعية الخير الخيرية إلى جمعية الخير للتنمية المجتمعية'), findsOneWidget);
    });

    testWidgets('FR-NA-02: a suspension sends no in-app notification and removes the device tokens', (tester) async {
      final backend = MockBackend();
      await pumpApp(tester, backend: backend);
      await logIn(tester, 'school@ne3meh.test');
      expect(backend.deviceTokens['fake-device-token-0001'], 'mock-4');
      backend.currentId = 'mock-1'; // the admin acts from another device
      backend.adminAccountAction('mock-4', AdminAction.suspend, reason: 'Complaint');
      backend.notify('mock-4', 'NEW_MESSAGE', {});
      expect(backend.unreadFor('school@ne3meh.test'), 1); // only the seeded one; nothing new reached it
      expect(backend.deviceTokens, isNot(contains('fake-device-token-0001')));
    });
  });

  group('PFR-NA-01 push', () {
    testWidgets('PFR-NA-01: the device token is registered after login and removed at logout', (tester) async {
      final backend = MockBackend();
      final push = FakePushService(deviceToken: 'token-abc-12345');
      await pumpApp(tester, backend: backend, push: push);
      await logIn(tester, 'school@ne3meh.test');
      expect(push.permissionRequests, 1);
      expect(backend.deviceTokens, {'token-abc-12345': 'mock-4'});
      await logOut(tester);
      expect(backend.deviceTokens, isEmpty);
    });

    testWidgets('PFR-NA-01: no permission → no token registered, the center still works', (tester) async {
      final backend = MockBackend();
      await pumpApp(tester, backend: backend, push: FakePushService(granted: false));
      await logIn(tester, 'school@ne3meh.test');
      expect(backend.deviceTokens, isEmpty);
      expect(badge(tester), '1');
    });

    testWidgets('PFR-NA-01: tapping a push while logged out opens its screen after login', (tester) async {
      final backend = MockBackend();
      final push = FakePushService();
      await pumpApp(tester, backend: backend, push: push);
      backend.notify('mock-4', 'ACCOUNT_REACTIVATED', {}, targetType: 'ACCOUNT', targetId: 'mock-4');
      push.tap(const PushMessage(notificationId: 'mock-n-7', eventCode: 'ACCOUNT_REACTIVATED', targetType: 'ACCOUNT', targetId: 'mock-4'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('go-to-login')), findsOneWidget); // still on the welcome screen
      await logIn(tester, 'school@ne3meh.test');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile-name')), findsOneWidget);
      expect(backend.unreadFor('school@ne3meh.test'), 1); // the tapped one is read
    });

    testWidgets('PFR-NA-01: a push in the foreground shows a banner and refreshes the badge', (tester) async {
      final backend = MockBackend();
      final push = FakePushService();
      await pumpApp(tester, backend: backend, push: push);
      await logIn(tester, 'school@ne3meh.test');
      expect(badge(tester), '1');
      backend.notify('mock-4', 'NEW_MESSAGE', {'sender_name': 'Hope Charity Society'}, targetType: 'MATCH', targetId: 'm-1');
      push.arrive(const PushMessage(notificationId: 'mock-n-7', eventCode: 'NEW_MESSAGE', title: 'New message'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('push-banner')), findsOneWidget);
      expect(badge(tester), '2');
      await tester.tap(find.text('View'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('notifications-title')), findsOneWidget); // MATCH has no screen yet → the center
    });
  });

  group('NFR-USAB-04/05 accessibility', () {
    for (final email in ['donator@ne3meh.test', 'school@ne3meh.test']) {
      testWidgets('the notification center fits 360 dp at 200% text ($email)', (tester) async {
        tester.view.physicalSize = const Size(360 * 3, 740 * 3);
        tester.view.devicePixelRatio = 3;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpApp(tester);
        await logIn(tester, email);
        await openCenter(tester);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the bell and unread rows have screen-reader labels', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester);
      await logIn(tester, 'school@ne3meh.test');
      // An icon button's tooltip is what TalkBack/VoiceOver read for it.
      final bell = tester.getSemantics(find.byKey(const Key('open-notifications')));
      expect('${bell.label} ${bell.tooltip}', contains('Notifications, 1 unread'));
      await openCenter(tester);
      expect(find.bySemanticsLabel(RegExp('^Unread')), findsWidgets);
      handle.dispose();
    });
  });

  group('FR-BIA-04 event texts', () {
    test('every in-app catalogue event has a title in Arabic and English', () async {
      for (final locale in const [Locale('en'), Locale('ar')]) {
        final l = await AppLocalizations.delegate.load(locale);
        for (final code in inAppEventCodes) {
          expect(eventTitle(l, code), isNotEmpty, reason: '$code ($locale)');
        }
      }
      expect(inAppEventCodes, hasLength(46));
    });

    test('Q-16: PROPOSAL_CANCELLED shows its reason code localized; an unknown code gets the generic title', () async {
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      final ar = await AppLocalizations.delegate.load(const Locale('ar'));
      expect(eventText(en, 'PROPOSAL_CANCELLED', {'reason': 'OFFER_EDITED'}).lines, ['Reason: The offer was edited']);
      expect(eventText(ar, 'PROPOSAL_CANCELLED', {'reason': 'REQUEST_CLOSED'}).lines, ['السبب: أُغلق الطلب']);
      expect(eventText(en, 'SOMETHING_NEW', {}).title, 'You have a new notification');
    });

    test('GR-14: user text in params is shown as entered, not translated', () async {
      final ar = await AppLocalizations.delegate.load(const Locale('ar'));
      final text = eventText(ar, 'CHANGE_REQUEST_REJECTED', {'reason': 'No proof attached', 'requested': {'name': 'Al-Amal Foods'}});
      expect(text.lines, ['الاسم المطلوب: Al-Amal Foods', 'السبب: No proof attached']);
    });
  });
}
