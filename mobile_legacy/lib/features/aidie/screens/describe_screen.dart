import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../dcm/providers/dcm_providers.dart' show newClientRequestId;
import '../providers/aidie_providers.dart';
import '../widgets/aidie_labels.dart';

/// A1 — Describe a donation in free text (FR-AIDIE-01). 1–1000 characters, Arabic/English/mixed.
class DescribeScreen extends ConsumerStatefulWidget {
  const DescribeScreen({super.key});

  @override
  ConsumerState<DescribeScreen> createState() => _DescribeScreenState();
}

class _DescribeScreenState extends ConsumerState<DescribeScreen> {
  final _kit = FormKit();
  final _text = TextEditingController();
  final _crid = newClientRequestId(); // a retried send returns the same extraction (GR-08)
  bool _busy = false;
  String? _fieldError;
  String? _error;

  @override
  void dispose() {
    _kit.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l = AppLocalizations.of(context);
    final text = _text.text;
    final code = text.trim().isEmpty ? 'DESCRIPTION_REQUIRED' : (text.length > 1000 ? 'DESCRIPTION_TOO_LONG' : null);
    setState(() {
      _fieldError = code == null ? null : l.descriptionMessage(code);
      _error = null;
    });
    if (code != null) return;
    setState(() => _busy = true);
    try {
      final e = await ref.read(extractionRepositoryProvider).submit(text, clientRequestId: _crid);
      if (!mounted) return;
      context.pushReplacement('/extractions/${e.id}');
    } on ApiException catch (e) {
      if (!mounted) return;
      final field = e.fields.where((f) => f.field == 'description').firstOrNull;
      setState(() => field != null ? _fieldError = l.descriptionMessage(field.code) : _error = apiErrorMessage(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return UnsavedGuard(
      dirty: _text.text.isNotEmpty && !_busy,
      child: Scaffold(
        appBar: AppBar(title: Text(l.describeTitle, key: const Key('describe-title'))),
        body: SafeArea(
          child: FormScroll(children: [
            Text(l.describeHint, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 12),
            if (_error != null) ...[ErrorBanner(message: _error!), const SizedBox(height: 12)],
            AppTextField(
              entry: _kit.field('description'),
              controller: _text,
              label: l.describeLabel,
              maxLength: 1000,
              maxLines: 8,
              serverError: _fieldError,
            ),
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.privacy_tip_outlined, size: 18, color: theme.colorScheme.outline),
              const SizedBox(width: 8),
              Expanded(child: Text(l.describePrivacy, style: theme.textTheme.bodySmall)),
            ]),
            const SizedBox(height: 24),
            BusyButton(key: const Key('describe-send'), label: l.describeSend, busy: _busy, onPressed: _send),
            const SizedBox(height: 8),
            TextButton(
              key: const Key('describe-manual'),
              onPressed: _busy ? null : () => context.pushReplacement('/offers/new'),
              child: Text(l.describeManual),
            ),
          ]),
        ),
      ),
    );
  }
}
