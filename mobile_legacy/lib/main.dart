import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/config.dart';
import 'core/l10n/language.dart';
import 'features/na/data/firebase_push_service.dart';
import 'features/na/data/push_service.dart';
import 'features/na/providers/na_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([initializeDateFormatting('ar'), initializeDateFormatting('en')]);
  final languageStore = await PrefsLanguageStore.load();
  // Push (PFR-NA-01): Firebase when configured; otherwise the app runs without push (Q-17).
  final PushService push = AppConfig.useMock ? FakePushService() : await FirebasePushService.create();
  runApp(
    ProviderScope(
      overrides: [
        languageStoreProvider.overrideWithValue(languageStore),
        pushServiceProvider.overrideWithValue(push),
      ],
      child: const Ne3mehApp(),
    ),
  );
}
