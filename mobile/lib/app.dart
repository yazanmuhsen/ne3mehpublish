import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/l10n/language.dart';
import 'core/router.dart';
import 'core/theme.dart';
import 'features/na/providers/na_providers.dart';
import 'l10n/app_localizations.dart';

class Ne3mehApp extends ConsumerWidget {
  const Ne3mehApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(languageProvider);
    // Push: device registration after login, taps and foreground pushes (PFR-NA-01).
    ref.watch(pushCoordinatorProvider);
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: ref.watch(scaffoldMessengerKeyProvider),
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      // The app language decides RTL (Arabic) or LTR (English) for the whole app (FR-BIA-02).
      locale: language.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      // `delegates` (plural) also brings the Cupertino and widgets localizations for ar/en.
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      routerConfig: ref.watch(routerProvider),
    );
  }
}
