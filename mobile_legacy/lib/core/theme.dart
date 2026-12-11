import 'package:material_ui/material_ui.dart';

/// Material 3 theme. Seed colors give ≥ 4.5:1 text contrast on surfaces (NFR-USAB-05).
ThemeData buildTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF1B6B4A), brightness: brightness);
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    // Bundled fonts (assets/fonts): Latin in Roboto, Arabic in Noto Sans Arabic.
    fontFamily: 'Roboto',
    fontFamilyFallback: const ['NotoSansArabic', 'Ne3mehSymbols'],
    visualDensity: VisualDensity.standard,
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
    ),
  );
}
