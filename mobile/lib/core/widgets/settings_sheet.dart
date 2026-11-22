import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/auth/providers/auth_controller.dart';
import '../../l10n/app_localizations.dart';
import '../l10n/language.dart';
import 'form_kit.dart';

/// Language switch (FR-BIA-03). Each option is labeled in its own language.
class LanguageSwitch extends ConsumerWidget {
  const LanguageSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final current = ref.watch(languageProvider);
    return Semantics(
      label: l.languageLabel,
      child: SegmentedButton<AppLanguage>(
        segments: [
          ButtonSegment(value: AppLanguage.ar, label: Text(l.languageArabic, key: const Key('lang-ar'))),
          ButtonSegment(value: AppLanguage.en, label: Text(l.languageEnglish, key: const Key('lang-en'))),
        ],
        selected: {current},
        showSelectedIcon: false,
        onSelectionChanged: (selection) =>
            ref.read(authControllerProvider.notifier).changeLanguage(selection.first),
      ),
    );
  }
}

/// Settings reachable from every screen through the app bar (FR-BIA-03).
class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return IconButton(
      key: const Key('open-settings'),
      icon: const Icon(Icons.settings_outlined),
      tooltip: l.openSettings,
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (_) => const SettingsSheet(),
      ),
    );
  }
}

class SettingsSheet extends ConsumerWidget {
  const SettingsSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final signedIn = ref.watch(authControllerProvider) is SignedIn;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.settingsTitle, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            Text(l.languageLabel, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            const LanguageSwitch(),
            if (signedIn) ...[
              const SizedBox(height: 24),
              OutlinedButton.icon(
                key: const Key('logout'),
                icon: const Icon(Icons.logout),
                label: Text(l.logout),
                onPressed: () async {
                  // G7: log out asks for confirmation.
                  if (!await confirmDialog(context, message: l.logoutConfirm, action: l.logout)) return;
                  if (context.mounted) Navigator.of(context).pop();
                  await ref.read(authControllerProvider.notifier).logout();
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
