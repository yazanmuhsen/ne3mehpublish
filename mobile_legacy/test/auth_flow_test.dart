import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ne3meh/core/api/api_client.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/core/l10n/language.dart';
import 'package:ne3meh/features/auth/data/mock_auth_repository.dart';
import 'package:ne3meh/features/auth/data/models.dart';

import 'helpers.dart';

void main() {
  setUpAll(initDates);

  group('welcome and language (FR-BIA-02, FR-BIA-03)', () {
    testWidgets('English is left-to-right', (tester) async {
      await pumpApp(tester, deviceLanguage: AppLanguage.en);
      expect(find.text('Welcome to Ne3meh'), findsOneWidget);
      expect(directionOf(tester), TextDirection.ltr);
    });

    testWidgets('switching to Arabic flips to right-to-left and is remembered on the device', (tester) async {
      final store = MemoryLanguageStore(AppLanguage.en);
      await pumpApp(tester, store: store);
      await tester.tap(find.byKey(const Key('lang-ar')));
      await tester.pumpAndSettle();
      expect(find.text('أهلاً بك في نعمة'), findsOneWidget);
      expect(directionOf(tester), TextDirection.rtl);
      expect(store.saved, AppLanguage.ar);

      await tester.tap(find.byKey(const Key('lang-en')));
      await tester.pumpAndSettle();
      expect(directionOf(tester), TextDirection.ltr);
    });

    testWidgets('language switch is reachable from the login screen settings', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.byKey(const Key('go-to-login')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('open-settings')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lang-ar')));
      await tester.pumpAndSettle();
      expect(directionOf(tester), TextDirection.rtl);
    });

    testWidgets("the account's saved language is applied at login (FR-BIA-03.2)", (tester) async {
      await pumpApp(tester, deviceLanguage: AppLanguage.en);
      await logIn(tester, 'donator@ne3meh.test'); // account language: Arabic
      expect(find.text('المتبرع'), findsOneWidget);
      expect(directionOf(tester), TextDirection.rtl);
    });

    testWidgets('a change while logged in is saved to the account', (tester) async {
      final repo = MockAuthRepository();
      await pumpApp(tester, repository: repo);
      await logIn(tester, 'admin@ne3meh.test');
      await tester.tap(find.byKey(const Key('open-settings')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lang-ar')));
      await tester.pumpAndSettle();
      expect((await repo.me()).language, AppLanguage.ar);
    });
  });

  group('login and routing by role and status (GR-01)', () {
    final homes = {
      'university@ne3meh.test': 'Volunteer provider',
      'school@ne3meh.test': 'Volunteer provider',
      'volunteer@ne3meh.test': 'Volunteer provider',
    };
    homes.forEach((email, title) {
      testWidgets('$email lands on the $title home', (tester) async {
        await pumpApp(tester);
        await logIn(tester, email);
        expect(find.byKey(const Key('home-title')), findsOneWidget);
        expect(find.text(title), findsOneWidget);
      });
    });

    testWidgets('receiver lands on the charity home', (tester) async {
      await pumpApp(tester);
      await logIn(tester, 'receiver@ne3meh.test');
      expect(find.text('الجمعية'), findsOneWidget); // account language Arabic
    });

    testWidgets('pending account sees only the status screen', (tester) async {
      await pumpApp(tester);
      await logIn(tester, 'pending@ne3meh.test');
      expect(find.text('تسجيلك قيد المراجعة'), findsOneWidget);
      expect(find.byKey(const Key('home-title')), findsNothing);
    });

    testWidgets('rejected account sees the rejected status', (tester) async {
      await pumpApp(tester);
      await logIn(tester, 'rejected@ne3meh.test');
      expect(find.text('Registration not approved'), findsOneWidget);
    });

    testWidgets('"Check again" moves an approved account to its home', (tester) async {
      final repo = MockAuthRepository();
      await pumpApp(tester, repository: repo);
      await logIn(tester, 'pending@ne3meh.test');
      repo.setStatus('pending@ne3meh.test', AccountStatus.approved);
      await tester.tap(find.byKey(const Key('check-again')));
      await tester.pumpAndSettle();
      expect(find.text('المتبرع'), findsOneWidget);
    });

    testWidgets('wrong password shows the localized INVALID_CREDENTIALS message', (tester) async {
      await pumpApp(tester);
      await logIn(tester, 'admin@ne3meh.test', password: 'wrong-password-1');
      expect(find.text('Email or password is incorrect.'), findsOneWidget);
    });

    testWidgets('wrong password message in Arabic', (tester) async {
      await pumpApp(tester, deviceLanguage: AppLanguage.ar);
      await logIn(tester, 'admin@ne3meh.test', password: 'wrong-password-1');
      expect(find.text('البريد الإلكتروني أو كلمة المرور غير صحيحة.'), findsOneWidget);
    });

    testWidgets('suspended account is refused at login', (tester) async {
      await pumpApp(tester);
      await logIn(tester, 'suspended@ne3meh.test');
      expect(find.text('This account is suspended. Check your email for details.'), findsOneWidget);
    });

    testWidgets('empty fields are required', (tester) async {
      await pumpApp(tester);
      await logIn(tester, '', password: '');
      expect(find.text('This field is required.'), findsNWidgets(2));
    });

    testWidgets('administrator lands on the review queue (AC-OVAM-14, A-OVAM-18)', (tester) async {
      await pumpApp(tester);
      await logIn(tester, 'admin@ne3meh.test');
      expect(find.byKey(const Key('admin-queue-title')), findsOneWidget);
    });

    testWidgets('logout from settings asks to confirm, then returns to welcome (G7, S6)', (tester) async {
      await pumpApp(tester);
      await logIn(tester, 'donator@ne3meh.test');
      await tester.tap(find.byKey(const Key('open-settings')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('logout')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('dialog-confirm')), findsOneWidget);
      await tester.tap(find.byKey(const Key('dialog-confirm')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('go-to-login')), findsOneWidget);
    });
  });

  testWidgets('AC-OVAM-38: a session the backend ends sends the user to login with the reason', (tester) async {
    final container = await pumpApp(tester);
    await logIn(tester, 'school@ne3meh.test');
    expect(find.byKey(const Key('home-title')), findsOneWidget);
    container.read(sessionEventsProvider).report('ACCOUNT_SUSPENDED');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('login-submit')), findsOneWidget);
    expect(find.text('This account is suspended. Check your email for details.'), findsOneWidget);
  });

  testWidgets('startup error state with retry when the server cannot be reached', (tester) async {
    final repo = _FailingRestoreRepository();
    await pumpApp(tester, repository: repo);
    expect(find.byKey(const Key('splash-error')), findsOneWidget);
    expect(find.text("Couldn't reach the server. Check your connection and try again."), findsOneWidget);
    repo.fail = false;
    await tester.tap(find.byKey(const Key('splash-retry')));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to Ne3meh'), findsOneWidget);
  });

  testWidgets('home shows the date with a localized month and Western digits (BR-BIA-01)', (tester) async {
    await pumpApp(tester);
    await logIn(tester, 'donator@ne3meh.test');
    final text = tester.widget<Text>(find.byKey(const Key('today'))).data!;
    expect(RegExp(r'[٠-٩۰-۹]').hasMatch(text), isFalse);
    expect(RegExp(r'\d').hasMatch(text), isTrue);
  });

  group('accessibility (NFR-USAB-04/05)', () {
    for (final (name, email) in [
      ('welcome', null),
      ('admin home', 'admin@ne3meh.test'),
      ('status', 'pending@ne3meh.test'),
    ]) {
      for (final language in AppLanguage.values) {
        testWidgets('$name fits 360 dp at 200% text (${language.name})', (tester) async {
          tester.view.physicalSize = const Size(360 * 3, 740 * 3);
          tester.view.devicePixelRatio = 3;
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await pumpApp(tester, deviceLanguage: language);
          if (email != null) await logIn(tester, email);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('login screen fits 360 dp at 200% text', (tester) async {
      tester.view.physicalSize = const Size(360 * 3, 740 * 3);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpApp(tester);
      await tester.tap(find.byKey(const Key('go-to-login')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('settings button has a screen-reader label', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester);
      await tester.tap(find.byKey(const Key('go-to-login')));
      await tester.pumpAndSettle();
      // An icon button's tooltip is what TalkBack/VoiceOver read for it.
      final node = tester.getSemantics(find.byKey(const Key('open-settings')));
      expect('${node.label} ${node.tooltip}', contains('Open settings'));
      handle.dispose();
    });
  });
}

class _FailingRestoreRepository extends MockAuthRepository {
  bool fail = true;

  @override
  Future<Account?> restore() async {
    if (fail) throw const ApiException(ApiException.networkError);
    return super.restore();
  }
}
