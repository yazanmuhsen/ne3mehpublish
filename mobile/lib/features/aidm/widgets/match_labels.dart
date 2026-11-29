import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/formatters.dart';
import '../../../l10n/app_localizations.dart';
import '../../dcm/screens/my_offers_screen.dart' show formatQuantity;
import '../../dcm/widgets/offer_labels.dart';
import '../../ovam/data/models.dart' show PublicOrganization;
import '../data/models.dart';

extension MatchLabels on AppLocalizations {
  String matchStatusName(MatchStatus s) => switch (s) {
    MatchStatus.pending => matchStatusPending,
    MatchStatus.donorAccepted => matchStatusDonorAccepted,
    MatchStatus.receiverAccepted => matchStatusReceiverAccepted,
    MatchStatus.confirmed => matchStatusConfirmed,
    MatchStatus.completed => matchStatusCompleted,
    MatchStatus.rejected => matchStatusRejected,
    MatchStatus.expired => matchStatusExpired,
    MatchStatus.cancelled => matchStatusCancelled,
  };

  String fitName(QuantityFit f) => switch (f) {
    QuantityFit.partial => fitPartial,
    QuantityFit.full => fitFull,
    QuantityFit.oversized => fitOversized,
    QuantityFit.differentUnit => fitDifferentUnit,
  };

  String sourceName(SuitabilitySource s) => switch (s) {
    SuitabilitySource.ai => sourceAi,
    SuitabilitySource.categoryOnly => sourceCategoryOnly,
    SuitabilitySource.fallback => sourceFallback,
  };

  String cancelReasonName(String code) => switch (code) {
    'OFFER_EDITED' => cancelOfferEdited,
    'OFFER_CANCELLED' => cancelOfferCancelled,
    'OFFER_EXPIRED' => cancelOfferExpired,
    'REQUEST_EDITED' => cancelRequestEdited,
    'REQUEST_CLOSED' => cancelRequestClosed,
    'REQUEST_EXPIRED' => cancelRequestExpired,
    'ACCOUNT_RESTRICTED' => cancelAccountRestricted,
    'COMPETING_OFFER_MATCHED' => cancelCompetingOfferMatched,
    'REQUEST_FULLY_COVERED' => cancelRequestFullyCovered,
    'COLLECTION_WINDOW_ENDED' => cancelCollectionWindowEnded,
    'CANCELLED_BY_DONOR' => cancelByDonor,
    'CANCELLED_BY_ADMIN' => cancelByAdmin,
    _ => code,
  };

  /// S, Q, L, A, U in table order.
  List<String> get componentNames => [compSuitability, compQuantity, compLocation, compAvailability, compUrgency];

  String timeLeft(int seconds) {
    if (seconds < 60) return timeLeftUnderMinute;
    final m = seconds ~/ 60;
    return m < 60 ? timeLeftMinutes('$m') : timeLeftHours('${m ~/ 60}', '${m % 60}');
  }

  /// C6: whole km, 0 = "less than 1 km".
  String distance(int km) => km == 0 ? distanceUnder1 : distanceKm('$km');

  /// C5: the template explanation, written in the viewer's language from the stored components.
  String templateExplanation(MatchDetail m, String lang) {
    final points = [for (var i = 0; i < 5; i++) m.weights.list[i] * m.components.list[i]];
    final weighted = [for (var i = 0; i < 5; i++) if (m.weights.list[i] > 0) i];
    weighted.sort((a, b) => points[b].compareTo(points[a]));
    final best = weighted.isEmpty ? 0 : weighted.first;
    // Weakest = the largest share of its weight left unearned.
    final byLoss = [...weighted]..sort((a, b) => (m.weights.list[b] - points[b]).compareTo(m.weights.list[a] - points[a]));
    final worst = byLoss.isEmpty ? 0 : byLoss.first;
    return explainTemplate(formatNumber(m.score, lang), fitName(m.fit), componentNames[best], componentNames[worst]);
  }
}

/// The effective match status as a chip.
class MatchStatusChip extends StatelessWidget {
  const MatchStatusChip({super.key, required this.status});

  final MatchStatus status;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = Theme.of(context).colorScheme;
    final (bg, fg) = switch (status) {
      MatchStatus.confirmed || MatchStatus.completed => (s.primaryContainer, s.onPrimaryContainer),
      MatchStatus.rejected || MatchStatus.expired || MatchStatus.cancelled => (s.surfaceContainerHighest, s.onSurfaceVariant),
      _ => (s.secondaryContainer, s.onSecondaryContainer),
    };
    return Container(
      key: Key('mstatus-${status.api}'),
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Text(l.matchStatusName(status), style: TextStyle(color: fg)),
    );
  }
}

/// The score as a badge (2 decimals, Western digits).
class ScoreBadge extends StatelessWidget {
  const ScoreBadge({super.key, required this.score});

  final double score;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(border: Border.all(color: s.primary), borderRadius: BorderRadius.circular(12)),
      child: Text(l.matchScore(score.toStringAsFixed(2)), style: TextStyle(color: s.primary, fontWeight: FontWeight.w600)),
    );
  }
}

/// PFR-AIDM-02: the component table — value, weight, points — and the total.
class ScoreTable extends StatelessWidget {
  const ScoreTable({super.key, required this.components, required this.weights, required this.score});

  final ScoreComponents components;
  final MatchWeights weights;
  final double score;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final bold = Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600);
    TableRow row(List<String> cells, {TextStyle? style, LocalKey? key}) => TableRow(
      key: key,
      children: [
        for (final (i, c) in cells.indexed)
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(vertical: 4, horizontal: 4),
            child: Text(c, style: style, textAlign: i == 0 ? TextAlign.start : TextAlign.end),
          ),
      ],
    );
    return Table(
      key: const Key('score-table'),
      columnWidths: const {0: FlexColumnWidth(2), 1: FlexColumnWidth(), 2: FlexColumnWidth(), 3: FlexColumnWidth()},
      children: [
        row([l.scoreTitle, l.colValue, l.colWeight, l.colPoints], style: bold),
        for (var i = 0; i < 5; i++)
          row(
            [
              l.componentNames[i],
              components.list[i].toStringAsFixed(4),
              '${weights.list[i]}',
              (weights.list[i] * components.list[i]).toStringAsFixed(2),
            ],
            key: ValueKey('comp-$i'),
          ),
        row([l.scoreTotal, '', '${weights.total}', score.toStringAsFixed(2)], style: bold, key: const ValueKey('score-total')),
      ],
    );
  }
}

/// "3 h 20 min left" plus why it closes (C7).
class TimeLeftText extends StatelessWidget {
  const TimeLeftText({super.key, required this.seconds, required this.byWindows});

  final int seconds;
  final bool byWindows;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Row(children: [
      Icon(Icons.schedule, size: 16, color: Theme.of(context).colorScheme.onSurfaceVariant),
      const SizedBox(width: 4),
      Flexible(child: Text('${l.timeLeft(seconds)} · ${byWindows ? l.closesByWindows : l.closesByExpiry}', key: const Key('time-left'))),
    ]);
  }
}

/// Tags (Verified, …) and rating of a public profile; null rating = "No ratings yet".
class OrgBadges extends StatelessWidget {
  const OrgBadges({super.key, required this.org});

  final PublicOrganization org;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
      for (final t in org.tags)
        if (t == 'VERIFIED')
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.verified, size: 16, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 2),
            Text(l.tagVerified),
          ]),
      Text(org.rating == null ? l.noRatingsYet : '★ ${formatNumber(org.rating!.average, lang)} (${org.rating!.count})'),
    ]);
  }
}

/// One proposal in a list (inbox, ranked lists, administrators).
class MatchTile extends StatelessWidget {
  const MatchTile({super.key, required this.match, required this.onTap, this.showCounterparty = true});

  final MatchSummary match;
  final VoidCallback onTap;
  final bool showCounterparty;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final m = match;
    final requestName = m.request.itemName ?? l.offerCategoryName(m.request.category);
    return ListTile(
      key: Key('match-${m.id}'),
      onTap: onTap,
      title: Text('${m.offer.itemName} → $requestName'),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (showCounterparty) Text(m.counterparty.name),
        Text('${formatQuantity(m.offer.quantity, lang)} ${l.offerUnitName(m.offer.unit)} · ${l.fitName(m.fit)}'),
        if (m.timeLeftSeconds != null) TimeLeftText(seconds: m.timeLeftSeconds!, byWindows: m.closesBecauseWindows),
        const SizedBox(height: 4),
        Wrap(spacing: 8, runSpacing: 4, children: [ScoreBadge(score: m.score), MatchStatusChip(status: m.status)]),
      ]),
      isThreeLine: true,
    );
  }
}
