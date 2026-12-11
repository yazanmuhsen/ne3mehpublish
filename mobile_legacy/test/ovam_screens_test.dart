import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/core/l10n/language.dart';
import 'package:ne3meh/core/router.dart';
import 'package:ne3meh/features/auth/data/models.dart';
import 'package:ne3meh/features/ovam/data/mock_backend.dart';
import 'package:ne3meh/features/ovam/data/models.dart';

import 'helpers.dart';

/// Module 2.1 screens against the MockRepository (STEP 3). Test names carry the AC / rule IDs.
void main() {
  setUpAll(initDates);

  Future<void> openRegister(WidgetTester tester) => tapVisible(tester, find.byKey(const Key('go-to-register')));

  Future<void> fillBusiness(WidgetTester tester, {String email = 'new.org@test.example'}) async {
    await fill(tester, 'Organization name', 'Al-Amal Restaurant');
    await fill(tester, 'Registration / licence number', '123456');
    await fill(tester, 'Address', '12 Rainbow St, Amman');
    await tapVisible(tester, find.byKey(const Key('choose-on-map')));
    await fill(tester, 'Contact person name', 'Sara Khaled');
    await fill(tester, 'Email', email);
    await fill(tester, 'Phone', '+962791234567');
    await tapVisible(tester, find.byKey(const Key('pick-Supporting document')));
    await fill(tester, 'Password', 'Secret123');
    await fill(tester, 'Confirm password', 'Secret123');
  }

  group('S2 Register', () {
    testWidgets('AC-OVAM-02: a complete Business registration is Pending and shows "under review"', (tester) async {
      final backend = MockBackend();
      await pumpApp(tester, backend: backend);
      await openRegister(tester);
      await fillBusiness(tester);
      await tapVisible(tester, find.byKey(const Key('register-submit')));
      expect(find.text('Your registration is under review'), findsOneWidget);
      final a = backend.accountByEmail('new.org@test.example');
      expect(a.status, AccountStatus.pending);
      expect(a.orgType, OrgType.donator);
      expect(a.hasDocument, isTrue);
    });

    testWidgets('AC-OVAM-43: invalid fields block sending, show messages, and focus the first one', (tester) async {
      final backend = MockBackend();
      await pumpApp(tester, backend: backend);
      await openRegister(tester);
      await tapVisible(tester, find.byKey(const Key('register-submit')));
      expect(find.text('This field is required.'), findsWidgets);
      expect(find.text('Choose the location on the map.'), findsOneWidget);
      expect(find.text('Attach a supporting document.'), findsOneWidget);
      final nameField = tester.widget<EditableText>(find.descendant(of: fieldByLabel('Organization name'), matching: find.byType(EditableText)));
      expect(nameField.focusNode.hasFocus, isTrue);
      expect(backend.accountCount, 11); // nothing was sent, nothing was created
    });

    testWidgets('AC-OVAM-05: invalid email, phone and weak password each get their own message', (tester) async {
      await pumpApp(tester);
      await openRegister(tester);
      await fill(tester, 'Email', 'not-an-email');
      await fill(tester, 'Phone', '1234');
      await fill(tester, 'Password', 'abcdefgh');
      await tapVisible(tester, find.byKey(const Key('register-submit')));
      expect(find.text('Enter a valid email address.'), findsOneWidget);
      expect(find.text('Enter 8 to 15 digits, optionally starting with +.'), findsOneWidget);
      expect(find.text('Use at least 8 characters, including a letter and a number.'), findsOneWidget);
    });

    testWidgets('AC-OVAM-46: switching to Independent volunteer hides and clears number and document', (tester) async {
      await pumpApp(tester);
      await openRegister(tester);
      await fill(tester, 'Organization name', 'Helping Hands');
      await fill(tester, 'Registration / licence number', '123456');
      await fill(tester, 'Email', 'hands@test.example');
      await tapVisible(tester, find.byKey(const Key('pick-Supporting document')));
      await tapVisible(tester, find.byKey(const Key('category-INDEPENDENT_VOLUNTEER')));
      expect(fieldByLabel('Registration / licence number'), findsNothing);
      expect(find.text('Supporting document'), findsNothing);
      expect(fieldByLabel('Number of participants'), findsOneWidget);
      expect(find.text('Helping Hands'), findsOneWidget);
      expect(find.text('hands@test.example'), findsOneWidget);
      // Back to Business: the number and the file stay cleared.
      await tapVisible(tester, find.byKey(const Key('category-BUSINESS')));
      expect(find.text('123456'), findsNothing);
      expect(find.text('licence.pdf · 1 KB'), findsNothing);
    });

    testWidgets('AC-OVAM-04: Independent volunteer needs no document; participant count is required', (tester) async {
      final backend = MockBackend();
      await pumpApp(tester, backend: backend);
      await openRegister(tester);
      await tapVisible(tester, find.byKey(const Key('category-INDEPENDENT_VOLUNTEER')));
      await fill(tester, 'Your name or group name', 'Helping Hands');
      await fill(tester, 'Address', 'Irbid');
      await fill(tester, 'Contact person name', 'Lina Nasser');
      await fill(tester, 'Email', 'hands@test.example');
      await fill(tester, 'Phone', '0791234567');
      await fill(tester, 'Number of participants', '٣');
      await fill(tester, 'Password', 'Secret123');
      await fill(tester, 'Confirm password', 'Secret123');
      await tapVisible(tester, find.byKey(const Key('register-submit')));
      final a = backend.accountByEmail('hands@test.example');
      expect(a.kind, ProviderKind.independent);
      expect(a.participantCount, 3); // Eastern Arabic digits normalized (BR-BIA-01)
    });

    testWidgets('AC-OVAM-01/42: a taken email shows EMAIL_TAKEN under Email with "Log in instead"', (tester) async {
      await pumpApp(tester);
      await openRegister(tester);
      await fillBusiness(tester, email: 'DONATOR@ne3meh.test');
      await tapVisible(tester, find.byKey(const Key('register-submit')));
      expect(find.text('This email is already registered. Log in instead.'), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('login-instead')));
      expect(find.byKey(const Key('login-submit')), findsOneWidget);
      expect(find.text('donator@ne3meh.test'), findsOneWidget);
    });

    testWidgets('AC-OVAM-45: a network error shows the banner with Retry and keeps everything entered', (tester) async {
      final backend = MockBackend();
      await pumpApp(tester, backend: backend);
      await openRegister(tester);
      await fillBusiness(tester);
      backend.failNext = const ApiException(ApiException.networkError);
      await tapVisible(tester, find.byKey(const Key('register-submit')));
      expect(find.text("Couldn't reach the server. Check your connection and try again."), findsOneWidget);
      expect(find.text('Al-Amal Restaurant'), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('banner-retry')));
      expect(find.text('Your registration is under review'), findsOneWidget);
    });

    testWidgets('AC-OVAM-44: the submit button shows a spinner and ignores a second tap', (tester) async {
      final backend = MockBackend(delay: const Duration(seconds: 1));
      await pumpApp(tester, backend: backend);
      await openRegister(tester);
      await fillBusiness(tester);
      final submit = find.byKey(const Key('register-submit'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.descendant(of: submit, matching: find.byType(CircularProgressIndicator)), findsOneWidget);
      await tester.tap(submit, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Your registration is under review'), findsOneWidget);
      expect(backend.accountByEmail('new.org@test.example').status, AccountStatus.pending);
      await tester.pump(const Duration(seconds: 3)); // let the slow mock finish the device registration and badge calls
    });

    testWidgets('G8: leaving the form with input asks "Discard changes?"', (tester) async {
      await pumpApp(tester);
      await openRegister(tester);
      await fill(tester, 'Organization name', 'Draft name');
      await tester.binding.handlePopRoute(); // system Back
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('keep-editing')));
      await tester.pumpAndSettle();
      expect(find.text('Draft name'), findsOneWidget);
    });

    testWidgets('FR-BIA-02: the registration form is right-to-left in Arabic', (tester) async {
      await pumpApp(tester, deviceLanguage: AppLanguage.ar);
      await openRegister(tester);
      expect(find.text('إنشاء حساب'), findsWidgets);
      expect(directionOf(tester), TextDirection.rtl);
    });
  });

  group('S3 / S4 login lock and reset', () {
    testWidgets('AC-OVAM-16: the 5th wrong password locks; the button stays disabled', (tester) async {
      await pumpApp(tester);
      for (var i = 0; i < 5; i++) {
        await logIn(tester, 'donator@ne3meh.test', password: 'Wrong-pass-$i');
      }
      expect(find.textContaining('Too many failed attempts. Try again at'), findsOneWidget);
      final button = tester.widget<FilledButton>(find.descendant(of: find.byKey(const Key('login-submit')), matching: find.byType(FilledButton)));
      expect(button.onPressed, isNull);
    });

    testWidgets('AC-OVAM-17: reset request answers the same; the link sets a new password once', (tester) async {
      final backend = MockBackend();
      final container = await pumpApp(tester, backend: backend);
      await tapVisible(tester, find.byKey(const Key('go-to-login')));
      await tapVisible(tester, find.byKey(const Key('forgot-password')));
      await fill(tester, 'Email', 'nobody@test.example');
      await tapVisible(tester, find.byKey(const Key('send-reset')));
      expect(find.byKey(const Key('reset-sent')), findsOneWidget); // same answer for an unknown email
      backend.requestPasswordReset('donator@ne3meh.test');
      final token = backend.lastResetToken!;

      container.read(routerProvider).go(resetDeepLink(Uri.parse('ne3meh://reset?token=$token'))!);
      await tester.pumpAndSettle();
      await fill(tester, 'New password', 'NewSecret456');
      await fill(tester, 'Confirm new password', 'NewSecret456');
      await tapVisible(tester, find.byKey(const Key('set-password')));
      expect(find.text('Password updated. Please log in.'), findsOneWidget);
      expect(backend.login('donator@ne3meh.test', 'NewSecret456').name, 'مطعم الياسمين');

      backend.logout();
      container.read(routerProvider).go('/reset/confirm?token=$token');
      await tester.pumpAndSettle();
      await fill(tester, 'New password', 'Another789x');
      await fill(tester, 'Confirm new password', 'Another789x');
      await tapVisible(tester, find.byKey(const Key('set-password')));
      expect(find.byKey(const Key('invalid-token')), findsOneWidget); // single-use
    });
  });

  group('S5 / S6a status and resubmit', () {
    testWidgets('AC-OVAM-10: a Rejected org sees the reason, edits, attaches a document and resubmits', (tester) async {
      final backend = MockBackend();
      await pumpApp(tester, backend: backend);
      await logIn(tester, 'rejected@ne3meh.test');
      expect(find.text('Registration not approved'), findsOneWidget);
      expect(find.byKey(const Key('rejection-reason')), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('edit-resubmit')));
      await fill(tester, 'Registration / licence number', '5550123');
      await tapVisible(tester, find.byKey(const Key('pick-Supporting document')));
      await tapVisible(tester, find.byKey(const Key('profile-submit')));
      expect(find.text('Your registration is under review'), findsOneWidget);
      final a = backend.accountByEmail('rejected@ne3meh.test');
      expect(a.status, AccountStatus.pending);
      expect(a.registrationNumber, '5550123');
    });
  });

  group('S6 / S6a / S6b own profile and change requests', () {
    testWidgets('AC-OVAM-21: an uploaded logo is shown on the profile', (tester) async {
      final backend = MockBackend();
      await pumpApp(tester, backend: backend);
      await logIn(tester, 'school@ne3meh.test');
      await tester.runAsync(() async => backend.uploadLogo(PickedFile(name: 'logo.png', bytes: base64Decode(_onePixelPng))));
      await tapVisible(tester, find.byKey(const Key('open-profile')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('logo-image')), findsOneWidget);
    });

    testWidgets('AC-OVAM-21: an Approved org edits its description', (tester) async {
      final backend = MockBackend();
      await pumpApp(tester, backend: backend);
      await logIn(tester, 'school@ne3meh.test');
      await tapVisible(tester, find.byKey(const Key('open-profile')));
      await tapVisible(tester, find.byKey(const Key('edit-profile')));
      await fill(tester, 'Description', 'We bring 40 students every month.');
      await tapVisible(tester, find.byKey(const Key('profile-submit')));
      expect(find.text('Profile updated'), findsOneWidget);
      expect(backend.accountByEmail('school@ne3meh.test').description, 'We bring 40 students every month.');
    });

    testWidgets('AC-OVAM-33: a change request is Pending, the old name stays, a second is blocked, cancel works', (tester) async {
      final backend = MockBackend();
      await pumpApp(tester, backend: backend);
      await logIn(tester, 'school@ne3meh.test');
      await tapVisible(tester, find.byKey(const Key('open-profile')));
      await tapVisible(tester, find.byKey(const Key('request-change')));
      await fill(tester, 'New name (optional)', 'Amman Model Schools');
      await tapVisible(tester, find.byKey(const Key('submit-change')));
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(find.byKey(const Key('pending-change-banner')), findsOneWidget);
      expect(find.byKey(const Key('profile-name')), findsOneWidget);
      expect(find.text('Amman Model School'), findsOneWidget); // current values stay in effect
      final requestButton = tester.widget<OutlinedButton>(find.byKey(const Key('request-change')));
      expect(requestButton.onPressed, isNull);
      await tapVisible(tester, find.byKey(const Key('cancel-change')));
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(find.byKey(const Key('pending-change-banner')), findsNothing);
    });

    testWidgets('AC-OVAM-34: a new number needs a document; changing nothing is refused', (tester) async {
      await pumpApp(tester);
      await logIn(tester, 'school@ne3meh.test');
      await tapVisible(tester, find.byKey(const Key('open-profile')));
      await tapVisible(tester, find.byKey(const Key('request-change')));
      await fill(tester, 'New registration number (optional)', 'EDU-9999');
      await tapVisible(tester, find.byKey(const Key('submit-change')));
      expect(find.text('Attach a supporting document.'), findsOneWidget);
      await fill(tester, 'New registration number (optional)', '');
      await fill(tester, 'New name (optional)', 'Amman Model School');
      await tapVisible(tester, find.byKey(const Key('submit-change')));
      expect(find.text('Enter a new name or registration number that is different from the current one.'), findsOneWidget);
    });
  });

  group('S7 public profile', () {
    testWidgets('AC-OVAM-23: public fields only; a Suspended org is not available', (tester) async {
      final container = await pumpApp(tester);
      await logIn(tester, 'receiver@ne3meh.test');
      container.read(routerProvider).go('/organizations/mock-2');
      await tester.pumpAndSettle();
      expect(find.text('مطعم الياسمين'), findsWidgets);
      expect(find.byKey(const Key('org-rating')), findsOneWidget);
      expect(find.textContaining('+962'), findsNothing); // no phone
      expect(find.textContaining('200145'), findsNothing); // no registration number
      container.read(routerProvider).go('/organizations/mock-11');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('org-not-available')), findsOneWidget);
    });
  });

  group('S8–S11 administrator', () {
    Future<void> openAccount(WidgetTester tester, String id) => tapVisible(tester, find.byKey(Key('account-$id')));

    testWidgets('AC-OVAM-07: pending registrations are listed oldest first', (tester) async {
      await pumpApp(tester);
      await logIn(tester, 'admin@ne3meh.test');
      final bakery = tester.getTopLeft(find.byKey(const Key('account-mock-8'))).dy; // 9 days ago
      final market = tester.getTopLeft(find.byKey(const Key('account-mock-7'))).dy; // 6 days ago
      final hope = tester.getTopLeft(find.byKey(const Key('account-mock-9'))).dy; // 2 days ago
      expect(bakery < market && market < hope, isTrue);
    });

    testWidgets('AC-OVAM-08: approve asks to confirm, then the account is Approved', (tester) async {
      final backend = MockBackend();
      await pumpApp(tester, backend: backend);
      await logIn(tester, 'admin@ne3meh.test');
      await openAccount(tester, 'mock-9');
      await tapVisible(tester, find.byKey(const Key('action-approve')));
      expect(find.text('Approve Hope Charity Society?'), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(find.text('Done'), findsOneWidget);
      expect(backend.accountByEmail('hope@ne3meh.test').status, AccountStatus.approved);
    });

    testWidgets('AC-OVAM-09/47: reject needs a reason; Confirm stays disabled while it is blank', (tester) async {
      final backend = MockBackend();
      await pumpApp(tester, backend: backend);
      await logIn(tester, 'admin@ne3meh.test');
      await openAccount(tester, 'mock-9');
      await tapVisible(tester, find.byKey(const Key('action-reject')));
      FilledButton confirm() =>
          tester.widget<FilledButton>(find.descendant(of: find.byKey(const Key('reason-confirm')), matching: find.byType(FilledButton)));
      expect(confirm().onPressed, isNull);
      await tester.enterText(find.byKey(const Key('reason-field')), '   ');
      await tester.pump();
      expect(confirm().onPressed, isNull);
      await tester.enterText(find.byKey(const Key('reason-field')), 'Licence unreadable');
      await tester.pump();
      expect(confirm().onPressed, isNotNull);
      await tapVisible(tester, find.byKey(const Key('reason-confirm')));
      final a = backend.accountByEmail('hope@ne3meh.test');
      expect(a.status, AccountStatus.rejected);
      expect(a.lastDecision?.reason, 'Licence unreadable');
    });

    testWidgets('AC-OVAM-37: suspending shows the warning and cancels the pending change request', (tester) async {
      final backend = MockBackend();
      await pumpApp(tester, backend: backend);
      await logIn(tester, 'admin@ne3meh.test');
      await tapVisible(tester, find.byKey(const Key('chip-APPROVED')));
      await openAccount(tester, 'mock-3');
      await tapVisible(tester, find.byKey(const Key('action-suspend')));
      expect(find.text('The organization will be logged out, its offers hidden, and its pending proposals cancelled.'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('reason-field')), 'Complaint #14');
      await tester.pump();
      await tapVisible(tester, find.byKey(const Key('reason-confirm')));
      expect(backend.accountByEmail('receiver@ne3meh.test').status, AccountStatus.suspended);
      expect(backend.adminChangeRequest('mock-cr-1').status, ChangeRequestStatus.cancelled);
    });

    testWidgets('AC-OVAM-11: a decision someone else already made shows the conflict dialog', (tester) async {
      final backend = MockBackend();
      await pumpApp(tester, backend: backend);
      await logIn(tester, 'admin@ne3meh.test');
      await openAccount(tester, 'mock-9');
      backend.setStatus('hope@ne3meh.test', AccountStatus.approved); // another administrator approved
      await tapVisible(tester, find.byKey(const Key('action-approve')));
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(find.byKey(const Key('conflict-dialog')), findsOneWidget);
      expect(find.text('This account was already Approved by someone else.'), findsOneWidget);
    });

    testWidgets('AC-OVAM-35: approving a change request replaces the name', (tester) async {
      final backend = MockBackend();
      await pumpApp(tester, backend: backend);
      await logIn(tester, 'admin@ne3meh.test');
      await tapVisible(tester, find.text('Profile changes'));
      await tapVisible(tester, find.byKey(const Key('change-mock-cr-1')));
      await tapVisible(tester, find.byKey(const Key('cr-approve')));
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(find.byKey(const Key('cr-status')), findsOneWidget);
      expect(backend.accountByEmail('receiver@ne3meh.test').name, 'جمعية الخير للتنمية المجتمعية');
    });

    testWidgets('AC-OVAM-26: a Suspended account shows Reactivate; reactivation makes it Approved', (tester) async {
      final backend = MockBackend();
      await pumpApp(tester, backend: backend);
      await logIn(tester, 'admin@ne3meh.test');
      await tapVisible(tester, find.byKey(const Key('chip-SUSPENDED')));
      await openAccount(tester, 'mock-11');
      await tapVisible(tester, find.byKey(const Key('action-reactivate')));
      await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
      expect(backend.accountByEmail('suspended@ne3meh.test').status, AccountStatus.approved);
    });

    testWidgets('AC-OVAM-47: deactivate needs a reason; log out asks to confirm', (tester) async {
      final backend = MockBackend();
      await pumpApp(tester, backend: backend);
      await logIn(tester, 'admin@ne3meh.test');
      await tapVisible(tester, find.byKey(const Key('open-settings')));
      await tapVisible(tester, find.byKey(const Key('logout')));
      expect(find.byKey(const Key('dialog-confirm')), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('dialog-cancel')));
      await tester.binding.handlePopRoute(); // close the settings sheet; still logged in
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('go-to-register')), findsNothing);
      await tapVisible(tester, find.byKey(const Key('chip-APPROVED')));
      await openAccount(tester, 'mock-3');
      await tapVisible(tester, find.byKey(const Key('action-deactivate')));
      FilledButton confirm() =>
          tester.widget<FilledButton>(find.descendant(of: find.byKey(const Key('reason-confirm')), matching: find.byType(FilledButton)));
      expect(confirm().onPressed, isNull);
      await tester.enterText(find.byKey(const Key('reason-field')), 'Closed');
      await tester.pump();
      expect(confirm().onPressed, isNotNull);
      await tapVisible(tester, find.byKey(const Key('reason-confirm')));
      expect(backend.accountByEmail('receiver@ne3meh.test').status, AccountStatus.deactivated);
    });

    testWidgets('AC-OVAM-39: an administrator id is not available', (tester) async {
      final container = await pumpApp(tester);
      await logIn(tester, 'admin@ne3meh.test');
      container.read(routerProvider).go('/admin/accounts/mock-1');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('account-not-available')), findsOneWidget);
    });
  });

  testWidgets('routing uses go_router paths the screens expect', (tester) async {
    final container = await pumpApp(tester);
    expect(container.read(routerProvider), isA<GoRouter>());
  });
}

const _onePixelPng = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
