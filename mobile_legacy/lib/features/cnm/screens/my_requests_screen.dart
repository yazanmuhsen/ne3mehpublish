import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../dcm/screens/my_offers_screen.dart' show formatQuantity;
import '../../dcm/widgets/offer_labels.dart';
import '../data/models.dart';
import '../providers/cnm_providers.dart';
import '../widgets/request_labels.dart';

/// R1 — My requests (PFR-CNM-01): filter on the effective status, newest first, 20 per page.
class MyRequestsScreen extends ConsumerStatefulWidget {
  const MyRequestsScreen({super.key});

  @override
  ConsumerState<MyRequestsScreen> createState() => _MyRequestsScreenState();
}

class _MyRequestsScreenState extends ConsumerState<MyRequestsScreen> {
  static const _filters = [null, ...RequestStatus.values];

  RequestStatus? _status;
  final List<RequestListItem> _items = [];
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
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
      final r = await ref.read(requestRepositoryProvider).mine(status: _status, page: _page + 1);
      if (!mounted) return;
      setState(() {
        _items.addAll(r.items);
        _page = r.page;
        _hasMore = r.hasMore;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(String path) async {
    await context.push(path);
    if (mounted) await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return Scaffold(
      appBar: AppBar(title: Text(l.requestsMyTitle, key: const Key('requests-title'))),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('new-request'),
        onPressed: () => _open('/requests/new'),
        icon: const Icon(Icons.add),
        label: Text(l.requestNew),
      ),
      body: SafeArea(
        child: Column(children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(children: [
              for (final s in _filters)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    key: Key('rfilter-${s?.api ?? 'ALL'}'),
                    label: Text(s == null ? l.filterAll : l.requestStatusName(s)),
                    selected: _status == s,
                    onSelected: (_) {
                      setState(() => _status = s);
                      _reload();
                    },
                  ),
                ),
            ]),
          ),
          Expanded(
            child: StateView(
              loading: _loading && _items.isEmpty,
              error: _items.isEmpty ? _error : null,
              onRetry: _reload,
              empty: !_loading && _items.isEmpty && _error == null,
              emptyText: _status == null ? l.requestsEmpty : l.requestsEmptyFilter,
              child: RefreshIndicator(
                onRefresh: _reload,
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsetsDirectional.only(bottom: 88),
                  itemCount: _items.length + (_hasMore || _error != null ? 1 : 0),
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    if (i >= _items.length) {
                      if (_error != null) return Padding(padding: const EdgeInsets.all(16), child: ErrorBanner(message: _error!, onRetry: _more));
                      if (_hasMore) Future.microtask(_more);
                      return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
                    }
                    final r = _items[i];
                    final unit = l.offerUnitName(r.unit);
                    return ListTile(
                      key: Key('request-${r.id}'),
                      onTap: () => _open('/requests/${r.id}'),
                      title: Text(r.itemName ?? l.requestUnnamed(l.offerCategoryName(r.category))),
                      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(l.requestRemainingOf(formatQuantity(r.remaining, lang), formatQuantity(r.quantity, lang), unit)),
                        Wrap(spacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
                          UrgencyBadge(urgency: r.urgency),
                          Text(l.offerUntil(formatShortDate(r.openUntil, lang))),
                        ]),
                      ]),
                      isThreeLine: true,
                      trailing: TileTrailing(child: RequestStatusChip(status: r.status)),
                    );
                  },
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
