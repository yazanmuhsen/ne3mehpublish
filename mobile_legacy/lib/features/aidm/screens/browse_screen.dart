import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../dcm/data/models.dart' show OfferCategory;
import '../../dcm/screens/my_offers_screen.dart' show formatQuantity;
import '../../dcm/widgets/offer_labels.dart';
import '../../ovam/data/models.dart' show PageResult;
import '../data/models.dart';
import '../providers/aidm_providers.dart';
import '../widgets/match_labels.dart';
import '../../ora/data/models.dart' show Placement;
import '../../ora/widgets/ora_widgets.dart';
import '../widgets/paged_list.dart';

/// M4 — Receivers browse effectively Available offers of Approved donors (PFR-AIDM-03): newest first,
/// category filter, donor name/tags/rating, approximate distance, link to an existing proposal, and the
/// placement slot (2.14, empty until then). No action on an offer.
class BrowseScreen extends ConsumerStatefulWidget {
  const BrowseScreen({super.key});

  @override
  ConsumerState<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends ConsumerState<BrowseScreen> {
  OfferCategory? _category;
  List<Map<String, dynamic>> _featured = const [];

  Future<PageResult<BrowseOffer>> _load(WidgetRef ref, int page) async {
    final p = await ref.read(matchRepositoryProvider).browse(category: _category, page: page);
    if (page == 1 && mounted) setState(() => _featured = p.featured);
    return PageResult(items: p.items, page: p.page, total: p.total);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return Scaffold(
      appBar: AppBar(title: Text(l.browseTitle, key: const Key('browse-title'))),
      body: SafeArea(
        child: Column(children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(children: [
              for (final c in [null, ...OfferCategory.values])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    key: Key('bfilter-${c?.api ?? 'ALL'}'),
                    label: Text(c == null ? l.filterAll : l.offerCategoryName(c)),
                    selected: _category == c,
                    onSelected: (_) => setState(() => _category = c),
                  ),
                ),
            ]),
          ),
          Expanded(
            child: PagedList<BrowseOffer>(
              loadKey: _category,
              load: _load,
              emptyText: l.browseEmpty,
              header: _featured.isEmpty
                  ? Padding(padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8), child: Text(l.browseInfo, key: const Key('browse-info')))
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      // Module 2.14: the active placements (FR-ORA-04).
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 4),
                        child: PlacementCards(key: const Key('featured-slot'), title: l.browseFeatured,
                            placements: [for (final f in _featured) Placement.fromJson(f)]),
                      ),
                      Padding(padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8), child: Text(l.browseInfo)),
                    ]),
              itemBuilder: (context, o, reload) => ListTile(
                key: Key('browse-${o.id}'),
                onTap: () => context.push('/browse/${o.id}'),
                title: Text(o.itemName),
                subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${formatQuantity(o.quantity, lang)} ${l.offerUnitName(o.unit)} · ${l.offerCategoryName(o.category)}'),
                  Text(o.donor.name),
                  OrgBadges(org: o.donor),
                  if (o.approxKm != null) Text(l.distance(o.approxKm!)),
                  if (o.availabilityEnd != null) Text(l.offerUntil(formatShortDate(o.availabilityEnd!, lang))),
                  if (o.hasProposalWithMe) Text(l.browseHasProposal, key: Key('has-proposal-${o.id}'), style: TextStyle(color: Theme.of(context).colorScheme.primary)),
                ]),
                isThreeLine: true,
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// A browsed offer: public fields and the donor's public profile; a link to my proposal if one exists.
class BrowseOfferScreen extends ConsumerStatefulWidget {
  const BrowseOfferScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<BrowseOfferScreen> createState() => _BrowseOfferScreenState();
}

class _BrowseOfferScreenState extends ConsumerState<BrowseOfferScreen> {
  BrowseOfferDetail? _detail;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await ref.read(matchRepositoryProvider).browseOffer(widget.id);
      if (mounted) setState(() => _detail = d);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final d = _detail;
    return Scaffold(
      appBar: AppBar(title: Text(d?.offer.itemName ?? l.browseTitle)),
      body: SafeArea(
        child: StateView(
          loading: _loading && d == null,
          error: d == null ? _error : null,
          onRetry: _load,
          child: d == null
              ? const SizedBox.shrink()
              : FormScroll(children: [
                  InfoRow(label: l.offerCategory, value: l.offerCategoryName(d.offer.category)),
                  InfoRow(label: l.offerQuantity, value: '${formatQuantity(d.offer.quantity, lang)} ${l.offerUnitName(d.offer.unit)}'),
                  if (d.offer.expiryDate != null) InfoRow(label: l.offerExpiry, value: formatLongDate(d.offer.expiryDate!, lang)),
                  if (d.offer.availabilityEnd != null) InfoRow(label: l.offerAvailabilityEnd, value: formatLongDate(d.offer.availabilityEnd!, lang)),
                  if (d.offer.notes != null) InfoRow(label: l.offerNotes, value: d.offer.notes),
                  InfoRow(label: l.handlingRefrigerated, value: l.answer(d.offer.handling.refrigerated)),
                  InfoRow(label: l.handlingSealed, value: l.answer(d.offer.handling.sealedPackaging)),
                  InfoRow(label: l.handlingFitsCar, value: l.answer(d.offer.handling.fitsPassengerCar)),
                  if (d.approxKm != null) Text(l.distance(d.approxKm!), key: const Key('browse-distance')),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(d.donor.name),
                    subtitle: OrgBadges(org: d.donor),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/organizations/${d.donor.id}'),
                  ),
                  const SizedBox(height: 12),
                  if (d.myMatchId != null)
                    FilledButton.icon(
                      key: const Key('open-my-proposal'),
                      onPressed: () => context.push('/matches/${d.myMatchId}'),
                      icon: const Icon(Icons.handshake_outlined),
                      label: Text(l.browseOpenProposal),
                    )
                  else
                    Text(l.browseInfo),
                ]),
        ),
      ),
    );
  }
}
