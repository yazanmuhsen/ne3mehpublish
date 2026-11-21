import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/widgets/settings_sheet.dart';
import '../../../l10n/app_localizations.dart';
import '../data/models.dart';
import '../providers/auth_controller.dart';

/// GR-01: Pending and Rejected organizations see only this screen.
/// (Rejection reason and resubmission arrive with module 2.1.)
class StatusScreen extends ConsumerStatefulWidget {
  const StatusScreen({super.key});

  @override
  ConsumerState<StatusScreen> createState() => _StatusScreenState();
}

class _StatusScreenState extends ConsumerState<StatusScreen> {
  bool _checking = false;
  String? _errorCode;

  Future<void> _checkAgain() async {
    setState(() {
      _checking = true;
      _errorCode = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).refresh();
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorCode = e.code);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final auth = ref.watch(authControllerProvider);
    final account = auth is SignedIn ? auth.account : null;
    final rejected = account?.status == AccountStatus.rejected;

    return Scaffold(
      appBar: AppBar(title: Text(l.appTitle), actions: const [SettingsButton()]),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    rejected ? Icons.cancel_outlined : Icons.hourglass_top,
                    size: 64,
                    color: rejected ? theme.colorScheme.error : theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    rejected ? l.statusRejectedTitle : l.statusPendingTitle,
                    key: const Key('status-title'),
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    rejected ? l.statusRejectedBody : l.statusPendingBody,
                    style: theme.textTheme.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                  if (account != null) ...[
                    const SizedBox(height: 8),
                    Text(account.name, textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
                  ],
                  if (_errorCode != null) ...[
                    const SizedBox(height: 16),
                    Text(errorMessage(l, _errorCode!),
                        style: TextStyle(color: theme.colorScheme.error), textAlign: TextAlign.center),
                  ],
                  const SizedBox(height: 32),
                  FilledButton.icon(
                    key: const Key('check-again'),
                    icon: _checking
                        ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.refresh),
                    label: Text(l.checkAgain),
                    onPressed: _checking ? null : _checkAgain,
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const Key('status-logout'),
                    icon: const Icon(Icons.logout),
                    label: Text(l.logout),
                    onPressed: () => ref.read(authControllerProvider.notifier).logout(),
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
