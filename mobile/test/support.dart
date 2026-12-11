import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ne3meh/core/theme.dart';
import 'package:ne3meh/main.dart';

bool _fontsLoaded = false;

/// Loads the app's real fonts under the names google_fonts uses
/// (`<Family>_<weight>`), so text is measured as on a device.
Future<void> loadAppFonts() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;
  const weights = ['regular', '100', '200', '300', '500', '600', '700', '800', '900'];
  const oneFile = {
    'CormorantGaramond': 'CormorantGaramond.ttf',
    'IBMPlexSans': 'IBMPlexSans.ttf',
    'Cinzel': 'Cinzel.ttf',
    'PlayfairDisplay': 'PlayfairDisplay.ttf',
  };
  String arabic(String family, String w) => switch (family) {
        'Amiri' => (w == 'regular' || int.parse(w) < 600) ? 'Amiri-Regular.ttf' : 'Amiri-Bold.ttf',
        _ => switch (w) {
            '500' => 'IBMPlexSansArabic-Medium.ttf',
            '600' => 'IBMPlexSansArabic-SemiBold.ttf',
            '700' || '800' || '900' => 'IBMPlexSansArabic-Bold.ttf',
            _ => 'IBMPlexSansArabic-Regular.ttf',
          },
      };
  Future<void> load(String name, String file) async {
    final bytes = File('test/fonts/$file').readAsBytesSync();
    await (FontLoader(name)..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
  }

  for (final w in weights) {
    for (final e in oneFile.entries) {
      await load('${e.key}_$w', e.value);
    }
    await load('Amiri_$w', arabic('Amiri', w));
    await load('IBMPlexSansArabic_$w', arabic('IBMPlexSansArabic', w));
  }
}

/// A phone-sized screen (logical pixels).
void usePhone(WidgetTester t, {double width = 412, double height = 900}) {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = Size(width, height);
  addTearDown(t.view.reset);
}

/// Lets timers, the 200 ms sample-data delay and page transitions finish.
/// (pumpAndSettle would never return on screens with a looping animation.)
Future<void> settle(WidgetTester t, [int steps = 12]) async {
  for (var i = 0; i < steps; i++) {
    await t.pump(const Duration(milliseconds: 250));
  }
}

/// One page inside the app's theme and language, as the real app shows it.
Future<void> pumpPage(WidgetTester t, Widget page, {String lang = 'en', double textScale = 1}) async {
  await loadAppFonts();
  appLocale.value = Locale(lang);
  await t.pumpWidget(MaterialApp(
    locale: Locale(lang),
    supportedLocales: const [Locale('en'), Locale('ar')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: buildTheme(lang == 'ar'),
    scrollBehavior: const NoStretchScroll(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: page,
  ));
  await settle(t);
}
