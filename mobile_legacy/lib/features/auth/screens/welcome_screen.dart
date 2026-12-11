import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/settings_sheet.dart';
import '../../../l10n/app_localizations.dart';

/// First screen: what Ne3meh is, the language switch (FR-BIA-03) and the way to log in.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.volunteer_activism, size: 72, color: theme.colorScheme.primary, semanticLabel: l.appTitle),
                  const SizedBox(height: 16),
                  Text(l.welcomeTitle, style: theme.textTheme.headlineMedium, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  Text(l.welcomeSubtitle, style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
                  const SizedBox(height: 32),
                  Text(l.languageLabel, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  const LanguageSwitch(),
                  const SizedBox(height: 32),
                  FilledButton.icon(
                    key: const Key('go-to-login'),
                    // arrow_forward mirrors automatically in RTL (FR-BIA-02).
                    icon: const Icon(Icons.arrow_forward),
                    label: Text(l.goToLogin),
                    onPressed: () => context.go('/login'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    key: const Key('go-to-register'),
                    onPressed: () => context.push('/register'),
                    child: Text(l.goToRegister),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
