import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../aidm/widgets/paged_list.dart';
import '../../auth/data/models.dart';
import '../../dcm/data/offer_rules.dart' show ammanNow;
import '../../dcm/providers/dcm_providers.dart';
import '../../ovam/data/models.dart' show AdminAccountItem;
import '../../ovam/providers/ovam_providers.dart';
import '../data/models.dart';
import '../providers/ora_providers.dart';
import '../widgets/ora_widgets.dart';

String periodName(AppLocalizations l, RankingPeriod p) => switch (p) {
  RankingPeriod.month => l.periodMonth,
  RankingPeriod.quarter => l.periodQuarter,
  RankingPeriod.year => l.periodYear,
  RankingPeriod.custom => l.periodCustom,
};

/// T1 — Top donors for a month, quarter, year or custom period (FR-ORA-01/02/08). Approved accounts and administrators.
class TopDonorsScreen extends ConsumerStatefulWidget {
  const TopDonorsScreen({super.key});

  @override
  ConsumerState<TopDonorsScreen> createState() => _TopDonorsScreenState();
}

class _TopDonorsScreenState extends ConsumerState<TopDonorsScreen> {
  RankingPeriod _period = RankingPeriod.month;
  DateTime? _from;
  DateTime? _to;
  TopContributors? _data;
  String? _error;
  bool _loading = true;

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
      final d = await ref.read(recognitionRepositoryProvider).topContributors(_period, from: _from, to: _to);
      if (mounted) setState(() => _data = d);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _choose(RankingPeriod p) async {
    if (p == RankingPeriod.custom) {
      final today = ammanNow(ref.read(offerNowProvider)()).today;
      final pick = ref.read(datePickerProvider);
      final from = await pick(context, initial: today.subtract(const Duration(days: 30)), first: DateTime(2020), last: today);
      if (from == null || !mounted) return;
      final to = await pick(context, initial: today, first: from, last: today);
      if (to == null) return;
      setState(() {
        _period = p;
        _from = from;
        _to = to;
      });
    } else {
      setState(() {
        _period = p;
        _from = null;
        _to = null;
      });
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final d = _data;
    return Scaffold(
      appBar: AppBar(title: Text(l.topDonorsTitle, key: const Key('top-donors-title'))),
      body: SafeArea(
        child: Column(children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 8),
            child: Row(children: [
              for (final p in RankingPeriod.values)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(key: Key('period-${p.api}'), label: Text(periodName(l, p)), selected: _period == p, onSelected: (_) => _choose(p)),
                ),
            ]),
          ),
          Expanded(
            child: StateView(
              loading: _loading && d == null,
              error: _error,
              onRetry: _load,
              empty: d != null && d.entries.isEmpty,
              emptyText: l.rankingEmpty,
              child: d == null
                  ? const SizedBox.shrink()
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(padding: const EdgeInsetsDirectional.all(16), children: [
                        Text(l.impactPeriod(formatLongDate(d.from, lang), formatLongDate(d.to, lang)), key: const Key('ranking-period')),
                        const SizedBox(height: 4),
                        Text(l.rankingHow, style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(height: 8),
                        for (final e in d.entries) RankingCard(entry: e),
                      ]),
                    ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// P1 — Administrators: suggestions (last completed month's top N, FR-ORA-09) and the placements (FR-ORA-06).
class PlacementsScreen extends ConsumerStatefulWidget {
  const PlacementsScreen({super.key});

  @override
  ConsumerState<PlacementsScreen> createState() => _PlacementsScreenState();
}

class _PlacementsScreenState extends ConsumerState<PlacementsScreen> {
  bool _includeEnded = false;
  int _generation = 0;
  List<RankingEntry>? _suggestions;
  String? _suggestionsError;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadSuggestions);
  }

  Future<void> _loadSuggestions() async {
    try {
      final s = await ref.read(recognitionRepositoryProvider).suggestions();
      if (mounted) setState(() => _suggestions = s);
    } on ApiException catch (e) {
      if (mounted) setState(() => _suggestionsError = apiErrorMessage(AppLocalizations.of(context), e));
    }
  }

  Future<void> _open(String path, {Object? extra}) async {
    await context.push(path, extra: extra);
    if (mounted) setState(() => _generation++);
  }

  Future<void> _remove(Placement p) async {
    final l = AppLocalizations.of(context);
    final ok = await confirmDialog(context, message: l.placementRemoveConfirm, action: l.placementRemove);
    if (!ok || !mounted) return;
    try {
      await ref.read(recognitionRepositoryProvider).removePlacement(p.id);
      if (!mounted) return;
      showToast(context, l.placementRemoved);
      setState(() => _generation++);
    } on ApiException catch (e) {
      if (mounted) showToast(context, apiErrorMessage(l, e));
    }
  }

  Widget _suggestionsPanel(AppLocalizations l) {
    final s = _suggestions;
    return ExpansionTile(
      key: const Key('suggestions-panel'),
      initiallyExpanded: true,
      title: Text(l.suggestionsTitle),
      children: [
        if (_suggestionsError != null) Padding(padding: const EdgeInsets.all(8), child: Text(_suggestionsError!)),
        if (s == null && _suggestionsError == null) const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator()),
        if (s != null && s.isEmpty) Padding(padding: const EdgeInsets.all(8), child: Text(l.noSuggestions)),
        if (s != null)
          for (final e in s)
            RankingCard(
              entry: e,
              action: TextButton.icon(
                key: Key('feature-${e.organization.id}'),
                onPressed: () => _open('/admin/placements/new', extra: (e.organization.id, e.organization.name)),
                icon: const Icon(Icons.workspace_premium_outlined),
                label: Text(l.suggestionFeature),
              ),
            ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return Scaffold(
      appBar: AppBar(title: Text(l.placementsTitle, key: const Key('placements-title'))),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('placement-new'),
        onPressed: () => _open('/admin/placements/new'),
        icon: const Icon(Icons.add),
        label: Text(l.placementNew),
      ),
      body: SafeArea(
        child: PagedList<Placement>(
          loadKey: (_includeEnded, _generation),
          load: (ref, page) => ref.read(recognitionRepositoryProvider).adminPlacements(includeEnded: _includeEnded, page: page),
          emptyText: l.placementsEmpty,
          header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _suggestionsPanel(l),
            Padding(padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 0), child: Text(l.placementNote)),
            SwitchListTile(
              key: const Key('placements-include-ended'),
              title: Text(l.placementIncludeEnded),
              value: _includeEnded,
              onChanged: (v) => setState(() => _includeEnded = v),
            ),
          ]),
          itemBuilder: (context, p, reload) {
            final today = ammanNow(ref.read(offerNowProvider)()).today;
            final status = p.activeToday ? l.placementShowingNow : (p.endDate.isBefore(today) ? l.placementEnded : l.placementScheduled);
            final ended = p.endDate.isBefore(today);
            return ListTile(
              key: Key('admin-placement-${p.id}'),
              title: Text(p.organization.name),
              subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                PlacementChip(label: p.label),
                Text(l.impactPeriod(formatShortDate(p.startDate, lang), formatShortDate(p.endDate, lang))),
                Text(status),
              ]),
              isThreeLine: true,
              trailing: ended
                  ? null
                  : PopupMenuButton<String>(
                      key: Key('placement-menu-${p.id}'),
                      onSelected: (v) => v == 'edit' ? _open('/admin/placements/${p.id}/edit', extra: p) : _remove(p),
                      itemBuilder: (_) => [
                        PopupMenuItem(key: Key('placement-edit-${p.id}'), value: 'edit', child: Text(l.placementEdit)),
                        PopupMenuItem(key: Key('placement-remove-${p.id}'), value: 'remove', child: Text(l.placementRemove)),
                      ],
                    ),
            );
          },
        ),
      ),
    );
  }
}

/// P2 — Create or edit a placement (FR-ORA-03/06). Created from a suggestion, the organization comes prefilled.
class PlacementFormScreen extends ConsumerStatefulWidget {
  const PlacementFormScreen({super.key, this.placement, this.organization});

  final Placement? placement;
  final (String, String)? organization; // (id, name) from a suggestion

  @override
  ConsumerState<PlacementFormScreen> createState() => _PlacementFormScreenState();
}

class _PlacementFormScreenState extends ConsumerState<PlacementFormScreen> {
  late (String, String)? _org = widget.placement == null ? widget.organization : (widget.placement!.organization.id, widget.placement!.organization.name);
  late PlacementLabel _label = widget.placement?.label ?? PlacementLabel.featured;
  late DateTime _start;
  late DateTime _end;
  bool _saving = false;
  Map<String, String> _fieldErrors = {};

  bool get _editing => widget.placement != null;

  @override
  void initState() {
    super.initState();
    final today = ammanNow(ref.read(offerNowProvider)()).today;
    _start = widget.placement?.startDate ?? today;
    _end = widget.placement?.endDate ?? today.add(const Duration(days: 6));
  }

  Future<void> _pickOrg() async {
    final l = AppLocalizations.of(context);
    final picked = await showDialog<AdminAccountItem>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.placementChooseOrg),
        content: SizedBox(
          width: double.maxFinite,
          height: 360,
          child: PagedList<AdminAccountItem>(
            load: (ref, page) => ref.read(ovamRepositoryProvider).adminAccounts(status: AccountStatus.approved, page: page),
            emptyText: l.placementsEmpty,
            itemBuilder: (context, a, _) => ListTile(key: Key('org-option-${a.id}'), title: Text(a.name), onTap: () => Navigator.of(ctx).pop(a)),
          ),
        ),
      ),
    );
    if (picked != null) setState(() => _org = (picked.id, picked.name));
  }

  Future<void> _pickDate(bool start) async {
    final today = ammanNow(ref.read(offerNowProvider)()).today;
    final current = start ? _start : _end;
    final first = start ? (current.isBefore(today) ? current : today) : _start;
    final picked = await ref.read(datePickerProvider)(context, initial: current.isBefore(first) ? first : current, first: first,
        last: today.add(const Duration(days: 730)));
    if (picked == null) return;
    setState(() {
      if (start) {
        _start = picked;
        if (_end.isBefore(_start)) _end = _start;
      } else {
        _end = picked;
      }
    });
  }

  String _message(AppLocalizations l, String field, String code) => switch ((field, code)) {
    ('organization_id', 'FIELD_REQUIRED') => l.placementChooseOrg,
    ('organization_id', _) => l.placementFeaturedDonorsOnly,
    ('start_date', _) => l.fieldDateNotPast,
    ('end_date', _) => l.fieldEndAfterStart,
    _ => l.fieldRequired,
  };

  Future<void> _save() async {
    final l = AppLocalizations.of(context);
    if (_org == null) {
      setState(() => _fieldErrors = {'organization_id': 'FIELD_REQUIRED'});
      return;
    }
    setState(() {
      _saving = true;
      _fieldErrors = {};
    });
    try {
      final repo = ref.read(recognitionRepositoryProvider);
      if (_editing) {
        await repo.updatePlacement(widget.placement!.id,
            PlacementInput(label: _label, startDate: _start, endDate: _end, expectedVersion: widget.placement!.version));
      } else {
        await repo.createPlacement(PlacementInput(organizationId: _org!.$1, label: _label, startDate: _start, endDate: _end));
      }
      if (!mounted) return;
      showToast(context, l.placementSaved);
      context.pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _fieldErrors = {for (final f in e.fields) f.field: f.code});
      if (e.fields.isEmpty) showToast(context, apiErrorMessage(l, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final error = TextStyle(color: Theme.of(context).colorScheme.error);
    String? err(String f) => _fieldErrors[f] == null ? null : _message(l, f, _fieldErrors[f]!);
    return Scaffold(
      appBar: AppBar(title: Text(_editing ? l.placementEdit : l.placementNew, key: const Key('placement-form-title'))),
      body: SafeArea(
        child: FormScroll(children: [
          ListTile(
            key: const Key('placement-org'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.apartment),
            title: Text(l.placementOrg),
            subtitle: Text(_org?.$2 ?? l.placementChooseOrg),
            onTap: _editing ? null : _pickOrg,
          ),
          if (err('organization_id') != null) Text(err('organization_id')!, key: const Key('placement-org-error'), style: error),
          const SizedBox(height: 8),
          Text(l.placementLabelField, style: Theme.of(context).textTheme.titleSmall),
          Wrap(spacing: 8, children: [
            for (final v in PlacementLabel.values)
              ChoiceChip(key: Key('label-${v.api}'), label: Text(placementLabelName(l, v)), selected: _label == v, onSelected: (_) => setState(() => _label = v)),
          ]),
          ListTile(
            key: const Key('placement-start'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event),
            title: Text(l.placementStart),
            subtitle: Text(formatLongDate(_start, lang)),
            onTap: () => _pickDate(true),
          ),
          if (err('start_date') != null) Text(err('start_date')!, style: error),
          ListTile(
            key: const Key('placement-end'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_available),
            title: Text(l.placementEnd),
            subtitle: Text(formatLongDate(_end, lang)),
            onTap: () => _pickDate(false),
          ),
          if (err('end_date') != null) Text(err('end_date')!, style: error),
          const SizedBox(height: 8),
          Text(l.placementNote, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 16),
          BusyButton(key: const Key('placement-save'), label: l.save, busy: _saving, onPressed: _save, icon: Icons.check),
        ]),
      ),
    );
  }
}
