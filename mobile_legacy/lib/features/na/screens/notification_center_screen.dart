import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../data/models.dart';
import '../notification_text.dart';
import '../providers/na_providers.dart';
import '../target_route.dart';

/// N1 — Notification center (FR-NA-05): newest first, 20 per page, unread marked,
/// tap = mark read + open, "Mark all read", pull to refresh.
class NotificationCenterScreen extends ConsumerStatefulWidget {
  const NotificationCenterScreen({super.key});

  @override
  ConsumerState<NotificationCenterScreen> createState() => _NotificationCenterScreenState();
}

class _NotificationCenterScreenState extends ConsumerState<NotificationCenterScreen> {
  final List<AppNotification> _items = [];
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  bool _markingAll = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_reload);
  }

  Future<void> _reload() async {
    setState(() {
      _items.clear();
      _page = 0;
      _hasMore = true;
      _error = null;
    });
    await _more();
  }

  Future<void> _more() async {
    if (_loading || !_hasMore) return;
    setState(() => _loading = true);
    try {
      final result = await ref.read(notificationRepositoryProvider).list(page: _page + 1);
      if (!mounted) return;
      ref.read(unreadCountProvider.notifier).set(result.unreadCount);
      setState(() {
        _items.addAll(result.items);
        _page = result.page;
        _hasMore = result.hasMore;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(AppNotification n) async {
    if (!n.read) {
      try {
        await ref.read(notificationRepositoryProvider).markRead(n.id);
        if (!mounted) return;
        setState(() {
          final i = _items.indexWhere((x) => x.id == n.id);
          if (i >= 0) _items[i] = n.copyWith(read: true);
        });
        final unread = ref.read(unreadCountProvider);
        ref.read(unreadCountProvider.notifier).set(unread - 1);
      } on ApiException catch (e) {
        if (mounted) showToast(context, apiErrorMessage(AppLocalizations.of(context), e));
        return;
      }
    }
    final account = signedInAccount(ref);
    if (account == null || !mounted) return;
    final route = routeForTarget(account, n.targetType, n.targetId);
    if (route == null) return; // its module has no screen yet: the center stays open
    isTopLevelRoute(route) ? context.go(route) : await context.push(route);
  }

  Future<void> _markAll() async {
    final l = AppLocalizations.of(context);
    setState(() => _markingAll = true);
    try {
      await ref.read(notificationRepositoryProvider).markAllRead();
      if (!mounted) return;
      setState(() {
        for (var i = 0; i < _items.length; i++) {
          _items[i] = _items[i].copyWith(read: true);
        }
      });
      ref.read(unreadCountProvider.notifier).set(0);
      showToast(context, l.markedAllRead);
    } on ApiException catch (e) {
      if (mounted) showToast(context, apiErrorMessage(l, e));
    } finally {
      if (mounted) setState(() => _markingAll = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final unread = ref.watch(unreadCountProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.notificationsTitle, key: const Key('notifications-title')),
        actions: [
          IconButton(
            key: const Key('mark-all-read'),
            tooltip: l.markAllRead,
            icon: _markingAll
                ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.done_all),
            onPressed: unread == 0 || _markingAll ? null : _markAll,
          ),
        ],
      ),
      body: SafeArea(
        child: StateView(
          loading: _loading && _items.isEmpty,
          error: _items.isEmpty ? _error : null,
          onRetry: _reload,
          empty: !_loading && _items.isEmpty && _error == null,
          emptyText: l.noNotifications,
          child: RefreshIndicator(
            onRefresh: _reload,
            child: NotificationListener<ScrollNotification>(
              onNotification: (s) {
                if (s.metrics.pixels >= s.metrics.maxScrollExtent - 200) _more();
                return false;
              },
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: _items.length + (_hasMore || _error != null ? 1 : 0),
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  if (i < _items.length) return _NotificationTile(notification: _items[i], onTap: () => _open(_items[i]));
                  if (_error != null) return Padding(padding: const EdgeInsets.all(16), child: ErrorBanner(message: _error!, onRetry: _more));
                  return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final n = notification;
    final text = notificationText(l, n);
    final local = n.createdAt.toLocal();
    final when = '${formatShortDate(local, lang)} · ${formatTime(local)}';
    final unread = !n.read;
    return Semantics(
      // Screen readers hear "Unread" before an unread notification (NFR-USAB-05).
      label: unread ? l.unreadLabel : null,
      child: ListTile(
        key: Key('notification-${n.id}'),
        onTap: onTap,
        tileColor: unread ? theme.colorScheme.primaryContainer.withValues(alpha: 0.35) : null,
        leading: Icon(
          unread ? Icons.circle : Icons.circle_outlined,
          size: 12,
          color: unread ? theme.colorScheme.primary : theme.colorScheme.outline,
          key: Key(unread ? 'unread-dot-${n.id}' : 'read-dot-${n.id}'),
        ),
        title: Text(text.title, style: TextStyle(fontWeight: unread ? FontWeight.bold : FontWeight.normal)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final line in text.lines) Text(line),
            const SizedBox(height: 2),
            Text(when, style: theme.textTheme.bodySmall),
          ],
        ),
        isThreeLine: text.lines.isNotEmpty,
      ),
    );
  }
}
