import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../data/models.dart';
import '../providers/dcm_providers.dart';
import '../widgets/offer_labels.dart';
import '../widgets/status_chip.dart';

/// D1 — My offers (PFR-DCM-01): no Drafts, filter on the effective status, newest first, 20 per page.
class MyOffersScreen extends ConsumerStatefulWidget {
  const MyOffersScreen({super.key});

  @override
  ConsumerState<MyOffersScreen> createState() => _MyOffersScreenState();
}

class _MyOffersScreenState extends ConsumerState<MyOffersScreen> {
  static const _filters = [
    null,
    OfferStatus.available,
    OfferStatus.matched,
    OfferStatus.collected,
    OfferStatus.underReview,
    OfferStatus.completed,
    OfferStatus.cancelled,
    OfferStatus.expired,
  ];

  OfferStatus? _status;
  final List<OfferListItem> _items = [];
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
      final r = await ref.read(offerRepositoryProvider).mine(status: _status, page: _page + 1);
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
    if (mounted) await _reload(); // the list reflects edits and cancellations when coming back
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return Scaffold(
      appBar: AppBar(title: Text(l.offersMyTitle, key: const Key('offers-title'))),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('new-offer'),
        onPressed: () => _open('/offers/new'),
        icon: const Icon(Icons.add),
        label: Text(l.offerNew),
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
                    key: Key('filter-${s?.api ?? 'ALL'}'),
                    label: Text(s == null ? l.filterAll : l.offerStatusName(s)),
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
              emptyText: _status == null ? l.offersEmpty : l.offersEmptyFilter,
              child: RefreshIndicator(
                onRefresh: _reload,
                child: NotificationListener<ScrollNotification>(
                  onNotification: (n) {
                    if (n.metrics.pixels >= n.metrics.maxScrollExtent - 200) _more();
                    return false;
                  },
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsetsDirectional.only(bottom: 88),
                    itemCount: _items.length + (_hasMore || _error != null ? 1 : 0),
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      if (i >= _items.length) {
                        if (_error != null) return Padding(padding: const EdgeInsets.all(16), child: ErrorBanner(message: _error!, onRetry: _more));
                        return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
                      }
                      final o = _items[i];
                      return ListTile(
                        key: Key('offer-${o.id}'),
                        onTap: () => _open('/offers/${o.id}'),
                        leading: Icon(o.category.isFood ? Icons.restaurant_outlined : Icons.inventory_2_outlined),
                        title: Text(o.itemName),
                        subtitle: Text('${formatQuantity(o.quantity, lang)} ${l.offerUnitName(o.unit)} · ${l.offerUntil(formatShortDate(o.availabilityEnd, lang))}'),
                        trailing: TileTrailing(child: OfferStatusChip(status: o.status)),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// A decimal string for display: trailing zeros dropped, Western digits (BR-BIA-01).
String formatQuantity(String q, String languageCode) {
  final v = double.tryParse(q);
  if (v == null) return q;
  return v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2).replaceAll(RegExp(r'0$'), '');
}
