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
import '../../auth/data/models.dart';
import '../data/models.dart';
import '../providers/ovam_providers.dart';
import '../widgets/labels.dart';

/// S8 — Admin review queue, the administrator landing screen (A-OVAM-18). FR-OVAM-02.5, 05.4.
class AdminQueueScreen extends ConsumerStatefulWidget {
  const AdminQueueScreen({super.key});

  @override
  ConsumerState<AdminQueueScreen> createState() => _AdminQueueScreenState();
}

class _AdminQueueScreenState extends ConsumerState<AdminQueueScreen> {
  int? _pendingAccounts;
  int? _pendingChanges;
  final _accountsKey = GlobalKey<_PagedListState<AdminAccountItem>>();
  final _changesKey = GlobalKey<_PagedListState<ChangeRequest>>();
  AccountStatus _status = AccountStatus.pending;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadBadges);
  }

  Future<void> _loadBadges() async {
    final repo = ref.read(ovamRepositoryProvider);
    try {
      final a = await repo.adminAccounts(status: AccountStatus.pending);
      final c = await repo.adminChangeRequests(status: ChangeRequestStatus.pending);
      if (mounted) {
        setState(() {
          _pendingAccounts = a.total;
          _pendingChanges = c.total;
        });
      }
    } on ApiException {
      // Badges are optional; the lists show their own errors.
    }
  }

  Future<void> _refreshAll() async {
    await _loadBadges();
    await _accountsKey.currentState?.reload();
    await _changesKey.currentState?.reload();
  }

  Widget _tab(String label, int? count) => Tab(
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
          if (count != null && count > 0) ...[const SizedBox(width: 6), Badge(label: Text('$count'))],
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final repo = ref.watch(ovamRepositoryProvider);
    final lang = Localizations.localeOf(context).languageCode;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l.adminQueueTitle, key: const Key('admin-queue-title')),
          actions: [
            const NotificationBell(),
            // Administrator screens of §2.5–2.16; the full administrator menu comes with 2.11 (FR-AM-01).
            PopupMenuButton<String>(
              key: const Key('admin-menu'),
              icon: const Icon(Icons.apps),
              onSelected: (route) => context.push(route),
              itemBuilder: (_) => [
                PopupMenuItem(key: const Key('admin-impact'), value: '/admin/impact', child: ListTile(leading: const Icon(Icons.insights_outlined), title: Text(l.overviewTitle), contentPadding: EdgeInsets.zero)),
                PopupMenuItem(key: const Key('admin-factors'), value: '/admin/impact-factors', child: ListTile(leading: const Icon(Icons.functions), title: Text(l.factorsTitle), contentPadding: EdgeInsets.zero)),
                PopupMenuItem(key: const Key('admin-opportunities'), value: '/admin/opportunities', child: ListTile(leading: const Icon(Icons.groups_outlined), title: Text(l.homeOpportunities), contentPadding: EdgeInsets.zero)),
                PopupMenuItem(key: const Key('admin-tag-recommendations'), value: '/admin/tag-recommendations', child: ListTile(leading: const Icon(Icons.fact_check_outlined), title: Text(l.tagRecommendationsTitle), contentPadding: EdgeInsets.zero)),
                PopupMenuItem(key: const Key('admin-tags'), value: '/admin/tags', child: ListTile(leading: const Icon(Icons.sell_outlined), title: Text(l.tagsTitle), contentPadding: EdgeInsets.zero)),
                PopupMenuItem(key: const Key('admin-placements'), value: '/admin/placements', child: ListTile(leading: const Icon(Icons.workspace_premium_outlined), title: Text(l.placementsTitle), contentPadding: EdgeInsets.zero)),
                PopupMenuItem(key: const Key('admin-top-donors'), value: '/admin/recognition', child: ListTile(leading: const Icon(Icons.emoji_events_outlined), title: Text(l.topDonorsTitle), contentPadding: EdgeInsets.zero)),
                PopupMenuItem(key: const Key('admin-review-reports'), value: '/admin/review-reports', child: ListTile(leading: const Icon(Icons.rate_review_outlined), title: Text(l.reviewReportsTitle), contentPadding: EdgeInsets.zero)),
                PopupMenuItem(key: const Key('admin-under-review-list'), value: '/admin/under-review', child: ListTile(leading: const Icon(Icons.gavel_outlined), title: Text(l.underReviewListTitle), contentPadding: EdgeInsets.zero)),
                PopupMenuItem(key: const Key('admin-donations'), value: '/admin/donations', child: ListTile(leading: const Icon(Icons.local_shipping_outlined), title: Text(l.donationsTitle), contentPadding: EdgeInsets.zero)),
                PopupMenuItem(key: const Key('admin-matches'), value: '/admin/matches', child: ListTile(leading: const Icon(Icons.handshake_outlined), title: Text(l.adminMatches), contentPadding: EdgeInsets.zero)),
                PopupMenuItem(key: const Key('admin-matching-settings'), value: '/admin/matching-settings', child: ListTile(leading: const Icon(Icons.tune), title: Text(l.adminMatchingSettings), contentPadding: EdgeInsets.zero)),
              ],
            ),
            IconButton(key: const Key('admin-profile'), tooltip: l.myProfile, icon: const Icon(Icons.account_circle_outlined), onPressed: () => context.push('/profile')),
            const SettingsButton(),
          ],
          bottom: TabBar(tabs: [_tab(l.tabAccounts, _pendingAccounts), _tab(l.tabProfileChanges, _pendingChanges)]),
        ),
        body: TabBarView(children: [
          Column(children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(children: [
                for (final s in AccountStatus.values)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      key: Key('chip-${s.api}'),
                      label: Text(l.status(s)),
                      selected: _status == s,
                      onSelected: (_) {
                        setState(() => _status = s);
                        _accountsKey.currentState?.reload();
                      },
                    ),
                  ),
              ]),
            ),
            Expanded(
              child: _PagedList<AdminAccountItem>(
                key: _accountsKey,
                load: (page) => repo.adminAccounts(status: _status, page: page),
                emptyText: _status == AccountStatus.pending ? l.noPendingRegistrations : l.noAccountsInStatus,
                onRefresh: _loadBadges,
                itemBuilder: (item) => ListTile(
                  key: Key('account-${item.id}'),
                  title: Text(item.name),
                  subtitle: Text([if (item.category != null) l.category(item.category!), formatShortDate(item.submittedAt.toLocal(), lang)].join(' · ')),
                  trailing: Chip(label: Text(l.status(item.status))),
                  onTap: () async {
                    await context.push('/admin/accounts/${item.id}');
                    await _refreshAll(); // the list refreshes when the admin goes back
                  },
                ),
              ),
            ),
          ]),
          _PagedList<ChangeRequest>(
            key: _changesKey,
            load: (page) => repo.adminChangeRequests(status: ChangeRequestStatus.pending, page: page),
            emptyText: l.noPendingChanges,
            onRefresh: _loadBadges,
            itemBuilder: (cr) => ListTile(
              key: Key('change-${cr.id}'),
              title: Text(cr.accountName ?? ''),
              subtitle: Text([
                if (cr.requestedName != null) l.changeNameTo(cr.requestedName!),
                if (cr.requestedRegistrationNumber != null) l.changeNumberTo(cr.requestedRegistrationNumber!),
                formatShortDate(cr.createdAt.toLocal(), lang),
              ].join(' · ')),
              onTap: () async {
                await context.push('/admin/change-requests/${cr.id}');
                await _refreshAll();
              },
            ),
          ),
        ]),
      ),
    );
  }
}

/// A list with loading / empty / error states, pull to refresh and 20-per-page "load more".
class _PagedList<T> extends StatefulWidget {
  const _PagedList({super.key, required this.load, required this.itemBuilder, required this.emptyText, this.onRefresh});

  final Future<PageResult<T>> Function(int page) load;
  final Widget Function(T item) itemBuilder;
  final String emptyText;
  final Future<void> Function()? onRefresh;

  @override
  State<_PagedList<T>> createState() => _PagedListState<T>();
}

class _PagedListState<T> extends State<_PagedList<T>> {
  final List<T> _items = [];
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(reload);
  }

  Future<void> reload() async {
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
      final result = await widget.load(_page + 1);
      if (!mounted) return;
      setState(() {
        _items.addAll(result.items);
        _page = result.page;
        _hasMore = result.hasMore;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StateView(
      loading: _loading && _items.isEmpty,
      error: _items.isEmpty ? _error : null,
      onRetry: reload,
      empty: !_loading && _items.isEmpty,
      emptyText: widget.emptyText,
      child: RefreshIndicator(
        onRefresh: () async {
          await widget.onRefresh?.call();
          await reload();
        },
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.pixels >= n.metrics.maxScrollExtent - 200) _more();
            return false;
          },
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: _items.length + (_hasMore || _error != null ? 1 : 0),
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, i) {
              if (i < _items.length) return widget.itemBuilder(_items[i]);
              if (_error != null) return Padding(padding: const EdgeInsets.all(16), child: ErrorBanner(message: _error!, onRetry: _more));
              return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
            },
          ),
        ),
      ),
    );
  }
}
