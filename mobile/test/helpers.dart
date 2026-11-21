import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ne3meh/app.dart';
import 'package:ne3meh/core/l10n/language.dart';
import 'package:ne3meh/features/auth/data/auth_repository.dart';
import 'package:ne3meh/features/auth/data/mock_auth_repository.dart';
import 'package:ne3meh/features/auth/providers/auth_controller.dart';

Future<void> initDates() async {
  await initializeDateFormatting('ar');
  await initializeDateFormatting('en');
}

/// Pumps the whole app against a MockRepository (CLAUDE.md §9).
Future<ProviderContainer> pumpApp(
  WidgetTester tester, {
  AuthRepository? repository,
  AppLanguage? deviceLanguage = AppLanguage.en,
  MemoryLanguageStore? store,
}) async {
  final languageStore = store ?? MemoryLanguageStore(deviceLanguage);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(repository ?? MockAuthRepository()),
        languageStoreProvider.overrideWithValue(languageStore),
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
  await tester.enterText(find.byKey(const Key('email')), email);
  await tester.enterText(find.byKey(const Key('password')), password);
  await tapVisible(tester, find.byKey(const Key('login-submit')));
}

/// Scrolls the widget into view first (large text sizes push buttons below the fold).
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

TextDirection directionOf(WidgetTester tester) =>
    Directionality.of(tester.element(find.byType(Scaffold).first));
