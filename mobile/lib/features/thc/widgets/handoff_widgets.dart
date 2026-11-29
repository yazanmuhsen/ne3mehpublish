import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/digits.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../aidm/data/models.dart' show MatchSide;
import '../../dcc/data/models.dart';
import '../../dcm/screens/my_offers_screen.dart' show formatQuantity;
import '../../dcm/widgets/offer_labels.dart';
import '../providers/thc_providers.dart';

extension ThcLabels on AppLocalizations {
  String answerName(ConfirmationAnswer a) => switch (a) {
    ConfirmationAnswer.handedOver => handoffHandedOver,
    ConfirmationAnswer.received => handoffReceived,
    ConfirmationAnswer.didNotHappen => handoffDidNotHappen,
  };

  String outcomeName(String o) => switch (o) {
    'COMPLETED' => outcomeCompleted,
    'FAILED_COLLECTION' => outcomeFailed,
    _ => outcomeCancelled,
  };

  String routeName(String r) => switch (r) {
    'CONFIRMATION_TIMEOUT' => routeConfirmationTimeout,
    'DID_NOT_HAPPEN' => routeDidNotHappen,
    'CONFLICT' => routeConflict,
    'NO_CONFIRMATION_AFTER_AGREED_TIME' => routeNoConfirmation,
    'NO_ARRANGEMENT' => routeNoArrangement,
    _ => routeAdminReport,
  };
}

/// Under Review banner (FR-THC-06) and the outcome line (FR-THC-05).
class DonationStatusBanner extends StatelessWidget {
  const DonationStatusBanner({super.key, required this.donation});

  final Donation donation;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final s = Theme.of(context).colorScheme;
    final u = donation.underReview;
    final o = donation.outcome;
    if (u == null && o == null) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (u != null)
        Container(
          key: const Key('under-review-banner'),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsetsDirectional.all(12),
          decoration: BoxDecoration(color: s.tertiaryContainer, borderRadius: BorderRadius.circular(8)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l.underReviewBanner, style: TextStyle(color: s.onTertiaryContainer, fontWeight: FontWeight.w600)),
            Text(l.routeName(u.route), style: TextStyle(color: s.onTertiaryContainer)),
            Text(l.underReviewSince(formatShortDate(u.since.toLocal(), lang), '${u.ageHours}'), style: TextStyle(color: s.onTertiaryContainer)),
            if (u.deadline != null)
              Text(l.underReviewDeadline(formatShortDate(u.deadline!.toLocal(), lang)), style: TextStyle(color: s.onTertiaryContainer)),
            if (donation.mySide != null) Text(l.underReviewNote, style: TextStyle(color: s.onTertiaryContainer)),
          ]),
        ),
      if (o != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(l.outcomeLine(l.outcomeName(o.outcome)) + (o.reason == null ? '' : ' · ${o.reason}'), key: Key('outcome-${o.outcome}')),
        ),
    ]);
  }
}

/// FR-THC-04: my confirmation and theirs; Handed over / Received / Did not happen, once.
class ConfirmationCard extends ConsumerStatefulWidget {
  const ConfirmationCard({super.key, required this.donation, required this.onChanged});

  final Donation donation;
  final Future<void> Function() onChanged;

  @override
  ConsumerState<ConfirmationCard> createState() => _ConfirmationCardState();
}

class _ConfirmationCardState extends ConsumerState<ConfirmationCard> {
  bool _busy = false;

  Future<void> _send(ConfirmationAnswer answer, {String? qty, String? note, String? reason}) async {
    final l = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(thcRepositoryProvider).confirm(widget.donation.id, answer, receivedQuantity: qty, note: note, reason: reason);
      if (mounted) showToast(context, l.handoffDone);
    } on ApiException catch (e) {
      if (!mounted) return;
      final f = e.fields.firstOrNull;
      showToast(context, switch ((f?.field, f?.code)) {
        ('note', 'FIELD_REQUIRED') => l.fieldNoteRequiredDiffers,
        ('received_quantity', 'VALUE_OUT_OF_RANGE') => l.fieldReceivedRange,
        _ => f == null ? apiErrorMessage(l, e) : fieldMessage(l, f.code),
      });
    } finally {
      if (mounted) setState(() => _busy = false);
      await widget.onChanged();
    }
  }

  Future<void> _handedOver() async {
    final l = AppLocalizations.of(context);
    if (await confirmDialog(context, message: l.handoffConfirmHandedOver, action: l.handoffHandedOver)) {
      await _send(ConfirmationAnswer.handedOver);
    }
  }

  Future<void> _received() async {
    final l = AppLocalizations.of(context);
    final d = widget.donation;
    final qty = TextEditingController(text: d.offer.quantity);
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.handoffReceived),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(key: const Key('received-qty'), controller: qty, keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textDirection: TextDirection.ltr, decoration: InputDecoration(labelText: l.handoffReceivedLabel(l.offerUnitName(d.offer.unit)))),
          TextField(key: const Key('received-note'), controller: note, maxLength: 500, decoration: InputDecoration(labelText: l.handoffNoteLabel)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
          FilledButton(key: const Key('received-send'), onPressed: () => Navigator.pop(ctx, true), child: Text(l.handoffReceived)),
        ],
      ),
    );
    if (ok == true) await _send(ConfirmationAnswer.received, qty: normalizeDigits(qty.text), note: note.text);
  }

  Future<void> _didNotHappen() async {
    final l = AppLocalizations.of(context);
    final reason = TextEditingController();
    final ok = await confirmDialog(context, message: l.handoffDidNotHappen, action: l.handoffDidNotHappen,
        extra: TextField(key: const Key('dnh-reason'), controller: reason, maxLength: 500, maxLines: 3, minLines: 1,
            decoration: InputDecoration(labelText: l.handoffReasonLabel)));
    if (ok) await _send(ConfirmationAnswer.didNotHappen, reason: reason.text);
  }

  String _describe(AppLocalizations l, HandoffConfirmation c, String lang) {
    final parts = [l.answerName(c.answer)];
    if (c.receivedQuantity != null) parts.add(l.handoffReceivedQty(formatQuantity(c.receivedQuantity!, lang), l.offerUnitName(widget.donation.offer.unit)));
    if (c.note != null) parts.add(c.note!);
    if (c.reason != null) parts.add(c.reason!);
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final d = widget.donation;
    final me = d.mySide;
    if (me == null) return const SizedBox.shrink();
    final mine = d.confirmationOf(me);
    final theirs = d.confirmationOf(me == MatchSide.donor ? MatchSide.receiver : MatchSide.donor);
    final canPositive = d.can(me == MatchSide.donor ? DonationAction.confirmHandedOver : DonationAction.confirmReceived);
    final canNegative = d.can(DonationAction.confirmDidNotHappen);
    return Card(
      key: const Key('handoff-card'),
      child: Padding(
        padding: const EdgeInsetsDirectional.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l.handoffTitle, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          if (mine != null) Text(l.handoffMine(_describe(l, mine, lang)), key: const Key('handoff-mine')),
          Text(theirs == null ? l.handoffTheirsNone : l.handoffTheirs(_describe(l, theirs, lang)), key: const Key('handoff-theirs')),
          if (mine == null && !canPositive && !canNegative && d.view == DonationView.active)
            Padding(padding: const EdgeInsets.only(top: 4), child: Text(l.handoffWaitAgreed, key: const Key('handoff-wait'))),
          if (canPositive || canNegative) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (canPositive)
                BusyButton(
                  key: Key(me == MatchSide.donor ? 'confirm-handed-over' : 'confirm-received'),
                  label: me == MatchSide.donor ? l.handoffHandedOver : l.handoffReceived,
                  busy: _busy,
                  onPressed: me == MatchSide.donor ? _handedOver : _received,
                  icon: Icons.check_circle_outline,
                ),
              if (canNegative)
                BusyButton(key: const Key('confirm-did-not-happen'), label: l.handoffDidNotHappen, busy: _busy, onPressed: _didNotHappen,
                    outlined: true, icon: Icons.cancel_outlined),
            ]),
          ],
        ]),
      ),
    );
  }
}

/// FR-THC-06 administrator actions (reason required); D-24 extend, D-25 move to Under Review.
class AdminDonationActions extends ConsumerStatefulWidget {
  const AdminDonationActions({super.key, required this.donation, required this.onChanged});

  final Donation donation;
  final Future<void> Function() onChanged;

  @override
  ConsumerState<AdminDonationActions> createState() => _AdminDonationActionsState();
}

class _AdminDonationActionsState extends ConsumerState<AdminDonationActions> {
  bool _busy = false;

  Future<void> _run(String label, Future<Donation> Function(String reason) fn) async {
    final l = AppLocalizations.of(context);
    final reason = TextEditingController();
    final ok = await confirmDialog(context, message: label, action: label,
        extra: TextField(key: const Key('admin-reason'), controller: reason, maxLength: 500, maxLines: 3, minLines: 1,
            decoration: InputDecoration(labelText: l.adminReasonLabel)));
    if (!ok) return;
    setState(() => _busy = true);
    try {
      await fn(reason.text);
      if (mounted) showToast(context, l.adminActionDone);
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.fields.isNotEmpty ? fieldMessage(l, e.fields.first.code) : apiErrorMessage(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
      await widget.onChanged();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = widget.donation;
    final repo = ref.read(thcRepositoryProvider);
    final buttons = [
      if (d.can(DonationAction.adminMoveUnderReview))
        BusyButton(key: const Key('admin-under-review'), label: l.adminMoveUnderReview, busy: _busy, outlined: true,
            onPressed: () => _run(l.adminMoveUnderReview, (r) => repo.moveUnderReview(d.id, r))),
      if (d.can(DonationAction.adminExtend))
        BusyButton(key: const Key('admin-extend'), label: l.adminExtend, busy: _busy, outlined: true,
            onPressed: () => _run(l.adminExtend, (r) => repo.extend(d.id, r))),
      if (d.can(DonationAction.adminComplete))
        BusyButton(key: const Key('admin-complete'), label: l.adminComplete, busy: _busy,
            onPressed: () => _run(l.adminComplete, (r) => repo.complete(d.id, r))),
      if (d.can(DonationAction.adminCancel))
        BusyButton(key: const Key('admin-cancel'), label: l.adminCancel, busy: _busy, outlined: true,
            onPressed: () => _run(l.adminCancel, (r) => repo.cancel(d.id, r))),
    ];
    if (buttons.isEmpty) return const SizedBox.shrink();
    return Card(
      key: const Key('admin-actions'),
      child: Padding(
        padding: const EdgeInsetsDirectional.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l.adminActions, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: buttons),
        ]),
      ),
    );
  }
}
