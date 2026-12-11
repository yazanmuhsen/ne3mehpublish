import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/theme.dart';
import 'splash.dart';

void main() => runApp(const Ne3mehApp());

class Ne3mehApp extends StatelessWidget {
  const Ne3mehApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: appLocale,
      builder: (context, locale, _) {
        return MaterialApp(
          title: 'Ne3meh',
          debugShowCheckedModeBanner: false,
          locale: locale,
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: buildTheme(locale.languageCode == 'ar'),
          scrollBehavior: const NoStretchScroll(),
          home: const SplashScreen(),
        );
      },
    );
  }
}

/// Turns off the Android "stretch" effect when you scroll past the top or bottom.
class NoStretchScroll extends MaterialScrollBehavior {
  const NoStretchScroll();

  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) {
    return child;
  }
}
