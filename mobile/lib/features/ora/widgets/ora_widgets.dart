import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../l10n/app_localizations.dart';
import '../../dcm/widgets/offer_labels.dart';
import '../data/models.dart';
import '../providers/ora_providers.dart';

String placementLabelName(AppLocalizations l, PlacementLabel label) =>
    label == PlacementLabel.featured ? l.placementFeatured : l.placementSponsored;

/// The visible label of a placement: "Sponsored" is always shown as such (FR-ORA-07).
class PlacementChip extends StatelessWidget {
  const PlacementChip({super.key, required this.label});

  final PlacementLabel label;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final featured = label == PlacementLabel.featured;
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: featured ? scheme.primaryContainer : scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(placementLabelName(l, label),
          style: TextStyle(color: featured ? scheme.onPrimaryContainer : scheme.onTertiaryContainer, fontWeight: FontWeight.w600)),
    );
  }
}

/// Placements as cards (home and browse, FR-ORA-04); tapping opens the organization's profile.
class PlacementCards extends StatelessWidget {
  const PlacementCards({super.key, required this.placements, this.title});

  final List<Placement> placements;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (placements.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title ?? l.placementsHome, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 4),
      for (final p in placements)
        Card(
          key: Key('placement-${p.id}'),
          child: ListTile(
            leading: const Icon(Icons.workspace_premium_outlined),
            title: Text(p.organization.name),
            subtitle: Align(alignment: AlignmentDirectional.centerStart, child: PlacementChip(key: Key('placement-label-${p.id}'), label: p.label)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/organizations/${p.organization.id}'),
          ),
        ),
    ]);
  }
}

/// Home: the active placements, loaded on their own (every Approved account, FR-ORA-04).
class HomePlacements extends ConsumerStatefulWidget {
  const HomePlacements({super.key});

  @override
  ConsumerState<HomePlacements> createState() => _HomePlacementsState();
}

class _HomePlacementsState extends ConsumerState<HomePlacements> {
  List<Placement>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final items = await ref.read(recognitionRepositoryProvider).activePlacements();
      if (mounted) setState(() => _items = items);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (_error != null) {
      return TextButton.icon(key: const Key('home-placements-retry'), onPressed: _load, icon: const Icon(Icons.refresh), label: Text(l.retry));
    }
    final items = _items;
    if (items == null) return const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator());
    return Padding(
      padding: EdgeInsetsDirectional.only(bottom: items.isEmpty ? 0 : 16),
      child: PlacementCards(key: const Key('home-placements'), placements: items),
    );
  }
}

/// One ranked Donator (FR-ORA-01/08): score and the figures behind it.
class RankingCard extends StatelessWidget {
  const RankingCard({super.key, required this.entry, this.action});

  final RankingEntry entry;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);
    final e = entry;
    return Card(
      key: Key('rank-${e.organization.id}'),
      child: Padding(
        padding: const EdgeInsetsDirectional.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(radius: 16, child: Text('${e.rank}')),
            const SizedBox(width: 12),
            Expanded(child: Text(e.organization.name, style: theme.textTheme.titleMedium)),
          ]),
          const SizedBox(height: 4),
          Text(l.rankingScore(formatNumber(e.score, lang)), key: Key('rank-score-${e.organization.id}'), style: theme.textTheme.titleSmall),
          Text(l.rankingCompleted('${e.completed}')),
          Text(l.rankingKg(formatNumber(e.estimatedKg, lang))),
          Text(l.rankingConsistency(formatNumber((e.consistency * 100).round(), lang))),
          Text(e.averageRating == null ? l.noRatings : l.rankingRating(formatNumber(e.averageRating!, lang))),
          Text(l.rankingCharities('${e.distinctCharities}')),
          if (e.totals.isNotEmpty)
            Text([
              for (final t in e.totals)
                '${formatNumber(t.quantity, lang)} ${l.offerUnitName(t.unit)}${t.category == null ? '' : ' · ${l.offerCategoryName(t.category!)}'}',
            ].join('، '), style: theme.textTheme.bodySmall),
          if (action != null) Align(alignment: AlignmentDirectional.centerEnd, child: action),
        ]),
      ),
    );
  }
}
