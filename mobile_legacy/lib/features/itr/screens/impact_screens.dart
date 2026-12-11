import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../dcm/data/models.dart' show OfferCategory;
import '../../dcm/data/offer_rules.dart' show ammanNow;
import '../../dcm/providers/dcm_providers.dart';
import '../../dcm/widgets/offer_labels.dart';
import '../../auth/data/models.dart' show OrgType;
import '../../ovam/widgets/labels.dart';
import '../data/models.dart';
import '../providers/itr_providers.dart';
import '../widgets/impact_widgets.dart';

/// Loads figures for a period and keeps the four states (CLAUDE.md §8).
mixin _PeriodState<W extends ConsumerStatefulWidget, T> on ConsumerState<W> {
  late DateTime from;
  late DateTime to;
  T? data;
  String? error;
  bool loading = true;

  Future<T> fetch(DateTime from, DateTime to);

  @override
  void initState() {
    super.initState();
    final (f, t) = lastMonth(ref.read(offerNowProvider)());
    from = f;
    to = t;
    Future.microtask(load);
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final d = await fetch(from, to);
      if (mounted) setState(() => data = d);
    } on ApiException catch (e) {
      if (mounted) setState(() => error = apiErrorMessage(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void setPeriod(DateTime f, DateTime t) {
    from = f;
    to = t;
    load();
  }
}

Widget _stat(BuildContext context, String key, String label, String value) => Card(
  key: Key(key),
  child: Padding(
    padding: const EdgeInsetsDirectional.all(12),
    child: Column(children: [Text(value, style: Theme.of(context).textTheme.headlineSmall), Text(label)]),
  ),
);

/// I1 — My impact (FR-ITR-02/05): counts, verified totals and estimates for a period; export PDF / CSV.
class ImpactScreen extends ConsumerStatefulWidget {
  const ImpactScreen({super.key});

  @override
  ConsumerState<ImpactScreen> createState() => _ImpactScreenState();
}

class _ImpactScreenState extends ConsumerState<ImpactScreen> with _PeriodState<ImpactScreen, ImpactSummary> {
  @override
  Future<ImpactSummary> fetch(DateTime from, DateTime to) => ref.read(impactRepositoryProvider).mine(from, to);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = data;
    return Scaffold(
      appBar: AppBar(title: Text(l.impactTitle, key: const Key('impact-title'))),
      body: SafeArea(
        child: StateView(
          loading: loading && d == null,
          error: d == null ? error : null,
          onRetry: load,
          child: d == null
              ? const SizedBox.shrink()
              : FormScroll(children: [
                  PeriodBar(from: from, to: to, onChanged: setPeriod),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    _stat(context, 'stat-confirmed', l.impactConfirmed, '${d.confirmed}'),
                    _stat(context, 'stat-completed', l.impactCompleted, '${d.completed}'),
                    _stat(context, 'stat-cancelled', l.impactCancelled, '${d.cancelled}'),
                  ]),
                  const SizedBox(height: 12),
                  FiguresView(verified: d.verified, estimates: d.estimates),
                  const SizedBox(height: 16),
                  ExportButtons(platform: false, from: from, to: to, poll: ref.read(reportPollProvider)),
                ]),
        ),
      ),
    );
  }
}

/// How often the app asks for a report while it is being generated.
final reportPollProvider = Provider<Duration>((ref) => const Duration(seconds: 1));

/// I2 — Administrator overview (FR-ITR-03).
class OverviewScreen extends ConsumerStatefulWidget {
  const OverviewScreen({super.key});

  @override
  ConsumerState<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends ConsumerState<OverviewScreen> with _PeriodState<OverviewScreen, PlatformOverview> {
  @override
  Future<PlatformOverview> fetch(DateTime from, DateTime to) => ref.read(impactRepositoryProvider).overview(from, to);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = data;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.overviewTitle, key: const Key('overview-title'))),
      body: SafeArea(
        child: StateView(
          loading: loading && d == null,
          error: d == null ? error : null,
          onRetry: load,
          child: d == null
              ? const SizedBox.shrink()
              : FormScroll(children: [
                  PeriodBar(from: from, to: to, onChanged: setPeriod),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    _stat(context, 'stat-offers', l.overviewAvailableOffers, '${d.availableOffers}'),
                    _stat(context, 'stat-requests', l.overviewActiveRequests, '${d.activeRequests}'),
                    _stat(context, 'stat-confirmed', l.impactConfirmed, '${d.confirmed}'),
                    _stat(context, 'stat-completed', l.impactCompleted, '${d.completed}'),
                    _stat(context, 'stat-rate', l.overviewCompletionRate,
                        d.completionRate == null ? '—' : '${(d.completionRate! * 100).toStringAsFixed(1)}%'),
                  ]),
                  if (d.completionRate == null) Text(l.overviewNoRate),
                  const SizedBox(height: 12),
                  Text(l.overviewAccounts, style: theme.textTheme.titleMedium),
                  for (final a in d.accounts)
                    ListTile(
                      key: Key('acc-${a.orgType}-${a.status}'),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${OrgType.parse(a.orgType) == null ? a.orgType : l.orgType(OrgType.parse(a.orgType)!)} · ${l.statusApi(a.status)}'),
                      trailing: Text('${a.count}'),
                    ),
                  const SizedBox(height: 12),
                  FiguresView(verified: d.verified, estimates: d.estimates),
                  const SizedBox(height: 16),
                  ExportButtons(platform: true, from: from, to: to, poll: ref.read(reportPollProvider)),
                ]),
        ),
      ),
    );
  }
}

/// I3 — Administrator factor management (FR-ITR-05): versions per kind and category; add a new version.
class FactorsScreen extends ConsumerStatefulWidget {
  const FactorsScreen({super.key});

  @override
  ConsumerState<FactorsScreen> createState() => _FactorsScreenState();
}

class _FactorsScreenState extends ConsumerState<FactorsScreen> {
  List<ImpactFactor>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    try {
      final items = await ref.read(impactRepositoryProvider).factors();
      if (mounted) {
        setState(() {
          _items = items;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    }
  }

  Future<void> _add() async {
    final l = AppLocalizations.of(context);
    var kind = FactorKind.co2PerKg;
    OfferCategory? category;
    final today = ammanNow(ref.read(offerNowProvider)()).today;
    var effective = today;
    final name = TextEditingController(), value = TextEditingController(), unit = TextEditingController(), source = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setInner) => AlertDialog(
          title: Text(l.factorAdd),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<FactorKind>(
                key: const Key('factor-kind'),
                initialValue: kind,
                decoration: InputDecoration(labelText: l.factorKind),
                items: [for (final k in FactorKind.values) DropdownMenuItem(value: k, child: Text(l.factorKindName(k)))],
                onChanged: (k) => setInner(() {
                  kind = k!;
                  if (!kind.perCategory) category = null;
                }),
              ),
              if (kind.perCategory)
                DropdownButtonFormField<OfferCategory>(
                  key: const Key('factor-category'),
                  initialValue: category,
                  decoration: InputDecoration(labelText: l.offerCategory),
                  items: [
                    for (final c in OfferCategory.values)
                      if (kind == FactorKind.avgKgPerPiece || kind == FactorKind.avgKgPerBox || c.isFood)
                        DropdownMenuItem(value: c, child: Text(l.offerCategoryName(c))),
                  ],
                  onChanged: (c) => setInner(() => category = c),
                ),
              TextField(key: const Key('factor-name'), controller: name, decoration: InputDecoration(labelText: l.factorName)),
              TextField(key: const Key('factor-value'), controller: value, keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: l.factorValue)),
              TextField(key: const Key('factor-unit'), controller: unit, decoration: InputDecoration(labelText: l.factorUnit)),
              TextField(key: const Key('factor-source'), controller: source, decoration: InputDecoration(labelText: l.factorSource)),
              ListTile(
                key: const Key('factor-date'),
                contentPadding: EdgeInsets.zero,
                title: Text(l.factorEffective(formatShortDate(effective, Localizations.localeOf(ctx).languageCode))),
                onTap: () async {
                  final d = await ref.read(datePickerProvider)(ctx, initial: effective, first: DateTime(2000), last: today.add(const Duration(days: 3650)));
                  if (d != null) setInner(() => effective = d);
                },
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
            FilledButton(key: const Key('factor-save'), onPressed: () => Navigator.pop(ctx, true), child: Text(l.factorAdd)),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(impactRepositoryProvider).addFactor(FactorInput(kind: kind, name: name.text, value: value.text, unit: unit.text,
          category: category, source: source.text, effectiveDate: effective));
      if (mounted) showToast(context, l.factorSaved);
      await _load();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.fields.isNotEmpty ? fieldMessage(l, e.fields.first.code) : apiErrorMessage(l, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final items = _items;
    return Scaffold(
      appBar: AppBar(title: Text(l.factorsTitle, key: const Key('factors-title'))),
      floatingActionButton: FloatingActionButton.extended(key: const Key('factor-add'), onPressed: _add, icon: const Icon(Icons.add), label: Text(l.factorAdd)),
      body: SafeArea(
        child: StateView(
          loading: items == null && _error == null,
          error: items == null ? _error : null,
          onRetry: _load,
          empty: items != null && items.isEmpty,
          emptyText: l.factorsEmpty,
          child: ListView(padding: const EdgeInsetsDirectional.only(bottom: 88), children: [
            for (final f in items ?? const <ImpactFactor>[])
              ListTile(
                key: Key('factor-${f.id}'),
                title: Text('${l.factorKindName(f.kind)}${f.category == null ? '' : ' · ${l.offerCategoryName(f.category!)}'}'),
                subtitle: Text('${f.name} · ${f.value} ${f.unit} · ${f.source}\n${l.factorEffective(formatShortDate(f.effectiveDate, lang))}'),
                isThreeLine: true,
              ),
          ]),
        ),
      ),
    );
  }
}
