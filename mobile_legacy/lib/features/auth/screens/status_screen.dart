import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../core/widgets/settings_sheet.dart';
import '../../../l10n/app_localizations.dart';
import '../../na/widgets/notification_bell.dart';
import '../../ovam/widgets/labels.dart';
import '../data/models.dart';
import '../providers/auth_controller.dart';

/// S5 — Account status (Pending, Rejected). GR-01, FR-OVAM-01.4, 02.4, BR-OVAM-03.
class StatusScreen extends ConsumerStatefulWidget {
  const StatusScreen({super.key, this.notApproved = false});

  /// Arrived from ACCOUNT_NOT_APPROVED (G6): show the explanation banner.
  final bool notApproved;

  @override
  ConsumerState<StatusScreen> createState() => _StatusScreenState();
}

class _StatusScreenState extends ConsumerState<StatusScreen> {
  bool _checking = false;
  String? _errorCode;

  Future<void> _refresh() async {
    setState(() {
      _checking = true;
      _errorCode = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).refresh(); // Approved → the router opens home
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorCode = e.code);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _logout() async {
    final l = AppLocalizations.of(context);
    if (await confirmDialog(context, message: l.logoutConfirm, action: l.logout)) {
      await ref.read(authControllerProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final auth = ref.watch(authControllerProvider);
    final account = auth is SignedIn ? auth.account : null;
    final rejected = account?.status == AccountStatus.rejected;

    return Scaffold(
      appBar: AppBar(title: Text(l.appTitle), actions: const [NotificationBell(), SettingsButton()]),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: FormScroll(
            padding: const EdgeInsets.all(24),
            children: [
              if (widget.notApproved) ...[ErrorBanner(message: l.notApprovedBanner), const SizedBox(height: 16)],
              Icon(rejected ? Icons.cancel_outlined : Icons.hourglass_top, size: 64,
                  color: rejected ? theme.colorScheme.error : theme.colorScheme.primary),
              const SizedBox(height: 16),
              Text(rejected ? l.statusRejectedTitle : l.statusPendingTitle,
                  key: const Key('status-title'), style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              Text(rejected ? l.statusRejectedBody : l.statusPendingBody, style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
              if (account != null) ...[
                const SizedBox(height: 16),
                Text(account.name, textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
                if (account.category != null)
                  Text(l.category(account.category!), textAlign: TextAlign.center),
                if (account.createdAt != null && !rejected)
                  Text(l.statusSubmittedOn(formatLongDate(account.createdAt!.toLocal(), lang)), textAlign: TextAlign.center),
              ],
              if (rejected && account?.lastDecision?.reason != null) ...[
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l.rejectionReasonLabel, style: theme.textTheme.titleSmall),
                      const SizedBox(height: 4),
                      // The administrator's text, shown as entered (GR-14).
                      Text(account!.lastDecision!.reason!, key: const Key('rejection-reason')),
                    ]),
                  ),
                ),
              ],
              if (_errorCode != null) ...[const SizedBox(height: 16), ErrorBanner(message: errorMessage(l, _errorCode!), onRetry: _refresh)],
              const SizedBox(height: 24),
              if (rejected)
                FilledButton.icon(
                  key: const Key('edit-resubmit'),
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(l.editAndResubmit),
                  onPressed: () => context.go('/status/edit'),
                )
              else
                BusyButton(key: const Key('check-again'), label: l.checkAgain, icon: Icons.refresh, busy: _checking, onPressed: _refresh),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const Key('status-logout'),
                icon: const Icon(Icons.logout),
                label: Text(l.logout),
                onPressed: _logout,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
