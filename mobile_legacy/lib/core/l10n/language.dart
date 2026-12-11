import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The two app languages (FR-BIA-01). Layout direction follows: Arabic RTL, English LTR (FR-BIA-02).
enum AppLanguage {
  ar,
  en;

  Locale get locale => Locale(name);

  /// The API value (`preferred_language`: AR / EN, module 2.1 contract).
  String get apiCode => name.toUpperCase();

  /// Accepts locale codes (ar/en) and API codes (AR/EN).
  static AppLanguage? tryParse(String? code) => switch (code?.toLowerCase()) {
    'ar' => AppLanguage.ar,
    'en' => AppLanguage.en,
    _ => null,
  };

  /// Before the user chooses: the phone's language if it is Arabic or English, else Arabic.
  static AppLanguage fromDevice() {
    for (final locale in PlatformDispatcher.instance.locales) {
      final match = tryParse(locale.languageCode);
      if (match != null) return match;
    }
    return AppLanguage.ar;
  }
}

/// FR-BIA-03: the choice is remembered on the device.
abstract interface class LanguageStore {
  AppLanguage? get saved;
  Future<void> save(AppLanguage language);
}

class PrefsLanguageStore implements LanguageStore {
  PrefsLanguageStore(this._prefs);

  static const _key = 'ne3meh_language';
  final SharedPreferences _prefs;

  static Future<PrefsLanguageStore> load() async => PrefsLanguageStore(await SharedPreferences.getInstance());

  @override
  AppLanguage? get saved => AppLanguage.tryParse(_prefs.getString(_key));

  @override
  Future<void> save(AppLanguage language) => _prefs.setString(_key, language.name);
}

class MemoryLanguageStore implements LanguageStore {
  MemoryLanguageStore([this.saved]);

  @override
  AppLanguage? saved;

  @override
  Future<void> save(AppLanguage language) async => saved = language;
}

/// Overridden in main() with the loaded store.
final languageStoreProvider = Provider<LanguageStore>((ref) => MemoryLanguageStore());

/// The app's current language. Changing it re-renders the whole app in the other direction.
class LanguageController extends Notifier<AppLanguage> {
  @override
  AppLanguage build() => ref.read(languageStoreProvider).saved ?? AppLanguage.fromDevice();

  Future<void> set(AppLanguage language) async {
    if (state == language) return;
    state = language;
    await ref.read(languageStoreProvider).save(language);
  }
}

final languageProvider = NotifierProvider<LanguageController, AppLanguage>(LanguageController.new);
