import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/error_messages.dart';
import '../../../l10n/app_localizations.dart';
import '../providers/auth_controller.dart';

/// Shown while the kept session is checked (loading) or when that check failed (error + retry).
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final auth = ref.watch(authControllerProvider);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: switch (auth) {
              AuthCheckFailed(:final code) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.cloud_off, size: 56, color: Theme.of(context).colorScheme.error),
                  const SizedBox(height: 16),
                  Text(errorMessage(l, code), key: const Key('splash-error'), textAlign: TextAlign.center),
                  const SizedBox(height: 24),
                  FilledButton(
                    key: const Key('splash-retry'),
                    onPressed: () => ref.read(authControllerProvider.notifier).restore(),
                    child: Text(l.retry),
                  ),
                ],
              ),
              _ => CircularProgressIndicator(semanticsLabel: l.loading),
            },
          ),
        ),
      ),
    );
  }
}
