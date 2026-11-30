import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/digits.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../aidm/data/models.dart' show MatchSide;
import '../../dcm/providers/dcm_providers.dart' show newClientRequestId;
import '../../dcm/screens/my_offers_screen.dart' show formatQuantity;
import '../../dcm/widgets/offer_labels.dart';
import '../data/models.dart';
import '../providers/dcc_providers.dart';
import '../widgets/dcc_labels.dart';
import '../../thc/widgets/handoff_widgets.dart';

/// D2 — The donation page (FR-DCC-01…06): arrangement, handoff contacts, problem report and the
/// conversation. Administrators see it read-only, and the conversation only when GR-16 allows.
class DonationScreen extends ConsumerStatefulWidget {
  const DonationScreen({super.key, required this.id, this.admin = false});

  final String id;
  final bool admin;

  @override
  ConsumerState<DonationScreen> createState() => _DonationScreenState();
}

class _DonationScreenState extends ConsumerState<DonationScreen> {
  Donation? _d;
  List<Message> _messages = const [];
  String? _error;
  bool _loading = true;
  bool _busy = false;
  final _message = TextEditingController();

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final repo = ref.read(donationRepositoryProvider);
    try {
      final d = await repo.get(widget.id);
      final msgs = d.canRead ? (await repo.messages(widget.id)).items : const <Message>[];
      if (mounted) {
        setState(() {
          _d = d;
          _messages = msgs;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _act(Future<String?> Function() fn) async {
    setState(() => _busy = true);
    try {
      final toast = await fn();
      if (mounted && toast != null) showToast(context, toast);
    } on ApiException catch (e) {
      if (mounted) showToast(context, apiErrorMessage(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _busy = false);
      await _load();
    }
  }

  Future<void> _send() async {
    final text = _message.text.trim();
    if (text.isEmpty) return;
    await _act(() async {
      await ref.read(donationRepositoryProvider).post(widget.id, text, clientRequestId: newClientRequestId());
      _message.clear();
      return null;
    });
  }

  Future<void> _accept(Arrangement a) async {
    final l = AppLocalizations.of(context);
    await _act(() async {
      await ref.read(donationRepositoryProvider).accept(widget.id, expectedVersion: a.version);
      return l.arrangementAcceptedToast;
    });
  }

  Future<void> _reject(Arrangement a) async {
    final l = AppLocalizations.of(context);
    final reason = TextEditingController();
    final ok = await confirmDialog(context, message: l.arrangementReject, action: l.arrangementReject,
        extra: TextField(key: const Key('arr-reject-reason'), controller: reason, maxLength: 500, decoration: InputDecoration(labelText: l.arrangementRejectReason)));
    if (!ok) return;
    await _act(() async {
      await ref.read(donationRepositoryProvider).reject(widget.id, expectedVersion: a.version, reason: reason.text);
      return l.arrangementRejectedToast;
    });
  }

  Future<void> _review() async {
    await context.push('/donations/${widget.id}/review');
    await _load();
  }

  Future<void> _propose() async {
    await context.push('/donations/${widget.id}/arrangement');
    await _load();
  }

  Future<void> _editContact(HandoffContact? current) async {
    final l = AppLocalizations.of(context);
    final name = TextEditingController(text: current?.name ?? '');
    final phone = TextEditingController(text: current?.phone ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.myContact),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(l.contactHint),
          TextField(key: const Key('contact-name'), controller: name, maxLength: 100, decoration: InputDecoration(labelText: l.contactName)),
          TextField(key: const Key('contact-phone'), controller: phone, keyboardType: TextInputType.phone, textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: l.contactPhone)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
          FilledButton(key: const Key('contact-save'), onPressed: () => Navigator.pop(ctx, true), child: Text(l.contactSave)),
        ],
      ),
    );
    if (ok != true) return;
    await _act(() async {
      await ref.read(donationRepositoryProvider).setContact(widget.id, name: name.text, phone: normalizeDigits(phone.text));
      return l.contactSaved;
    });
  }

  Future<void> _report() async {
    final l = AppLocalizations.of(context);
    var type = ProblemType.noShow;
    final text = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setInner) => AlertDialog(
          title: Text(l.reportProblem),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.reportType),
              Wrap(spacing: 8, runSpacing: 4, children: [
                for (final p in ProblemType.values)
                  ChoiceChip(
                    key: Key('problem-${p.api}'),
                    label: Text(l.problemName(p)),
                    selected: type == p,
                    onSelected: (_) => setInner(() => type = p),
                  ),
              ]),
              TextField(key: const Key('report-description'), controller: text, maxLength: 1000, maxLines: 4, minLines: 2,
                  decoration: InputDecoration(labelText: l.reportDescription)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
            FilledButton(key: const Key('report-send'), onPressed: () => Navigator.pop(ctx, true), child: Text(l.reportSend)),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await _act(() async {
      await ref.read(donationRepositoryProvider).report(widget.id, type, text.text, clientRequestId: newClientRequestId());
      return l.reportReceived;
    });
  }

  Widget _values(BuildContext context, ArrangementValues v, String lang, {Key? key}) {
    final l = AppLocalizations.of(context);
    return Column(key: key, crossAxisAlignment: CrossAxisAlignment.start, children: [
      InfoRow(label: l.arrangementMethod, value: l.methodName(v.method)),
      InfoRow(label: l.arrangementDate, value: '${formatLongDate(v.date, lang)} · ${v.startTime}'),
      InfoRow(label: l.arrangementLocation, value: v.location),
      if (v.notes != null) InfoRow(label: l.arrangementNotes, value: v.notes),
    ]);
  }

  Widget _arrangementCard(BuildContext context, Donation d, String lang) {
    final l = AppLocalizations.of(context);
    final a = d.arrangement;
    final title = Theme.of(context).textTheme.titleMedium;
    return Card(
      key: const Key('arrangement-card'),
      child: Padding(
        padding: const EdgeInsetsDirectional.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l.arrangementTitle, style: title),
          const SizedBox(height: 8),
          if (a == null)
            Text(l.arrangementNone, key: const Key('arrangement-none'))
          else ...[
            if (a.status == ArrangementStatus.agreed) ...[
              Text(l.arrangementAgreed, key: const Key('arrangement-agreed'), style: TextStyle(color: Theme.of(context).colorScheme.primary)),
              if (a.agreed != null) _values(context, a.agreed!, lang),
            ] else if (a.status == ArrangementStatus.proposed) ...[
              Text(a.proposedBy == d.mySide ? l.arrangementProposedByMe : l.arrangementProposedByOther, key: const Key('arrangement-proposed')),
              if (a.proposal != null) _values(context, a.proposal!, lang, key: const Key('arrangement-proposal')),
              if (a.agreed != null) ...[const Divider(), Text(l.arrangementLastAgreed), _values(context, a.agreed!, lang)],
            ] else ...[
              Text(l.arrangementRejected, key: const Key('arrangement-rejected')),
              if (a.agreed != null) ...[Text(l.arrangementLastAgreed), _values(context, a.agreed!, lang)],
            ],
          ],
          if (!widget.admin) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (d.can(DonationAction.accept) && a != null)
                BusyButton(key: const Key('arr-accept'), label: l.arrangementAccept, busy: _busy, onPressed: () => _accept(a), icon: Icons.check),
              if (d.can(DonationAction.reject) && a != null)
                BusyButton(key: const Key('arr-reject'), label: l.arrangementReject, busy: _busy, onPressed: () => _reject(a), outlined: true),
              if (d.can(DonationAction.propose))
                OutlinedButton.icon(
                  key: const Key('arr-propose'),
                  onPressed: _busy ? null : _propose,
                  icon: const Icon(Icons.edit_calendar_outlined),
                  label: Text(a == null
                      ? l.arrangementPropose
                      : (a.status == ArrangementStatus.agreed ? l.arrangementChange : l.arrangementCounter)),
                ),
            ]),
          ],
        ]),
      ),
    );
  }

  Widget _contacts(BuildContext context, Donation d) {
    final l = AppLocalizations.of(context);
    final mine = d.mySide;
    Widget row(String label, HandoffContact? c, Key key) => ListTile(
      key: key,
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: Text(c == null ? l.contactNone : '${c.name} · ${c.phone}', textDirection: c == null ? null : TextDirection.ltr),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(l.contactsTitle, style: Theme.of(context).textTheme.titleMedium),
      if (mine == null) ...[
        row(d.donor.name, d.contactOf(MatchSide.donor), const Key('contact-DONOR')),
        row(d.receiver.name, d.contactOf(MatchSide.receiver), const Key('contact-RECEIVER')),
      ] else ...[
        row(l.myContact, d.contactOf(mine), const Key('contact-mine')),
        row(l.otherContact, d.contactOf(mine == MatchSide.donor ? MatchSide.receiver : MatchSide.donor), const Key('contact-other')),
        if (d.can(DonationAction.editContact))
          TextButton.icon(key: const Key('contact-edit'), onPressed: _busy ? null : () => _editContact(d.contactOf(mine)),
              icon: const Icon(Icons.edit_outlined), label: Text(l.contactEdit)),
      ],
    ]);
  }

  Widget _conversation(BuildContext context, Donation d) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final scheme = Theme.of(context).colorScheme;
    if (!d.canRead) return Text(l.conversationNoAccess, key: const Key('conversation-no-access'));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(l.conversationTitle, style: Theme.of(context).textTheme.titleMedium),
      if (_messages.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(l.conversationEmpty)),
      for (final m in _messages)
        Align(
          key: Key('msg-${m.id}'),
          alignment: m.mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsetsDirectional.all(10),
            constraints: const BoxConstraints(maxWidth: 300),
            decoration: BoxDecoration(
              color: m.mine ? scheme.primaryContainer : (m.fromAdmin ? scheme.tertiaryContainer : scheme.surfaceContainerHighest),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.fromAdmin ? l.administrator : m.senderName, style: Theme.of(context).textTheme.labelSmall),
              Text(m.body),
              Text('${formatShortDate(m.at.toLocal(), lang)} ${formatTime(m.at.toLocal())}', style: Theme.of(context).textTheme.labelSmall),
            ]),
          ),
        ),
      const SizedBox(height: 8),
      if (d.canPost)
        Row(children: [
          Expanded(
            child: TextField(key: const Key('message-input'), controller: _message, maxLength: 1000, minLines: 1, maxLines: 4,
                decoration: InputDecoration(hintText: l.messageHint, counterText: '')),
          ),
          IconButton(key: const Key('message-send'), tooltip: l.messageSend, onPressed: _busy ? null : _send, icon: const Icon(Icons.send)),
        ])
      else
        Text(l.conversationClosed, key: const Key('conversation-closed')),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final d = _d;
    final title = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: Text(d?.offer.itemName ?? l.donationTitle, key: const Key('donation-title'))),
      body: SafeArea(
        child: StateView(
          loading: _loading && d == null,
          error: d == null ? _error : null,
          onRetry: _load,
          child: d == null
              ? const SizedBox.shrink()
              : RefreshIndicator(
                  onRefresh: _load,
                  child: FormScroll(children: [
                    Text(l.donationWith(d.mySide == null ? '${d.donor.name} · ${d.receiver.name}' : d.counterparty.name)),
                    // Module 2.13: the other organization's profile with its rating and reviews.
                    if (d.mySide != null)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(key: const Key('donation-counterparty-profile'), onPressed: () => context.push('/organizations/${d.counterparty.id}'),
                            icon: const Icon(Icons.storefront_outlined), label: Text(l.viewProfile)),
                      ),
                    InfoRow(label: l.offerQuantity, value: '${formatQuantity(d.offer.quantity, lang)} ${l.offerUnitName(d.offer.unit)}'),
                    Text(l.offerStatusName(d.offerStatus), key: const Key('donation-offer-status')),
                    if (d.pickup != null || d.requestLocation != null) ...[
                      const SizedBox(height: 8),
                      Text(l.donationLocations, style: title),
                      if (d.pickup != null) InfoRow(key: const Key('pickup-location'), label: l.pickupLocation, value: d.pickup!.address),
                      if (d.requestLocation != null) InfoRow(label: l.charityLocation, value: d.requestLocation!.address),
                    ],
                    const SizedBox(height: 8),
                    DonationStatusBanner(donation: d),
                    if (widget.admin) AdminDonationActions(donation: d, onChanged: _load),
                    const SizedBox(height: 12),
                    _arrangementCard(context, d, lang),
                    const SizedBox(height: 12),
                    ConfirmationCard(donation: d, onChanged: _load),
                    const SizedBox(height: 12),
                    _contacts(context, d),
                    // Module 2.13: after completion each side reviews the other once (FR-ORR-01…04).
                    if (d.can(DonationAction.review))
                      FilledButton.icon(key: const Key('donation-review'), onPressed: _busy ? null : _review,
                          icon: const Icon(Icons.star_outline), label: Text(l.reviewAction)),
                    if (d.myOpenReport != null) Text(l.reportOpen, key: const Key('report-open')),
                    if (d.can(DonationAction.report))
                      TextButton.icon(key: const Key('report-problem'), onPressed: _busy ? null : _report,
                          icon: const Icon(Icons.report_outlined), label: Text(l.reportProblem)),
                    const SizedBox(height: 12),
                    _conversation(context, d),
                    const SizedBox(height: 16),
                    // Module 2.9: the merged timeline on its own screen (FR-DHT-03).
                    OutlinedButton.icon(
                      key: const Key('donation-timeline'),
                      onPressed: () => context.push(widget.admin ? '/admin/donations/${d.id}/timeline' : '/donations/${d.id}/timeline'),
                      icon: const Icon(Icons.timeline),
                      label: Text(l.timelineOpen),
                    ),
                  ]),
                ),
        ),
      ),
    );
  }
}
