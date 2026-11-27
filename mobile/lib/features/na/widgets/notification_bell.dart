import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../providers/na_providers.dart';

/// The bell with the unread badge (FR-NA-05), on every home bar.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final count = ref.watch(unreadCountProvider);
    return IconButton(
      key: const Key('open-notifications'),
      tooltip: l.notificationsUnreadLabel('$count'),
      onPressed: () => context.push('/notifications'),
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text(count > 99 ? '99+' : '$count', key: const Key('unread-badge')),
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }
}
