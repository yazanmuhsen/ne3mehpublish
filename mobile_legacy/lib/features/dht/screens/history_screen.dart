import 'package:ne3meh/core/widgets/form_kit.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/formatters.dart';
import '../../../l10n/app_localizations.dart';
import '../../aidm/widgets/paged_list.dart';
import '../../dcc/data/models.dart';
import '../../dcc/providers/dcc_providers.dart';
import '../../dcc/widgets/dcc_labels.dart';
import '../../dcm/data/models.dart' show OfferCategory;
import '../../dcm/data/offer_rules.dart' show ammanNow;
import '../../dcm/providers/dcm_providers.dart';
import '../../dcm/screens/my_offers_screen.dart' show formatQuantity;
import '../../dcm/widgets/offer_labels.dart';

/// H1 — Donation history (FR-DHT-01…05): Active / Completed / Cancelled, category, confirmation date range
/// and sort, all combinable. Own donations only; administrators see all. Replaces 2.6's minimal list.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key, this.admin = false});

  final bool admin;

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  HistoryFilters _f = const HistoryFilters();

  Future<void> _pick({required bool from}) async {
    final today = ammanNow(ref.read(offerNowProvider)()).today;
    final current = (from ? _f.from : _f.to) ?? today;
    final picked = await ref.read(datePickerProvider)(context, initial: current, first: DateTime(2024), last: today);
    if (picked == null) return;
    setState(() => _f = from ? _f.copyWith(from: () => picked) : _f.copyWith(to: () => picked));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final filtered = _f.category != null || _f.from != null || _f.to != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.historyTitle, key: const Key('donations-title')),
        actions: [
          IconButton(
            key: const Key('history-sort'),
            tooltip: _f.ascending ? l.historyOldest : l.historyNewest,
            icon: Icon(_f.ascending ? Icons.arrow_upward : Icons.arrow_downward),
            onPressed: () => setState(() => _f = _f.copyWith(ascending: !_f.ascending)),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 0),
            child: Row(children: [
              for (final v in DonationView.values)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    key: Key('dview-${v.api}'),
                    label: Text(l.viewName(v)),
                    selected: _f.view == v,
                    onSelected: (_) => setState(() => _f = _f.copyWith(view: v)),
                  ),
                ),
            ]),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(children: [
              PopupMenuButton<OfferCategory?>(
                key: const Key('history-category'),
                onSelected: (c) => setState(() => _f = _f.copyWith(category: () => c)),
                itemBuilder: (_) => [
                  PopupMenuItem(value: null, child: Text(l.historyAllCategories)),
                  for (final c in OfferCategory.values) PopupMenuItem(key: Key('hcat-${c.api}'), value: c, child: Text(l.offerCategoryName(c))),
                ],
                child: Chip(avatar: const Icon(Icons.category_outlined, size: 18),
                    label: Text(_f.category == null ? l.historyAllCategories : l.offerCategoryName(_f.category!))),
              ),
              const SizedBox(width: 8),
              ActionChip(
                key: const Key('history-from'),
                avatar: const Icon(Icons.event, size: 18),
                label: Text(_f.from == null ? l.historyAnyFrom : l.historyFrom(formatShortDate(_f.from!, lang))),
                onPressed: () => _pick(from: true),
              ),
              const SizedBox(width: 8),
              ActionChip(
                key: const Key('history-to'),
                avatar: const Icon(Icons.event, size: 18),
                label: Text(_f.to == null ? l.historyAnyTo : l.historyTo(formatShortDate(_f.to!, lang))),
                onPressed: () => _pick(from: false),
              ),
              if (_f.from != null || _f.to != null) ...[
                const SizedBox(width: 8),
                ActionChip(
                  key: const Key('history-clear-dates'),
                  avatar: const Icon(Icons.clear, size: 18),
                  label: Text(l.historyClearDates),
                  onPressed: () => setState(() => _f = _f.copyWith(from: () => null, to: () => null)),
                ),
              ],
            ]),
          ),
          Expanded(
            child: PagedList<DonationSummary>(
              loadKey: _f,
              load: (ref, page) => ref.read(donationRepositoryProvider).list(filters: _f, page: page),
              emptyText: filtered ? l.historyEmptyFiltered : l.donationsEmpty,
              itemBuilder: (context, d, reload) => ListTile(
                key: Key('donation-${d.id}'),
                onTap: () async {
                  await context.push(widget.admin ? '/admin/donations/${d.id}' : '/donations/${d.id}');
                  await reload();
                },
                title: Text(d.itemName),
                subtitle: Text('${formatQuantity(d.quantity, lang)} ${l.offerUnitName(d.unit)} · ${l.offerCategoryName(d.category)}\n'
                    '${l.donationWith(d.counterparty.name)} · ${l.historyConfirmedOn(formatShortDate(d.confirmedAt.toLocal(), lang))}'),
                isThreeLine: true,
                trailing: TileTrailing(child: Text(l.offerStatusName(d.offerStatus))),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
