import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../dcm/data/models.dart';
import '../../dcm/widgets/offer_labels.dart';
import '../data/models.dart';
import '../providers/cnm_providers.dart';
import '../widgets/request_labels.dart';

/// R5 — Status and edit history of a request (PFR-CNM-01, GR-10), newest first.
class RequestHistoryScreen extends ConsumerStatefulWidget {
  const RequestHistoryScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<RequestHistoryScreen> createState() => _RequestHistoryScreenState();
}

class _RequestHistoryScreenState extends ConsumerState<RequestHistoryScreen> {
  OfferHistory? _history;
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
      final h = await ref.read(requestRepositoryProvider).history(widget.id);
      if (mounted) setState(() => _history = h);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _value(AppLocalizations l, String field, String? v) {
    if (v == null || v.isEmpty) return l.historyEmptyValue;
    return switch (field) {
      'category' => l.offerCategoryName(OfferCategory.parse(v)),
      'unit' => l.offerUnitName(OfferUnit.parse(v)),
      'urgency' => l.urgencyName(Urgency.parse(v)),
      _ => v,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final h = _history;
    String when(DateTime t) => '${formatShortDate(t.toLocal(), lang)} · ${formatTime(t.toLocal())}';
    return Scaffold(
      appBar: AppBar(title: Text(l.offerHistory, key: const Key('rhistory-title'))),
      body: SafeArea(
        child: StateView(
          loading: _loading && h == null,
          error: h == null ? _error : null,
          onRetry: _load,
          child: h == null
              ? const SizedBox.shrink()
              : FormScroll(children: [
                  Text(l.offerStatusHistory, style: theme.textTheme.titleMedium),
                  for (final s in h.statusHistory)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.flag_outlined),
                      title: Text(l.requestStatusName(RequestStatus.parse(s.toStatus))),
                      subtitle: Text([s.actorName, when(s.at), if (s.reason != null) s.reason!].join(' · ')),
                    ),
                  const SizedBox(height: 16),
                  Text(l.offerEditHistory, style: theme.textTheme.titleMedium),
                  if (h.editHistory.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(l.offerNoEdits)),
                  for (final e in h.editHistory)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.edit_note),
                      title: Text('${e.actorName} · ${when(e.at)}'),
                      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        for (final c in e.changes)
                          Text(l.historyChange(l.requestFieldName(c.field), _value(l, c.field, c.oldValue), _value(l, c.field, c.newValue)),
                              key: Key('rchange-${c.field}')),
                      ]),
                    ),
                ]),
        ),
      ),
    );
  }
}
