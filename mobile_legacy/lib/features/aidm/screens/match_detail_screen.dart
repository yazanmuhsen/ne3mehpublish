import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../cnm/widgets/request_labels.dart';
import '../../dcm/data/models.dart' show OfferWindow;
import '../../dcm/screens/my_offers_screen.dart' show formatQuantity;
import '../../dcm/widgets/offer_labels.dart';
import '../data/models.dart';
import '../providers/aidm_providers.dart';
import '../widgets/match_labels.dart';

/// M3 — Proposal / match detail (PFR-AIDM-01/02, FR-AIDM-06/07) for the two parties, and the
/// administrator view (PFR-AIDM-05: AI reason, S source, addresses, no actions).
class MatchDetailScreen extends ConsumerStatefulWidget {
  const MatchDetailScreen({super.key, required this.id, this.admin = false});

  final String id;
  final bool admin;

  @override
  ConsumerState<MatchDetailScreen> createState() => _MatchDetailScreenState();
}

class _MatchDetailScreenState extends ConsumerState<MatchDetailScreen> {
  MatchDetail? _match;
  AdminMatchDetail? _admin;
  String? _error;
  bool _loading = true;
  bool _busy = false;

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
      final repo = ref.read(matchRepositoryProvider);
      if (widget.admin) {
        final a = await repo.adminGet(widget.id);
        if (mounted) {
          setState(() {
            _admin = a;
            _match = a.match;
          });
        }
      } else {
        final m = await repo.get(widget.id);
        if (mounted) setState(() => _match = m);
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _act(Future<void> Function() fn) async {
    setState(() => _busy = true);
    try {
      await fn();
    } on ApiException catch (e) {
      if (mounted) showToast(context, apiErrorMessage(AppLocalizations.of(context), e));
      await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _accept() async {
    final l = AppLocalizations.of(context);
    if (!await confirmDialog(context, message: l.acceptConfirmMessage, action: l.matchAccept)) return;
    await _act(() async {
      final r = await ref.read(matchRepositoryProvider).accept(widget.id);
      if (!mounted) return;
      setState(() => _match = r.match);
      showToast(context, r.confirmed ? l.matchConfirmedToast : l.acceptedWaiting);
    });
  }

  Future<void> _reject() async {
    final l = AppLocalizations.of(context);
    final reason = TextEditingController();
    final ok = await confirmDialog(
      context,
      message: l.rejectMessage,
      action: l.matchReject,
      extra: TextField(
        key: const Key('reject-reason'),
        controller: reason,
        maxLength: 500,
        maxLines: 3,
        minLines: 1,
        decoration: InputDecoration(labelText: l.rejectReasonLabel),
      ),
    );
    if (!ok) return;
    await _act(() async {
      final m = await ref.read(matchRepositoryProvider).reject(widget.id, reason: reason.text);
      if (!mounted) return;
      setState(() => _match = m);
      showToast(context, l.rejectedToast);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final m = _match;
    return Scaffold(
      appBar: AppBar(title: Text(m == null ? l.matchesTitle : m.offer.itemName, key: const Key('match-title'))),
      body: SafeArea(
        child: StateView(
          loading: _loading && m == null,
          error: m == null ? _error : null,
          onRetry: _load,
          child: m == null ? const SizedBox.shrink() : RefreshIndicator(onRefresh: _load, child: _body(context, m)),
        ),
      ),
    );
  }

  Widget _windows(BuildContext context, List<OfferWindow> windows, String lang) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final w in windows)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.schedule),
          title: Text(formatLongDate(w.date, lang)),
          subtitle: Text('${w.start} – ${w.end}', textDirection: TextDirection.ltr),
        ),
    ],
  );

  Widget _body(BuildContext context, MatchDetail m) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);
    final a = _admin;
    final aiText = m.explanation.textFor(lang);
    final title = theme.textTheme.titleMedium;
    return FormScroll(children: [
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        ScoreBadge(score: m.score),
        MatchStatusChip(status: m.status),
        Text(l.fitName(m.fit), key: const Key('match-fit')),
      ]),
      if (m.timeLeftSeconds != null && m.closesAt != null) ...[
        const SizedBox(height: 8),
        TimeLeftText(seconds: m.timeLeftSeconds!, byWindows: m.expiresAt != null && m.closesAt!.isBefore(m.expiresAt!)),
      ],
      if (m.cancelReason != null)
        Padding(padding: const EdgeInsets.only(top: 8), child: Text(l.cancelReasonName(m.cancelReason!), key: const Key('cancel-reason'))),
      if (m.rejectReason != null)
        Padding(padding: const EdgeInsets.only(top: 8), child: Text(l.reasonShown(m.rejectReason!), key: const Key('reject-reason-shown'))),
      if (m.confirmedAt != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: FilledButton.icon(
            key: const Key('open-donation'),
            onPressed: () => context.push(widget.admin ? '/admin/donations/${m.id}' : '/donations/${m.id}'),
            icon: const Icon(Icons.forum_outlined),
            label: Text(l.openDonation),
          ),
        ),
      if (m.counted != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(l.countedLabel(formatQuantity(m.counted!, lang), l.offerUnitName(m.request.unit)), key: const Key('counted')),
        ),
      if (a != null) ...[
        const SizedBox(height: 12),
        Text(l.adminReadOnly, key: const Key('admin-read-only')),
        InfoRow(label: l.adminDonor, value: a.donor.name),
        InfoRow(label: l.adminReceiver, value: a.receiver.name),
        InfoRow(label: l.adminSource, value: l.sourceName(a.source)),
        InfoRow(label: l.adminAiReason, value: a.aiReason),
        Text(a.explanationAi ? l.adminExplanationAi : l.adminExplanationTemplate),
        if (a.minScoreUsed != null) Text(l.adminMinScore('${a.minScoreUsed}')),
        if (a.distanceKm != null) Text(l.adminDistance(a.distanceKm!.toStringAsFixed(2))),
        if (a.bestOverlap != null) Text(l.adminBestOverlap(a.bestOverlap!), textDirection: TextDirection.ltr),
        InfoRow(label: l.adminPickup, value: a.offerPickup.address),
        InfoRow(label: l.adminRequestAddress, value: a.requestAddress.address),
      ],
      const SizedBox(height: 16),
      // The explanation in the viewer's language (C5), then the component table.
      Text(l.explanationTitle, style: title),
      const SizedBox(height: 4),
      Text(aiText ?? l.templateExplanation(m, lang), key: const Key('explanation')),
      if (widget.admin || m.source != SuitabilitySource.ai)
        Padding(padding: const EdgeInsets.only(top: 4), child: Text(l.sourceName(m.source), key: const Key('source'))),
      const SizedBox(height: 12),
      ScoreTable(components: m.components, weights: m.weights, score: m.score),
      if (m.status.isOpen && m.currentRemaining != null) ...[
        const SizedBox(height: 12),
        Text(l.currentFitTitle, style: title),
        Text(
          l.currentFitText(formatQuantity(m.currentRemaining!, lang), formatQuantity(m.currentWouldCount ?? '0', lang), l.offerUnitName(m.request.unit)),
          key: const Key('current-fit'),
        ),
      ],
      const SizedBox(height: 16),
      Text(l.matchCounterparty, style: title),
      ListTile(
        contentPadding: EdgeInsets.zero,
        key: const Key('counterparty'),
        title: Text(m.counterparty.name),
        subtitle: OrgBadges(org: m.counterparty),
        trailing: widget.admin ? null : const Icon(Icons.chevron_right),
        onTap: widget.admin ? null : () => context.push('/organizations/${m.counterparty.id}'),
      ),
      if (m.approxKm != null) Text(l.distance(m.approxKm!), key: const Key('distance')),
      if (!widget.admin) ...[
        const SizedBox(height: 8),
        if (m.counterpartyLocation != null) ...[
          Text(l.matchLocationSection, style: title),
          InfoRow(label: l.matchLocationSection, value: m.counterpartyLocation!.address),
          Text(
            '${m.counterpartyLocation!.latitude.toStringAsFixed(5)}, ${m.counterpartyLocation!.longitude.toStringAsFixed(5)}',
            key: const Key('counterparty-pin'),
            textDirection: TextDirection.ltr,
          ),
        ] else
          Text(l.matchPrivacyNote, key: const Key('privacy-note'), style: theme.textTheme.bodySmall),
      ],
      const SizedBox(height: 16),
      Text(l.matchOfferSection, style: title),
      InfoRow(label: l.offerCategory, value: l.offerCategoryName(m.offer.category)),
      InfoRow(label: l.offerQuantity, value: '${formatQuantity(m.offer.quantity, lang)} ${l.offerUnitName(m.offer.unit)}'),
      if (m.offer.expiryDate != null) InfoRow(label: l.offerExpiry, value: formatLongDate(m.offer.expiryDate!, lang)),
      InfoRow(label: l.handlingRefrigerated, value: l.answer(m.offer.handling.refrigerated)),
      InfoRow(label: l.handlingSealed, value: l.answer(m.offer.handling.sealedPackaging)),
      InfoRow(label: l.handlingFitsCar, value: l.answer(m.offer.handling.fitsPassengerCar)),
      _windows(context, m.offer.windows, lang),
      const SizedBox(height: 16),
      Text(l.matchRequestSection, style: title),
      InfoRow(label: l.offerItemName, value: m.request.itemName ?? l.offerCategoryName(m.request.category)),
      InfoRow(label: l.offerQuantity, value: l.requestRemainingOf(formatQuantity(m.request.remaining, lang), formatQuantity(m.request.quantity, lang), l.offerUnitName(m.request.unit))),
      InfoRow(label: l.requestUrgency, value: l.urgencyName(m.request.urgency)),
      if (m.request.neededBy != null) InfoRow(label: l.requestNeededBy, value: formatLongDate(m.request.neededBy!, lang)),
      _windows(context, m.request.windows, lang),
      if (m.canAccept || m.canReject) ...[
        const SizedBox(height: 16),
        Row(children: [
          if (m.canAccept)
            Expanded(child: BusyButton(key: const Key('match-accept'), label: l.matchAccept, busy: _busy, onPressed: _accept, icon: Icons.check)),
          if (m.canAccept && m.canReject) const SizedBox(width: 12),
          if (m.canReject)
            Expanded(child: BusyButton(key: const Key('match-reject'), label: l.matchReject, busy: _busy, onPressed: _reject, outlined: true, icon: Icons.close)),
        ]),
      ] else if (m.status.isOpen && !widget.admin)
        Padding(padding: const EdgeInsets.only(top: 16), child: Text(l.waitingOther, key: const Key('waiting-other'))),
      const SizedBox(height: 16),
      Text(l.matchHistory, style: title),
      for (final h in m.history)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(l.matchStatusName(h.toStatus)),
          subtitle: Text([
            h.actorName,
            formatLongDate(h.at.toLocal(), lang),
            if (h.cancelReason != null) l.cancelReasonName(h.cancelReason!),
            if (h.reason != null) l.reasonShown(h.reason!),
          ].join(' · ')),
        ),
    ]);
  }
}
