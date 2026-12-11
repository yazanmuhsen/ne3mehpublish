import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../data/models.dart';
import '../providers/ovam_providers.dart';
import '../widgets/admin_dialogs.dart';
import '../widgets/labels.dart';

/// S11 — Admin: change request detail. FR-OVAM-05.4, BR-OVAM-12, AC-OVAM-35/36.
class AdminChangeRequestScreen extends ConsumerStatefulWidget {
  const AdminChangeRequestScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<AdminChangeRequestScreen> createState() => _AdminChangeRequestScreenState();
}

class _AdminChangeRequestScreenState extends ConsumerState<AdminChangeRequestScreen> {
  ChangeRequest? _cr;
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
      final cr = await ref.read(ovamRepositoryProvider).adminChangeRequest(widget.id);
      if (mounted) setState(() => _cr = cr);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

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
            content: Text(l.crAlreadyDecided),
            actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(l.checkAgain))],
          ),
        );
        await _load();
      } else {
        showToast(context, apiErrorMessage(l, e));
      }
    }
  }

  Future<void> _approve() => _handle(() async {
        final l = AppLocalizations.of(context);
        if (!await confirmDialog(context, message: l.applyChangesConfirm, action: l.approve)) return false;
        setState(() => _acting = true);
        try {
          await ref.read(ovamRepositoryProvider).adminDecideChangeRequest(widget.id, approve: true);
        } finally {
          if (mounted) setState(() => _acting = false);
        }
        return true;
      });

  Future<void> _reject() => _handle(() => showReasonDialog(
        context,
        title: AppLocalizations.of(context).rejectChangeTitle,
        onConfirm: (r) => ref.read(ovamRepositoryProvider).adminDecideChangeRequest(widget.id, approve: false, reason: r),
      ));

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final cr = _cr;

    Widget compare(String label, String? current, String? requested) {
      final changed = requested != null && requested != current;
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text('${l.currentLabel}: ${current ?? '—'}'),
            Text(
              '${l.requestedLabel}: ${requested ?? '—'}',
              style: changed ? TextStyle(fontWeight: FontWeight.bold, color: theme.colorScheme.primary) : null,
            ),
          ]),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l.changeRequestTitle)),
      body: SafeArea(
        child: StateView(
          loading: _loading && cr == null,
          error: _error == null ? null : apiErrorMessage(l, _error!),
          onRetry: _load,
          child: cr == null
              ? const SizedBox.shrink()
              : FormScroll(padding: const EdgeInsets.all(16), children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(cr.accountName ?? '', style: theme.textTheme.titleLarge),
                    subtitle: Text(l.createdOn(formatLongDate(cr.createdAt.toLocal(), lang))),
                    trailing: const Icon(Icons.arrow_forward),
                    onTap: () => context.push('/admin/accounts/${cr.accountId}'),
                  ),
                  compare(l.nameLabelOrg, cr.currentName, cr.requestedName),
                  compare(l.registrationNumberLabel, cr.currentRegistrationNumber, cr.requestedRegistrationNumber),
                  const SizedBox(height: 8),
                  if (cr.documentAvailable) ViewDocumentButton(load: () => ref.read(ovamRepositoryProvider).adminChangeRequestDocument(cr.id)),
                  if (cr.status != ChangeRequestStatus.pending) ...[
                    const SizedBox(height: 16),
                    Text(
                      cr.status == ChangeRequestStatus.cancelled ? l.statusCancelled : l.statusApi(cr.status.api),
                      key: const Key('cr-status'),
                      style: theme.textTheme.titleMedium,
                    ),
                    if (cr.reason != null) Text(cr.reason!),
                  ],
                  if (cr.status == ChangeRequestStatus.pending) ...[
                    const SizedBox(height: 24),
                    FilledButton(key: const Key('cr-approve'), onPressed: _acting ? null : _approve, child: Text(l.approve)),
                    const SizedBox(height: 8),
                    OutlinedButton(key: const Key('cr-reject'), onPressed: _acting ? null : _reject, child: Text(l.reject)),
                  ],
                ]),
        ),
      ),
    );
  }
}
