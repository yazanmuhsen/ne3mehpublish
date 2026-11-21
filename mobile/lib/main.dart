import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/l10n/language.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([initializeDateFormatting('ar'), initializeDateFormatting('en')]);
  final languageStore = await PrefsLanguageStore.load();
  runApp(
    ProviderScope(
      overrides: [languageStoreProvider.overrideWithValue(languageStore)],
      child: const Ne3mehApp(),
    ),
  );
}
