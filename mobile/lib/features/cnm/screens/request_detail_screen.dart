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
import '../../ovam/widgets/admin_dialogs.dart';
import '../data/models.dart';
import '../providers/cnm_providers.dart';
import '../widgets/request_labels.dart';

/// R3 detail (owner) and R6 administrator view (PFR-CNM-01): requested / matched / remaining,
/// confirmed matches (the ledger), open-proposal count, actions, history behind a button.
class RequestDetailScreen extends ConsumerStatefulWidget {
  const RequestDetailScreen({super.key, required this.id, this.admin = false});

  final String id;
  final bool admin;

  @override
  ConsumerState<RequestDetailScreen> createState() => _RequestDetailScreenState();
}

class _RequestDetailScreenState extends ConsumerState<RequestDetailScreen> {
  DonationRequest? _req;
  bool _loading = true;
  String? _error;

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
      final r = await ref.read(requestRepositoryProvider).get(widget.id);
      if (mounted) setState(() => _req = r);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _close() async {
    final l = AppLocalizations.of(context);
    final done = await showReasonDialog(
      context,
      title: l.requestCloseTitle,
      warning: l.requestCloseWarning,
      reasonRequired: false,
      confirmLabel: l.requestCloseAction,
      onConfirm: (reason) async {
        final r = await ref.read(requestRepositoryProvider).close(widget.id, reason: reason);
        if (mounted) setState(() => _req = r.request);
      },
    );
    if (done && mounted) showToast(context, l.requestClosed);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final r = _req;
    String q(String v) => formatQuantity(v, lang);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.admin ? l.requestAdminTitle : l.requestDetailTitle),
        actions: [
          if (r != null)
            IconButton(
              key: const Key('request-history'),
              tooltip: l.offerHistory,
              icon: const Icon(Icons.history),
              onPressed: () => context.push(widget.admin ? '/admin/requests/${r.id}/history' : '/requests/${r.id}/history'),
            ),
        ],
      ),
      body: SafeArea(
        child: StateView(
          loading: _loading && r == null,
          error: r == null ? _error : null,
          onRetry: _load,
          child: r == null
              ? const SizedBox.shrink()
              : RefreshIndicator(
                  onRefresh: _load,
                  child: FormScroll(children: [
                    Row(children: [
                      Expanded(
                        child: Text(r.itemName ?? l.requestUnnamed(l.offerCategoryName(r.category)),
                            style: theme.textTheme.headlineSmall, key: const Key('request-name')),
                      ),
                      RequestStatusChip(status: r.status),
                    ]),
                    if (r.status == RequestStatus.expired) ...[
                      const SizedBox(height: 8),
                      Text(l.requestExpiredNote, key: const Key('request-expired-note'), style: TextStyle(color: theme.colorScheme.error)),
                    ],
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                          for (final (key, label, value) in [
                            ('qty-requested', l.requestRequested, r.quantity),
                            ('qty-matched', l.requestMatched, r.matched),
                            ('qty-remaining', l.requestRemaining, r.remaining),
                          ])
                            Expanded(
                              child: Column(children: [
                                Text(label, style: theme.textTheme.labelMedium, textAlign: TextAlign.center),
                                Text('${q(value)} ${l.offerUnitName(r.unit)}', key: Key(key), style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
                              ]),
                            ),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 8),
                    InfoRow(label: l.offerCategory, value: l.offerCategoryName(r.category)),
                    Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [Text('${l.requestUrgency}: '), UrgencyBadge(urgency: r.urgency)]),
                    if (r.neededBy != null) InfoRow(label: l.requestNeededBy, value: formatLongDate(r.neededBy!, lang)),
                    InfoRow(label: l.requestOpenUntil, value: formatLongDate(r.openUntil, lang)),
                    if (r.notes != null) InfoRow(label: l.offerNotes, value: r.notes!),
                    InfoRow(label: l.handlingRefrigerated, value: r.handling.refrigerated ? l.answerYes : l.answerNo),
                    InfoRow(label: l.handlingSealed, value: r.handling.sealedPackaging ? l.answerYes : l.answerNo),
                    InfoRow(label: l.handlingFitsCar, value: r.handling.fitsPassengerCar ? l.answerYes : l.answerNo),
                    if (r.address != null) InfoRow(label: l.requestAddress, value: r.address!),
                    if (r.pendingProposals != null)
                      Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(l.offerOpenProposals('${r.pendingProposals}'))),
                    // Module 2.5: the request's ranked proposals (owner) or all its proposals (administrators).
                    TextButton.icon(
                      key: const Key('see-proposals'),
                      onPressed: () => context.push(widget.admin ? '/admin/matches?request_id=${r.id}' : '/requests/${r.id}/matches'),
                      icon: const Icon(Icons.handshake_outlined),
                      label: Text(l.seeProposals),
                    ),
                    const SizedBox(height: 12),
                    Text(l.offerWindows, style: theme.textTheme.titleMedium),
                    for (final w in r.windows)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.schedule),
                        title: Text(formatLongDate(w.date, lang)),
                        subtitle: Text('${w.start} – ${w.end}', textDirection: TextDirection.ltr),
                      ),
                    const SizedBox(height: 12),
                    Text(l.requestConfirmedMatches, style: theme.textTheme.titleMedium),
                    if (r.matches.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(l.requestNoMatches)),
                    for (final m in r.matches)
                      ListTile(
                        key: Key('ledger-${m.matchId}'),
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.handshake_outlined),
                        title: Text(l.ledgerCounted(
                          '${q(m.offerQuantity ?? '0')} ${m.offerUnit == null ? '' : l.offerUnitName(m.offerUnit!)}',
                          '${q(m.counted)} ${l.offerUnitName(r.unit)}',
                        )),
                        trailing: TileTrailing(child: Text(l.ledgerStateName(m.state))),
                      ),
                    const SizedBox(height: 24),
                    if (r.can(RequestAction.edit))
                      FilledButton.icon(
                        key: const Key('request-edit'),
                        onPressed: () async {
                          final saved = await context.push<bool>('/requests/${r.id}/edit');
                          if (saved == true && mounted) await _load();
                        },
                        icon: const Icon(Icons.edit_outlined),
                        label: Text(l.offerEditAction),
                      ),
                    if (r.can(RequestAction.close)) ...[
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        key: const Key('request-close'),
                        onPressed: _close,
                        icon: const Icon(Icons.lock_outline),
                        label: Text(l.requestCloseAction),
                        style: OutlinedButton.styleFrom(foregroundColor: theme.colorScheme.error),
                      ),
                    ],
                  ]),
                ),
        ),
      ),
    );
  }
}
