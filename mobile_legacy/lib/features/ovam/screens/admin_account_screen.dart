import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/validation.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/data/models.dart';
import '../data/models.dart';
import '../providers/ovam_providers.dart';
import '../widgets/admin_dialogs.dart';
import '../widgets/labels.dart';
import '../../oqst/screens/oqst_screens.dart' show AccountTagsSection;

/// S9 — Admin: account detail with document viewer, status history and actions by status.
/// FR-OVAM-02.1/02.2/02.6/02.7, 06.1–06.6, AC-OVAM-07..11, 24, 26, 30, 39, 47.
class AdminAccountScreen extends ConsumerStatefulWidget {
  const AdminAccountScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<AdminAccountScreen> createState() => _AdminAccountScreenState();
}

class _AdminAccountScreenState extends ConsumerState<AdminAccountScreen> {
  AdminAccountDetail? _detail;
  ApiException? _error;
  bool _loading = true;
  bool _acting = false;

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
      final d = await ref.read(ovamRepositoryProvider).adminAccount(widget.id);
      if (mounted) setState(() => _detail = d);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _run(AdminAction action, {String? reason}) async {
    await ref.read(ovamRepositoryProvider).adminAccountAction(widget.id, action, reason: reason);
  }

  /// After a successful action: toast, refresh. On 409: "already {status} by someone else" + Refresh.
  Future<void> _handle(Future<bool> Function() act) async {
    final l = AppLocalizations.of(context);
    try {
      if (!await act()) return;
      if (mounted) showToast(context, l.actionDone);
      await _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'INVALID_STATUS') {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            key: const Key('conflict-dialog'),
            content: Text(l.alreadyChangedBy(e.currentStatus == null ? '' : l.statusApi(e.currentStatus!))),
            actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(l.checkAgain))],
          ),
        );
        await _load();
      } else {
        showToast(context, apiErrorMessage(l, e));
      }
    }
  }

  Future<void> _confirmAction(AdminAction action, String message, String label, {bool optionalReason = false}) async {
    final reason = TextEditingController();
    await _handle(() async {
      final ok = await confirmDialog(
        context,
        message: message,
        action: label,
        extra: optionalReason
            ? TextField(key: const Key('optional-reason'), controller: reason, maxLines: 3, decoration: InputDecoration(labelText: AppLocalizations.of(context).reasonOptionalLabel))
            : null,
      );
      if (!ok) return false;
      if (optionalReason && Validators.optionalReason(reason.text) != null) return false;
      setState(() => _acting = true);
      try {
        await _run(action, reason: reason.text.trim().isEmpty ? null : reason.text.trim());
      } finally {
        if (mounted) setState(() => _acting = false);
      }
      return true;
    });
    reason.dispose();
  }

  Future<void> _reasonAction(AdminAction action, String title, {String? warning}) =>
      _handle(() => showReasonDialog(context, title: title, warning: warning, onConfirm: (r) => _run(action, reason: r)));

  List<Widget> _actions(AppLocalizations l, Account a) {
    Widget btn(String key, String label, VoidCallback onTap, {bool danger = false}) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: danger
              ? OutlinedButton(key: Key(key), onPressed: _acting ? null : onTap, child: Text(label))
              : FilledButton(key: Key(key), onPressed: _acting ? null : onTap, child: Text(label)),
        );
    return switch (a.status) {
      AccountStatus.pending => [
          btn('action-approve', l.approve, () => _confirmAction(AdminAction.approve, l.approveConfirm(a.name), l.approve)),
          btn('action-reject', l.reject, () => _reasonAction(AdminAction.reject, l.rejectRegistrationTitle), danger: true),
        ],
      AccountStatus.approved => [
          btn('action-suspend', l.suspend, () => _reasonAction(AdminAction.suspend, l.suspendAccountTitle, warning: l.suspendWarning), danger: true),
          btn('action-deactivate', l.deactivate, () => _reasonAction(AdminAction.deactivate, l.deactivateAccountTitle, warning: l.deactivateWarning), danger: true),
        ],
      AccountStatus.suspended => [
          btn('action-reactivate', l.reactivate,
              () => _confirmAction(AdminAction.reactivate, l.reactivateConfirm(a.name), l.reactivate, optionalReason: true)),
          btn('action-deactivate', l.deactivate, () => _reasonAction(AdminAction.deactivate, l.deactivateAccountTitle, warning: l.deactivateWarning), danger: true),
        ],
      AccountStatus.rejected || AccountStatus.deactivated => const [],
    };
  }

  Widget _section(ThemeData theme, String title, List<Widget> children) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: theme.textTheme.titleMedium),
          const Divider(),
          ...children,
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;

    if (_error?.code == 'NOT_FOUND') {
      return Scaffold(appBar: AppBar(), body: Center(child: Text(l.errorNotFound, key: const Key('account-not-available'))));
    }
    final d = _detail;
    final a = d?.account;
    return Scaffold(
      appBar: AppBar(title: Text(a?.name ?? '')),
      body: SafeArea(
        child: StateView(
          loading: _loading && d == null,
          error: _error == null ? null : apiErrorMessage(l, _error!),
          onRetry: _load,
          child: d == null || a == null
              ? const SizedBox.shrink()
              : RefreshIndicator(
                  onRefresh: _load,
                  child: FormScroll(padding: const EdgeInsets.all(16), children: [
                    _section(theme, l.sectionSummary, [
                      Text(a.name, style: theme.textTheme.titleLarge),
                      if (a.category != null) Text(l.category(a.category!)),
                      if (a.orgType != null) Text(l.typeAndKind(a.orgType!, a.kind)),
                      Align(alignment: AlignmentDirectional.centerStart, child: Chip(key: const Key('account-status'), label: Text(l.status(a.status)))),
                      if (a.createdAt != null) Text(l.createdOn(formatLongDate(a.createdAt!.toLocal(), lang))),
                    ]),
                    if (a.pendingChangeRequest != null)
                      Card(
                        color: theme.colorScheme.secondaryContainer,
                        child: ListTile(
                          title: Text(l.pendingChangeBanner),
                          trailing: const Icon(Icons.arrow_forward),
                          onTap: () => context.push('/admin/change-requests/${a.pendingChangeRequest!.id}'),
                        ),
                      ),
                    _section(theme, l.sectionContact, [
                      InfoRow(label: l.contactPersonLabel, value: a.contactPersonName),
                      InfoRow(label: l.phoneLabel, value: a.phone, ltr: true),
                      InfoRow(label: l.emailLabel, value: a.email, ltr: true),
                    ]),
                    _section(theme, l.sectionAddress, [
                      InfoRow(label: l.addressLabel, value: a.addressText),
                      if (a.hasLocation) InfoRow(label: l.locationLabel, value: '${a.latitude}, ${a.longitude}', ltr: true),
                    ]),
                    if (a.category?.needsRegistration ?? false)
                      _section(theme, l.sectionRegistration, [
                        InfoRow(label: l.registrationNumberLabel, value: a.registrationNumber, ltr: true),
                        const SizedBox(height: 8),
                        d.documentAvailable
                            ? ViewDocumentButton(load: () => ref.read(ovamRepositoryProvider).adminAccountDocument(a.id))
                            : Text(l.noDocument),
                      ]),
                    if (a.category?.isIndependent ?? false)
                      _section(theme, l.sectionParticipants, [Text(a.participantCount == null ? '—' : formatNumber(a.participantCount!, lang))]),
                    // Module 2.15: tags shown, revoke and re-enable (FR-OQST-06).
                    if (a.orgType != null)
                      _section(theme, l.tagsTitle, [
                        AccountTagsSection(accountId: a.id, orgType: a.orgType!.api, activeTags: d.activeTags, onChanged: _load),
                      ]),
                    _section(theme, l.sectionHistory, [
                      for (final h in d.history)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(l.historyBy(l.event(h.event), h.actorType == 'SYSTEM' ? l.actorSystem : h.actorName)),
                          subtitle: Text([if (h.reason != null) h.reason!, formatShortDate(h.at.toLocal(), lang)].join('\n')),
                        ),
                    ]),
                    const SizedBox(height: 16),
                    ..._actions(l, a),
                  ]),
                ),
        ),
      ),
    );
  }
}
