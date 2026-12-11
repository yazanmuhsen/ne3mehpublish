import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../dcc/data/models.dart';
import '../../dcc/providers/dcc_providers.dart';

/// H2 — A donation's timeline (FR-DHT-03): match, offer and arrangement logs, confirmations and the
/// outcome, newest first.
class TimelineScreen extends ConsumerStatefulWidget {
  const TimelineScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends ConsumerState<TimelineScreen> {
  Donation? _d;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final d = await ref.read(donationRepositoryProvider).get(widget.id);
      if (mounted) setState(() => _d = d);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    }
  }

  (IconData, String) _source(AppLocalizations l, String s) => switch (s) {
    'MATCH' => (Icons.handshake_outlined, l.timelineSourceMatch),
    'OFFER' => (Icons.inventory_2_outlined, l.timelineSourceOffer),
    'ARRANGEMENT' => (Icons.edit_calendar_outlined, l.timelineSourceArrangement),
    'CONFIRMATION' => (Icons.fact_check_outlined, l.timelineSourceConfirmation),
    _ => (Icons.flag_outlined, l.timelineSourceOutcome),
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final d = _d;
    return Scaffold(
      appBar: AppBar(title: Text(d == null ? l.timelineTitle : '${l.timelineTitle} · ${d.offer.itemName}', key: const Key('timeline-title'))),
      body: SafeArea(
        child: StateView(
          loading: d == null && _error == null,
          error: d == null ? _error : null,
          onRetry: _load,
          empty: d != null && d.timeline.isEmpty,
          emptyText: l.timelineEmpty,
          child: d == null
              ? const SizedBox.shrink()
              : ListView.separated(
                  itemCount: d.timeline.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final t = d.timeline[i];
                    final (icon, source) = _source(l, t.source);
                    return ListTile(
                      key: Key('tl-$i'),
                      leading: Icon(icon, semanticLabel: source),
                      title: Text('${t.event} · $source'),
                      subtitle: Text([
                        t.actorName,
                        '${formatShortDate(t.at.toLocal(), lang)} ${formatTime(t.at.toLocal())}',
                        if (t.detail != null) t.detail!,
                      ].join(' · ')),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
