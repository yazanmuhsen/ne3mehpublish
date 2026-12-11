import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/digits.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../data/models.dart';
import '../providers/aidm_providers.dart';
import '../widgets/match_labels.dart';
import '../widgets/paged_list.dart';

/// M5 — Administrators edit the matching settings on one screen (PFR-AIDM-04), with a live weights
/// total and the change history. The backend refuses invalid sets; the app shows the field codes.
class MatchingSettingsScreen extends ConsumerStatefulWidget {
  const MatchingSettingsScreen({super.key});

  @override
  ConsumerState<MatchingSettingsScreen> createState() => _MatchingSettingsScreenState();
}

class _MatchingSettingsScreenState extends ConsumerState<MatchingSettingsScreen> {
  static const _weightKeys = ['suitability', 'quantity', 'location', 'availability', 'urgency'];
  static const _fieldKeys = ['near_distance_km', 'max_distance_km', 'min_handoff_minutes', 'min_score', 'response_window_hours'];

  final Map<String, TextEditingController> _c = {
    for (final k in [..._weightKeys.map((w) => 'weights.$w'), ..._fieldKeys]) k: TextEditingController(),
  };
  MatchingSettings? _settings;
  Map<String, String> _fieldErrors = {};
  String? _error;
  bool _loading = true;
  bool _saving = false;
  int _historyKey = 0;

  @override
  void initState() {
    super.initState();
    for (final c in _c.values) {
      c.addListener(() => setState(() {}));
    }
    Future.microtask(_load);
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill(MatchingSettings s) {
    final values = [...s.weights.list, s.nearKm, s.maxKm, s.minHandoffMinutes, s.minScore, s.responseHours];
    for (final (i, k) in _c.keys.indexed) {
      _c[k]!.text = '${values[i]}';
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final s = await ref.read(matchRepositoryProvider).settings();
      if (!mounted) return;
      setState(() => _settings = s);
      _fill(s);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  int? _int(String k) => int.tryParse(normalizeDigits(_c[k]!.text.trim()));

  int get _total => _weightKeys.fold(0, (t, w) => t + (_int('weights.$w') ?? 0));

  String _fieldMessage(AppLocalizations l, String code) => switch (code) {
    'WEIGHTS_TOTAL_INVALID' => l.fieldWeightsTotal,
    'DISTANCE_ORDER_INVALID' => l.fieldDistanceOrder,
    'INVALID_FORMAT' => l.fieldWholeNumber,
    _ => fieldMessage(l, code),
  };

  Future<void> _save() async {
    final l = AppLocalizations.of(context);
    final missing = {for (final k in _c.keys) if (_int(k) == null) k: 'INVALID_FORMAT'};
    if (missing.isNotEmpty) {
      setState(() => _fieldErrors = missing);
      return;
    }
    final input = MatchingSettings(
      weights: MatchWeights(s: _int('weights.suitability')!, q: _int('weights.quantity')!, l: _int('weights.location')!,
                            a: _int('weights.availability')!, u: _int('weights.urgency')!),
      nearKm: _int('near_distance_km')!,
      maxKm: _int('max_distance_km')!,
      minHandoffMinutes: _int('min_handoff_minutes')!,
      minScore: _int('min_score')!,
      responseHours: _int('response_window_hours')!,
    );
    setState(() {
      _saving = true;
      _fieldErrors = {};
      _error = null;
    });
    try {
      final s = await ref.read(matchRepositoryProvider).updateSettings(input, expectedVersion: _settings!.version);
      if (!mounted) return;
      setState(() {
        _settings = s;
        _historyKey++;
      });
      _fill(s);
      showToast(context, l.settingsSaved);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _fieldErrors = {for (final f in e.fields) f.field: f.code};
        _error = e.fields.isEmpty ? apiErrorMessage(l, e) : null;
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _number(AppLocalizations l, String key, String label) {
    final code = _fieldErrors[key] ?? (key.startsWith('weights.') ? _fieldErrors['weights'] : null);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextField(
        key: Key('set-$key'),
        controller: _c[key],
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩۰-۹]'))],
        decoration: InputDecoration(
          labelText: label,
          errorText: code == null || (key.startsWith('weights.') && code == 'WEIGHTS_TOTAL_INVALID') ? null : _fieldMessage(l, code),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final s = _settings;
    final total = _total;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l.adminMatchingSettings, key: const Key('settings-title')),
          bottom: TabBar(tabs: [Tab(text: l.adminMatchingSettings), Tab(key: const Key('settings-history-tab'), text: l.settingsHistory)]),
        ),
        body: SafeArea(
          child: TabBarView(children: [
            StateView(
              loading: _loading && s == null,
              error: s == null ? _error : null,
              onRetry: _load,
              child: s == null
                  ? const SizedBox.shrink()
                  : FormScroll(children: [
                      Text(l.settingsNote),
                      Text(l.settingsVersion('${s.version}'), key: const Key('settings-version')),
                      const SizedBox(height: 12),
                      Text(l.settingsWeights, style: Theme.of(context).textTheme.titleMedium),
                      for (final (i, w) in _weightKeys.indexed) _number(l, 'weights.$w', l.componentNames[i]),
                      Text(
                        l.settingsWeightsTotal('$total'),
                        key: const Key('weights-total'),
                        style: TextStyle(color: total == 100 ? null : Theme.of(context).colorScheme.error),
                      ),
                      if (_fieldErrors['weights'] == 'WEIGHTS_TOTAL_INVALID')
                        Text(l.fieldWeightsTotal, key: const Key('weights-error'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
                      const SizedBox(height: 12),
                      _number(l, 'near_distance_km', l.settingsNear),
                      _number(l, 'max_distance_km', l.settingsMax),
                      _number(l, 'min_handoff_minutes', l.settingsOverlap),
                      _number(l, 'min_score', l.settingsMinScore),
                      _number(l, 'response_window_hours', l.settingsResponse),
                      if (_error != null) ...[const SizedBox(height: 8), ErrorBanner(message: _error!, onRetry: _load)],
                      const SizedBox(height: 16),
                      BusyButton(key: const Key('settings-save'), label: l.settingsSave, busy: _saving, onPressed: _save, icon: Icons.save_outlined),
                    ]),
            ),
            PagedList<SettingChange>(
              loadKey: _historyKey,
              load: (ref, page) => ref.read(matchRepositoryProvider).settingsHistory(page: page),
              emptyText: l.settingsHistoryEmpty,
              itemBuilder: (context, c, _) => ListTile(
                title: Text('${c.actorName} · ${formatLongDate(c.at.toLocal(), lang)} · ${l.settingsVersion('${c.versionAfter}')}'),
                subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final (field, from, to) in c.changes) Text(l.settingChangeLine(field, from ?? '—', to ?? '—'), textDirection: TextDirection.ltr),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
