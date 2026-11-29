import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../data/models.dart';
import '../providers/aidm_providers.dart';
import '../widgets/match_labels.dart';
import '../widgets/paged_list.dart';

/// M1 — Inbox (PFR-AIDM-02, C9): Needs my response (default, soonest closing first), Waiting,
/// Confirmed, Closed.
class InboxScreen extends ConsumerStatefulWidget {
  const InboxScreen({super.key});

  @override
  ConsumerState<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends ConsumerState<InboxScreen> {
  InboxFilter _filter = InboxFilter.needsResponse;

  String _name(AppLocalizations l, InboxFilter f) => switch (f) {
    InboxFilter.needsResponse => l.inboxNeedsResponse,
    InboxFilter.waiting => l.inboxWaiting,
    InboxFilter.confirmed => l.inboxConfirmed,
    InboxFilter.closed => l.inboxClosed,
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.matchesTitle, key: const Key('inbox-title'))),
      body: SafeArea(
        child: Column(children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(children: [
              for (final f in InboxFilter.values)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    key: Key('ifilter-${f.api}'),
                    label: Text(_name(l, f)),
                    selected: _filter == f,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
                ),
            ]),
          ),
          Expanded(
            child: PagedList<MatchSummary>(
              loadKey: _filter,
              load: (ref, page) => ref.read(matchRepositoryProvider).inbox(filter: _filter, page: page),
              emptyText: _filter == InboxFilter.needsResponse ? l.inboxEmptyNeeds : l.inboxEmpty,
              itemBuilder: (context, m, reload) => MatchTile(
                match: m,
                onTap: () async {
                  await context.push('/matches/${m.id}');
                  await reload();
                },
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// M2 — Ranked proposals of one own offer or request (FR-AIDM-03 ranking).
class RankedMatchesScreen extends ConsumerWidget {
  const RankedMatchesScreen({super.key, this.offerId, this.requestId}) : assert((offerId == null) != (requestId == null));

  final String? offerId;
  final String? requestId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(offerId != null ? l.rankedTitleOffer : l.rankedTitleRequest, key: const Key('ranked-title'))),
      body: SafeArea(
        child: PagedList<MatchSummary>(
          load: (ref, page) => offerId != null
              ? ref.read(matchRepositoryProvider).forOffer(offerId!, page: page)
              : ref.read(matchRepositoryProvider).forRequest(requestId!, page: page),
          emptyText: l.rankedEmpty,
          itemBuilder: (context, m, reload) => MatchTile(
            match: m,
            onTap: () async {
              await context.push('/matches/${m.id}');
              await reload();
            },
          ),
        ),
      ),
    );
  }
}

/// M6 — Administrators: every proposal and match (PFR-AIDM-05), filtered by status; read only.
class AdminMatchesScreen extends ConsumerStatefulWidget {
  const AdminMatchesScreen({super.key, this.offerId, this.requestId, this.accountId});

  final String? offerId;
  final String? requestId;
  final String? accountId;

  @override
  ConsumerState<AdminMatchesScreen> createState() => _AdminMatchesScreenState();
}

class _AdminMatchesScreenState extends ConsumerState<AdminMatchesScreen> {
  MatchStatus? _status;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.adminMatchesTitle, key: const Key('admin-matches-title'))),
      body: SafeArea(
        child: Column(children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(children: [
              for (final s in [null, ...MatchStatus.values])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    key: Key('afilter-${s?.api ?? 'ALL'}'),
                    label: Text(s == null ? l.filterAll : l.matchStatusName(s)),
                    selected: _status == s,
                    onSelected: (_) => setState(() => _status = s),
                  ),
                ),
            ]),
          ),
          Expanded(
            child: PagedList<MatchSummary>(
              loadKey: _status,
              load: (ref, page) => ref.read(matchRepositoryProvider).adminList(
                status: _status, offerId: widget.offerId, requestId: widget.requestId, accountId: widget.accountId, page: page,
              ),
              emptyText: l.adminMatchesEmpty,
              itemBuilder: (context, m, reload) => MatchTile(match: m, onTap: () => context.push('/admin/matches/${m.id}')),
            ),
          ),
        ]),
      ),
    );
  }
}
