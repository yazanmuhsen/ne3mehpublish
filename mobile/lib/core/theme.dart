import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// App language. Change it with: appLocale.value = const Locale('ar');
final ValueNotifier<Locale> appLocale = ValueNotifier<Locale>(const Locale('en'));

/// Colours: the logo's navy and gold on a light, warm-white paper.
class C {
  static const Color paper = Color(0xFFFCFBF8); // page background: near white, a hint of warmth
  static const Color navy = Color(0xFF14254A); // logo navy
  static const Color blue = navy; // big feature cards and main buttons use the logo navy
  static const Color blueDeep = Color(0xFF223A6E);
  static const Color gold = Color(0xFFB0843E); // logo gold
  static const Color goldInk = Color(0xFF7A5520);
  static const Color goldSoft = Color(0xFFF3ECDD);
  static const Color goldLine = Color(0xFFE2D1AC); // soft gold card border
  static const Color sky = Color(0xFFEEF1F6);
  static const Color skyInk = Color(0xFF22406E);
  static const Color green = Color(0xFF2E7D4F);
  static const Color greenSoft = Color(0xFFE4F1E6);
  static const Color line = Color(0xFFECE6DA);
  static const Color line2 = Color(0xFFDDD4C2);
  static const Color muted = Color(0xFF5B606B);
  static const Color mist = Color(0xFFF1EFEA);
  static const Color alert = Color(0xFF9A3B1B);
  static const Color alertSoft = Color(0xFFFBEAE3);
  static const Color white = Colors.white;
}

bool isAr(BuildContext c) => Localizations.localeOf(c).languageCode == 'ar';

/// Short bilingual text: tr(context, 'Offers', 'العروض')
String tr(BuildContext c, String en, String ar) => isAr(c) ? ar : en;

/// Fonts: Cormorant for titles, Cinzel for numbers and buttons,
/// IBM Plex Sans for reading. Arabic uses Amiri and IBM Plex Sans Arabic.
class F {
  static TextStyle display(BuildContext c,
      {double size = 30, Color color = C.navy}) {
    if (isAr(c)) {
      return GoogleFonts.amiri(
          fontSize: size * 0.82, color: color, fontWeight: FontWeight.w700, height: 1.3);
    }
    return GoogleFonts.cormorantGaramond(
        fontSize: size, color: color, fontWeight: FontWeight.w600, height: 1.1);
  }

  static TextStyle body(BuildContext c,
      {double size = 14,
      Color color = C.navy,
      FontWeight w = FontWeight.w400,
      double height = 1.45}) {
    if (isAr(c)) {
      return GoogleFonts.ibmPlexSansArabic(
          fontSize: size, color: color, fontWeight: w, height: height + 0.1);
    }
    return GoogleFonts.ibmPlexSans(
        fontSize: size, color: color, fontWeight: w, height: height);
  }

  static TextStyle number(BuildContext c, {double size = 28, Color color = C.navy}) {
    return GoogleFonts.cinzel(
        fontSize: size, color: color, fontWeight: FontWeight.w600, height: 1.0);
  }

  static TextStyle caps(BuildContext c, {double size = 11, Color color = C.goldInk}) {
    if (isAr(c)) {
      return GoogleFonts.ibmPlexSansArabic(
          fontSize: size + 1, color: color, fontWeight: FontWeight.w600);
    }
    return GoogleFonts.cinzel(
        fontSize: size, color: color, fontWeight: FontWeight.w700, letterSpacing: 2);
  }

  static TextStyle button(BuildContext c, {Color color = C.white}) {
    if (isAr(c)) {
      return GoogleFonts.ibmPlexSansArabic(
          fontSize: 15, color: color, fontWeight: FontWeight.w600);
    }
    return GoogleFonts.cinzel(
        fontSize: 13, color: color, fontWeight: FontWeight.w700, letterSpacing: 1.4);
  }
}

ThemeData buildTheme(bool arabic) {
  final base = ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: C.paper,
    colorScheme: ColorScheme.fromSeed(
      seedColor: C.navy,
      primary: C.navy,
      secondary: C.gold,
      surface: C.paper,
    ),
    dividerColor: C.line,
  );
  final text = arabic
      ? GoogleFonts.ibmPlexSansArabicTextTheme(base.textTheme)
      : GoogleFonts.ibmPlexSansTextTheme(base.textTheme);
  return base.copyWith(
    textTheme: text.apply(bodyColor: C.navy, displayColor: C.navy),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: C.navy,
      behavior: SnackBarBehavior.floating,
    ),
  );
}

/// Open a screen.
void go(BuildContext c, Widget page) {
  Navigator.of(c).push(MaterialPageRoute(builder: (_) => page));
}

/// Open a screen and forget everything behind it (used for log in / log out).
void goFresh(BuildContext c, Widget page) {
  Navigator.of(c).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => page), (route) => false);
}

void snack(BuildContext c, String text) {
  ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(text)));
}

/// Keeps a name, phone number or other user text together when it sits inside
/// a sentence of the other writing direction (Arabic name in English text).
String iso(Object? text) => '\u2068${text ?? ''}\u2069';

/// A phone number always reads left to right.
String ltr(Object? text) => '\u2066${text ?? ''}\u2069';

/// The direction a piece of user text should be laid out in, from its first letter.
TextDirection dirOf(String text) =>
    RegExp(r'^[^A-Za-z\u0600-\u06FF]*[\u0600-\u06FF]').hasMatch(text) ? TextDirection.rtl : TextDirection.ltr;
