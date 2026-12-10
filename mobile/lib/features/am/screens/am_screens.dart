import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/digits.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../aidm/widgets/paged_list.dart';
import '../../auth/data/models.dart';
import '../../dcm/providers/dcm_providers.dart' show offerNowProvider;
import '../../itr/widgets/impact_widgets.dart' show PeriodBar, lastMonth;
import '../../na/widgets/notification_bell.dart';
import '../../orr/data/models.dart' show ProblemReport, ReportStatus, Review;
import '../../orr/widgets/review_widgets.dart' show ReviewCard, reportStatusName;
import '../../ovam/data/models.dart' show AdminAccountItem;
import '../../ovam/widgets/labels.dart';
import '../data/models.dart';
import '../providers/am_providers.dart';
import '../widgets/admin_menu.dart';

/// A1 — Administrator home (FR-AM-01): counts, Under Review with age, recent actions, organization search, the full menu.
class AdminHomeScreen extends ConsumerStatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  ConsumerState<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends ConsumerState<AdminHomeScreen> {
  AdminDashboard? _d;
  String? _error;
  final _q = TextEditingController();

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final d = await ref.read(adminRepositoryProvider).dashboard();
      if (mounted) setState(() => _d = d);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    }
  }

  Future<void> _go(String path) async {
    await context.push(path);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);
    final d = _d;
    Widget count(String key, String label, int value, String route) => Card(
      child: ListTile(key: Key(key), title: Text(label), trailing: Text(formatNumber(value, lang), style: theme.textTheme.titleLarge),
          onTap: () => _go(route)),
    );
    return Scaffold(
      appBar: AppBar(title: Text(l.amHomeTitle, key: const Key('admin-home-title')), actions: const [NotificationBell(), AdminMenuButton()]),
      body: SafeArea(
        child: StateView(
          loading: d == null && _error == null,
          error: d == null ? _error : null,
          onRetry: _load,
          child: d == null
              ? const SizedBox.shrink()
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsetsDirectional.all(16), children: [
                    TextField(
                      key: const Key('org-search'),
                      controller: _q,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(labelText: l.amSearchOrgs, hintText: l.amSearchHint, prefixIcon: const Icon(Icons.search)),
                      onSubmitted: (v) => _go('/admin/search?q=${Uri.encodeQueryComponent(v.trim())}'),
                    ),
                    const SizedBox(height: 8),
                    count('dash-registrations', l.amPendingRegistrations, d.pendingRegistrations, '/admin'),
                    count('dash-changes', l.amPendingChanges, d.pendingChangeRequests, '/admin'),
                    count('dash-reports', l.amUnresolvedReports, d.unresolvedReports, '/admin/reports'),
                    count('dash-tag-recs', l.amPendingTagRecs, d.pendingTagRecommendations, '/admin/tag-recommendations'),
                    count('dash-active', l.amActiveDonations, d.activeDonations, '/admin/donations'),
                    const SizedBox(height: 12),
                    Text(l.underReviewListTitle, style: theme.textTheme.titleMedium),
                    for (final u in d.underReview)
                      ListTile(
                        key: Key('dash-ur-${u.id}'),
                        title: Text(u.itemName),
                        subtitle: Text(l.underReviewAge('${u.underReviewAgeHours ?? 0}'),
                            style: u.highlight ? TextStyle(color: theme.colorScheme.error, fontWeight: FontWeight.w600) : null),
                        leading: u.highlight ? Icon(Icons.warning_amber, color: theme.colorScheme.error) : const Icon(Icons.gavel_outlined),
                        onTap: () => _go('/admin/donations/${u.id}'),
                      ),
                    const SizedBox(height: 12),
                    Text(l.amRecentActions, style: theme.textTheme.titleMedium),
                    for (final a in d.recentActions) ActionTile(entry: a),
                  ]),
                ),
        ),
      ),
    );
  }
}

class ActionTile extends StatelessWidget {
  const ActionTile({super.key, required this.entry});

  final AdminActionEntry entry;

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    return ListTile(
      key: Key('action-${entry.id}'),
      contentPadding: EdgeInsets.zero,
      title: Text(entry.action, textDirection: TextDirection.ltr),
      subtitle: Text([entry.adminName, '${formatShortDate(entry.createdAt.toLocal(), lang)} ${formatTime(entry.createdAt.toLocal())}',
          if (entry.reason != null) entry.reason!].join(' · ')),
    );
  }
}

/// Organization search (FR-AM-01): name (case-insensitive, Arabic or English), type, category, status → the 2.1 account page.
class OrgSearchScreen extends ConsumerStatefulWidget {
  const OrgSearchScreen({super.key, this.initialQuery = ''});

  final String initialQuery;

  @override
  ConsumerState<OrgSearchScreen> createState() => _OrgSearchScreenState();
}

class _OrgSearchScreenState extends ConsumerState<OrgSearchScreen> {
  late final _q = TextEditingController(text: widget.initialQuery);
  late String _query = widget.initialQuery;
  Category? _category;
  AccountStatus? _status;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.amSearchOrgs, key: const Key('org-search-title'))),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 0),
            child: TextField(key: const Key('org-search-field'), controller: _q, textInputAction: TextInputAction.search,
                decoration: InputDecoration(hintText: l.amSearchHint, prefixIcon: const Icon(Icons.search)),
                onSubmitted: (v) => setState(() => _query = v)),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 4),
            child: Row(children: [
              for (final c in [null, ...Category.values])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(key: Key('search-cat-${c?.api ?? 'ALL'}'), label: Text(c == null ? l.filterAll : l.category(c)),
                      selected: _category == c, onSelected: (_) => setState(() => _category = c)),
                ),
            ]),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 4),
            child: Row(children: [
              for (final s in [null, ...AccountStatus.values])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(key: Key('search-status-${s?.api ?? 'ALL'}'), label: Text(s == null ? l.filterAll : l.status(s)),
                      selected: _status == s, onSelected: (_) => setState(() => _status = s)),
                ),
            ]),
          ),
          Expanded(
            child: PagedList<AdminAccountItem>(
              loadKey: (_query, _category, _status),
              load: (ref, page) => ref.read(adminRepositoryProvider).searchAccounts(q: _query, category: _category, status: _status, page: page),
              emptyText: l.amNoResults,
              itemBuilder: (context, a, _) => ListTile(
                key: Key('org-result-${a.id}'),
                title: Text(a.name),
                subtitle: Text([if (a.category != null) l.category(a.category!), l.status(a.status)].join(' · ')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/admin/accounts/${a.id}'),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

String reportTypeName(AppLocalizations l, String type) => type == 'REVIEW' ? l.amReportTypeReview : l.amReportTypeDonation;

/// A2 — The report queue (FR-AM-02): DONATION and REVIEW reports, filtered by type and status.
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  String? _type;
  ReportStatus? _status;
  int _generation = 0;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return Scaffold(
      appBar: AppBar(title: Text(l.amReportsTitle, key: const Key('reports-title'))),
      body: SafeArea(
        child: Column(children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 8),
            child: Row(children: [
              for (final t in [null, 'DONATION', 'REVIEW'])
                Padding(padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(key: Key('rep-type-${t ?? 'ALL'}'), label: Text(t == null ? l.filterAll : reportTypeName(l, t)),
                        selected: _type == t, onSelected: (_) => setState(() => _type = t))),
              for (final s in [null, ...ReportStatus.values])
                Padding(padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(key: Key('rep-status-${s?.api ?? 'ALL'}'), label: Text(s == null ? l.filterAll : reportStatusName(l, s)),
                        selected: _status == s, onSelected: (_) => setState(() => _status = s))),
            ]),
          ),
          Expanded(
            child: PagedList<ProblemReport>(
              loadKey: (_type, _status, _generation),
              load: (ref, page) => ref.read(adminRepositoryProvider).reports(type: _type, status: _status, page: page),
              emptyText: l.noReviewReports,
              itemBuilder: (context, r, _) => ListTile(
                key: Key('rep-${r.id}'),
                title: Text(r.description, maxLines: 2, overflow: TextOverflow.ellipsis),
                subtitle: Text([reportTypeName(l, r.type), reportStatusName(l, r.status), r.parties.map((p) => p.name).join(' / '),
                    formatShortDate(r.createdAt.toLocal(), lang)].join(' · ')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await context.push('/admin/reports/${r.id}');
                  if (mounted) setState(() => _generation++);
                },
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// A3 — Report detail (FR-AM-02/03): linked donation or review, parties' accounts, notes, investigate, resolve.
class ReportScreen extends ConsumerStatefulWidget {
  const ReportScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen> {
  ProblemReport? _r;
  Review? _review;
  String? _error;
  bool _busy = false;
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final (r, review) = await ref.read(adminRepositoryProvider).report(widget.id);
      if (mounted) {
        setState(() {
          _r = r;
          _review = review;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    }
  }

  Future<void> _act(Future<ProblemReport> Function() action, String done) async {
    final l = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final r = await action();
      if (!mounted) return;
      setState(() => _r = r);
      showToast(context, done);
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.fields.isNotEmpty ? l.fieldRequired : apiErrorMessage(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resolve() async {
    final l = AppLocalizations.of(context);
    final text = TextEditingController();
    final ok = await confirmDialog(context, message: l.amResolve, action: l.amResolve,
        extra: TextField(key: const Key('resolution-text'), controller: text, maxLength: 1000, minLines: 2, maxLines: 5,
            decoration: InputDecoration(labelText: l.amResolutionText)));
    if (ok) await _act(() => ref.read(adminRepositoryProvider).resolve(widget.id, text.text), l.amResolved);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);
    final r = _r;
    final open = r != null && r.status != ReportStatus.resolved;
    return Scaffold(
      appBar: AppBar(title: Text(l.amReportDetail, key: const Key('report-title'))),
      body: SafeArea(
        child: StateView(
          loading: r == null && _error == null,
          error: r == null ? _error : null,
          onRetry: _load,
          child: r == null
              ? const SizedBox.shrink()
              : FormScroll(children: [
                  Text('${reportTypeName(l, r.type)} · ${reportStatusName(l, r.status)}', key: const Key('report-status'), style: theme.textTheme.titleMedium),
                  Text('${l.reportedBy(r.reporter.name)} · ${formatLongDate(r.createdAt.toLocal(), lang)}'),
                  const SizedBox(height: 4),
                  Text(r.description, style: theme.textTheme.bodyLarge),
                  if (r.resolutionText != null) Text(l.resolutionLabel(r.resolutionText!), key: const Key('report-resolution')),
                  const SizedBox(height: 12),
                  Text(l.amParties, style: theme.textTheme.titleSmall),
                  for (final p in r.parties)
                    ListTile(key: Key('party-${p.id}'), contentPadding: EdgeInsets.zero, title: Text(p.name), trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/admin/accounts/${p.id}')),
                  if (r.donationId != null)
                    OutlinedButton.icon(key: const Key('report-open-donation'), onPressed: () => context.push('/admin/donations/${r.donationId}'),
                        icon: const Icon(Icons.local_shipping_outlined), label: Text(l.amOpenDonation)),
                  if (_review != null) ...[
                    ReviewCard(review: _review!, showReviewee: true),
                    if (open)
                      OutlinedButton.icon(key: const Key('report-moderate'), onPressed: () => context.push('/admin/review-reports/${r.id}'),
                          icon: const Icon(Icons.rate_review_outlined), label: Text(l.amModerateReview)),
                  ],
                  const SizedBox(height: 12),
                  Text(l.amNotes, style: theme.textTheme.titleSmall),
                  for (final n in r.notes)
                    ListTile(key: Key('note-${n.id}'), contentPadding: EdgeInsets.zero, title: Text(n.body),
                        subtitle: Text('${n.adminName} · ${formatShortDate(n.createdAt.toLocal(), lang)}')),
                  TextField(key: const Key('note-input'), controller: _note, maxLength: 1000, minLines: 1, maxLines: 4,
                      decoration: InputDecoration(labelText: l.amAddNote)),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(key: const Key('note-add'), onPressed: _busy ? null : () async {
                      await _act(() => ref.read(adminRepositoryProvider).addNote(widget.id, _note.text), l.amNoteAdded);
                      _note.clear();
                    }, child: Text(l.amAddNote)),
                  ),
                  if (open)
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      if (r.status == ReportStatus.open)
                        OutlinedButton(key: const Key('report-investigate'), onPressed: _busy ? null : () =>
                            _act(() => ref.read(adminRepositoryProvider).investigate(widget.id), l.amInvestigating), child: Text(l.amInvestigate)),
                      FilledButton(key: const Key('report-resolve'), onPressed: _busy ? null : _resolve, child: Text(l.amResolve)),
                    ]),
                ]),
        ),
      ),
    );
  }
}

/// A4 — Administrator action log (FR-AM-04), filterable by action and period.
class ActionLogScreen extends ConsumerStatefulWidget {
  const ActionLogScreen({super.key});

  @override
  ConsumerState<ActionLogScreen> createState() => _ActionLogScreenState();
}

class _ActionLogScreenState extends ConsumerState<ActionLogScreen> {
  final _action = TextEditingController();
  ActionLogFilters _filters = const ActionLogFilters();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.amActionLogTitle, key: const Key('action-log-title'))),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 0),
            child: TextField(key: const Key('action-filter'), controller: _action, textInputAction: TextInputAction.search,
                decoration: InputDecoration(labelText: l.amActionFilter, prefixIcon: const Icon(Icons.filter_alt_outlined)),
                onSubmitted: (v) => setState(() => _filters = ActionLogFilters(action: v, from: _filters.from, to: _filters.to))),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 4),
            child: PeriodBar(
              from: _filters.from ?? lastMonth(ref.read(offerNowProvider)()).$1,
              to: _filters.to ?? lastMonth(ref.read(offerNowProvider)()).$2,
              onChanged: (f, t) => setState(() => _filters = ActionLogFilters(action: _filters.action, from: f, to: t)),
            ),
          ),
          Expanded(
            child: PagedList<AdminActionEntry>(
              loadKey: (_filters.action, _filters.from, _filters.to),
              load: (ref, page) => ref.read(adminRepositoryProvider).actionLog(filters: _filters, page: page),
              emptyText: l.amNoActions,
              itemBuilder: (context, a, _) => Padding(padding: const EdgeInsetsDirectional.symmetric(horizontal: 16), child: ActionTile(entry: a)),
            ),
          ),
        ]),
      ),
    );
  }
}

/// A5 — Monitoring for a period (FR-AM-05).
class MonitoringScreen extends ConsumerStatefulWidget {
  const MonitoringScreen({super.key});

  @override
  ConsumerState<MonitoringScreen> createState() => _MonitoringScreenState();
}

class _MonitoringScreenState extends ConsumerState<MonitoringScreen> {
  late DateTime _from;
  late DateTime _to;
  Monitoring? _m;
  String? _error;

  @override
  void initState() {
    super.initState();
    final (f, t) = lastMonth(ref.read(offerNowProvider)());
    _from = f;
    _to = t;
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final m = await ref.read(adminRepositoryProvider).monitoring(_from, _to);
      if (mounted) setState(() => _m = m);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final m = _m;
    Widget row(String key, String label, String value) => ListTile(key: Key(key), contentPadding: EdgeInsets.zero, title: Text(label),
        trailing: TileTrailing(child: Text(value, style: Theme.of(context).textTheme.titleMedium)));
    return Scaffold(
      appBar: AppBar(title: Text(l.amMonitoringTitle, key: const Key('monitoring-title'))),
      body: SafeArea(
        child: ListView(padding: const EdgeInsetsDirectional.all(16), children: [
          PeriodBar(from: _from, to: _to, onChanged: (f, t) {
            setState(() {
              _from = f;
              _to = t;
            });
            _load();
          }),
          const SizedBox(height: 8),
          if (_error != null) ErrorBanner(message: _error!, onRetry: _load),
          if (m == null && _error == null) const Center(child: CircularProgressIndicator()),
          if (m != null) ...[
            Text(l.impactPeriod(formatLongDate(m.from, lang), formatLongDate(m.to, lang))),
            row('mon-active', l.amAccountsActive, formatNumber(m.accountsActive, lang)),
            row('mon-offers', l.amOffersCreated, formatNumber(m.offersCreated, lang)),
            row('mon-requests', l.amRequestsCreated, formatNumber(m.requestsCreated, lang)),
            row('mon-confirmed', l.amDonationsConfirmed, formatNumber(m.donationsConfirmed, lang)),
            row('mon-completed', l.amDonationsCompleted, formatNumber(m.donationsCompleted, lang)),
            row('mon-rate', l.amCompletionRate, m.completionRate == null ? '—' : '${formatNumber((m.completionRate! * 100).round(), lang)}%'),
            const SizedBox(height: 8),
            Text(l.amNewRegistrations, style: Theme.of(context).textTheme.titleSmall),
            for (final e in m.newRegistrations.entries)
              row('mon-reg-${e.key}', l.category(Category.parse(e.key) ?? Category.business), formatNumber(e.value, lang)),
          ],
        ]),
      ),
    );
  }
}

/// A6 — Settings (Part I §6): version-checked, logged, applied to records created afterwards; fixed values read-only.
class AdminSettingsScreen extends ConsumerStatefulWidget {
  const AdminSettingsScreen({super.key});

  @override
  ConsumerState<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends ConsumerState<AdminSettingsScreen> {
  AdminSettings? _s;
  final Map<String, TextEditingController> _fields = {for (final f in AdminSettings.numberFields) f: TextEditingController()};
  String _schedule = 'MONTHLY';
  String? _error;
  Map<String, String> _errors = {};
  bool _saving = false;
  int _historyKey = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final s = await ref.read(adminRepositoryProvider).settings();
      if (!mounted) return;
      setState(() {
        _s = s;
        _schedule = s.schedule;
        for (final e in s.values.entries) {
          _fields[e.key]!.text = '${e.value}';
        }
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    }
  }

  String _label(AppLocalizations l, String f) => switch (f) {
    'lockout_minutes' => l.setLockout,
    'reset_link_minutes' => l.setResetLink,
    'collection_reminder_first_hours' => l.setReminderFirst,
    'collection_reminder_second_hours' => l.setReminderSecond,
    'confirmation_reminder_hours' => l.setConfirmationReminder,
    'under_review_limit_hours' => l.setUnderReviewLimit,
    'no_confirmation_after_agreed_hours' => l.setNoConfirmation,
    'no_arrangement_limit_hours' => l.setNoArrangement,
    'under_review_highlight_days' => l.setHighlight,
    'top_contributors_n' => l.setTopN,
    'weight_completed' => l.setWeightCompleted,
    'weight_estimated_kg' => l.setWeightKg,
    'weight_consistency' => l.setWeightConsistency,
    'weight_rating' => l.setWeightRating,
    'max_active_placements' => l.setMaxPlacements,
    _ => f,
  };

  Future<void> _save() async {
    final l = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _errors = {};
    });
    try {
      final values = {for (final e in _fields.entries) e.key: int.tryParse(e.value.text.trim())};
      final s = await ref.read(adminRepositoryProvider).updateSettings(values, _schedule, expectedVersion: _s!.version);
      if (!mounted) return;
      setState(() {
        _s = s;
        _historyKey++;
      });
      showToast(context, l.amSettingsSaved);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errors = {
        for (final f in e.fields) f.field == 'ranking_weights' ? 'weight_rating' : f.field: f.code == 'WEIGHTS_TOTAL_INVALID' ? l.amWeightsTotal : l.fieldInvalidFormat,
      });
      if (e.fields.isEmpty) showToast(context, apiErrorMessage(l, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final s = _s;
    return Scaffold(
      appBar: AppBar(title: Text(l.amSettingsTitle, key: const Key('settings-title'))),
      body: SafeArea(
        child: StateView(
          loading: s == null && _error == null,
          error: s == null ? _error : null,
          onRetry: _load,
          child: s == null
              ? const SizedBox.shrink()
              : FormScroll(children: [
                  Text(l.amAppliesNew, style: Theme.of(context).textTheme.bodySmall),
                  Text(l.amFixedValues, key: const Key('settings-fixed'), style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 8),
                  for (final f in AdminSettings.numberFields)
                    TextField(key: Key('set-$f'), controller: _fields[f], keyboardType: TextInputType.number,
                        inputFormatters: [const DigitNormalizingFormatter(), FilteringTextInputFormatter.digitsOnly],
                        decoration: InputDecoration(labelText: _label(l, f), errorText: _errors[f])),
                  const SizedBox(height: 8),
                  Text(l.setSchedule, style: Theme.of(context).textTheme.titleSmall),
                  Wrap(spacing: 8, children: [
                    for (final (v, name) in [('DAILY', l.scheduleDaily), ('WEEKLY', l.scheduleWeekly), ('MONTHLY', l.scheduleMonthly)])
                      ChoiceChip(key: Key('schedule-$v'), label: Text(name), selected: _schedule == v, onSelected: (_) => setState(() => _schedule = v)),
                  ]),
                  const SizedBox(height: 12),
                  BusyButton(key: const Key('settings-save'), label: l.save, busy: _saving, onPressed: _save, icon: Icons.check),
                  const SizedBox(height: 16),
                  Text(l.amSettingsHistory, style: Theme.of(context).textTheme.titleMedium),
                  _History(key: ValueKey(_historyKey), lang: lang, label: (f) => _label(l, f)),
                ]),
        ),
      ),
    );
  }
}

class _History extends ConsumerStatefulWidget {
  const _History({super.key, required this.lang, required this.label});

  final String lang;
  final String Function(String) label;

  @override
  ConsumerState<_History> createState() => _HistoryState();
}

class _HistoryState extends ConsumerState<_History> {
  List<SettingChange>? _items;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      final p = await ref.read(adminRepositoryProvider).settingsHistory();
      if (mounted) setState(() => _items = p.items);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final items = _items;
    if (items == null) return const LinearProgressIndicator();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final c in items)
        ListTile(
          key: Key('history-v${c.version}'),
          contentPadding: EdgeInsets.zero,
          title: Text('${c.actorName} · ${formatShortDate(c.at.toLocal(), widget.lang)}'),
          subtitle: Text([for (final (f, o, n) in c.changes) l.amChangeLine(widget.label(f.replaceFirst('ranking_weights.', 'weight_')), o ?? '—', n ?? '—')].join('\n')),
        ),
    ]);
  }
}
