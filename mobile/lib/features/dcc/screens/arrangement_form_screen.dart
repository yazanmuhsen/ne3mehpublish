import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../dcm/data/offer_rules.dart' show ammanNow;
import '../../dcm/providers/dcm_providers.dart';
import '../../dcm/widgets/offer_labels.dart';
import '../data/models.dart';
import '../providers/dcc_providers.dart';
import '../widgets/dcc_labels.dart';

/// Propose, counter-propose or change the collection arrangement (FR-DCC-02/04). Prefilled from the
/// current proposal, else the stored best overlap; the location follows the transport method (C11).
class ArrangementFormScreen extends ConsumerStatefulWidget {
  const ArrangementFormScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<ArrangementFormScreen> createState() => _ArrangementFormScreenState();
}

class _ArrangementFormScreenState extends ConsumerState<ArrangementFormScreen> {
  Donation? _d;
  String? _error;
  bool _saving = false;
  TransportMethod _method = TransportMethod.charityCollects;
  DateTime? _date;
  String _time = '10:00';
  final _location = TextEditingController();
  final _notes = TextEditingController();
  Map<String, String> _fieldErrors = {};

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _location.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = await ref.read(donationRepositoryProvider).get(widget.id);
      final start = d.arrangement?.proposal ?? d.arrangement?.agreed;
      setState(() {
        _d = d;
        _method = start?.method ?? TransportMethod.charityCollects;
        _date = start?.date ?? d.prefill.date ?? ammanNow(ref.read(offerNowProvider)()).today;
        _time = start?.startTime ?? d.prefill.startTime ?? '10:00';
        _location.text = start?.location ?? d.prefill.locations[_method] ?? '';
        _notes.text = start?.notes ?? '';
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    }
  }

  void _setMethod(TransportMethod m) {
    final d = _d!;
    final wasPrefill = _location.text == (d.prefill.locations[_method] ?? '');
    setState(() {
      _method = m;
      if (wasPrefill) _location.text = d.prefill.locations[m] ?? '';
    });
  }

  Future<void> _pickDate() async {
    final today = ammanNow(ref.read(offerNowProvider)()).today;
    final picked = await ref.read(datePickerProvider)(context, initial: _date!.isBefore(today) ? today : _date!, first: today,
        last: today.add(const Duration(days: 365)));
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await ref.read(timePickerProvider)(context, initial: _time);
    if (picked != null) setState(() => _time = picked);
  }

  String _message(AppLocalizations l, String field, String code) => switch ((code, field)) {
    ('VALUE_OUT_OF_RANGE', 'date') => l.fieldExpiredFood,
    ('LENGTH_INVALID', 'location_text') => l.fieldMaxLength(200),
    ('LENGTH_INVALID', 'notes') => l.fieldMaxLength(500),
    _ => l.offerFieldMessage(field, code),
  };

  Future<void> _submit() async {
    final l = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _fieldErrors = {};
    });
    try {
      final values = ArrangementValues(method: _method, date: _date!, startTime: _time, location: _location.text.trim(), notes: _notes.text);
      await ref.read(donationRepositoryProvider).propose(widget.id, values, expectedVersion: _d!.arrangement?.version);
      if (!mounted) return;
      showToast(context, l.arrangementSent);
      context.pop();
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
    final d = _d;
    String? err(String f) => _fieldErrors[f] == null ? null : _message(l, f, _fieldErrors[f]!);
    return Scaffold(
      appBar: AppBar(title: Text(l.arrangementTitle, key: const Key('arrangement-form-title'))),
      body: SafeArea(
        child: StateView(
          loading: d == null && _error == null,
          error: d == null ? _error : null,
          onRetry: _load,
          child: d == null
              ? const SizedBox.shrink()
              : FormScroll(children: [
                  if (d.arrangement?.status == ArrangementStatus.agreed) Text(l.arrangementChangeNote, key: const Key('change-note')),
                  Text(l.arrangementMethod, style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Wrap(spacing: 8, children: [
                    for (final m in TransportMethod.values)
                      ChoiceChip(key: Key('method-${m.api}'), label: Text(l.methodName(m)), selected: _method == m, onSelected: (_) => _setMethod(m)),
                  ]),
                  const SizedBox(height: 12),
                  ListTile(
                    key: const Key('arr-date'),
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.event),
                    title: Text(l.arrangementDate),
                    subtitle: Text(formatLongDate(_date!, lang)),
                    onTap: _pickDate,
                  ),
                  if (err('date') != null)
                    Text(err('date')!, key: const Key('arr-date-error'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ListTile(
                    key: const Key('arr-time'),
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.schedule),
                    title: Text(l.arrangementTime),
                    subtitle: Text(_time, textDirection: TextDirection.ltr),
                    onTap: _pickTime,
                  ),
                  TextField(key: const Key('arr-location'), controller: _location, maxLength: 200,
                      decoration: InputDecoration(labelText: l.arrangementLocation, errorText: err('location_text'))),
                  TextField(key: const Key('arr-notes'), controller: _notes, maxLength: 500, maxLines: 3, minLines: 1,
                      decoration: InputDecoration(labelText: l.arrangementNotes, errorText: err('notes'))),
                  const SizedBox(height: 16),
                  BusyButton(key: const Key('arr-submit'), label: l.arrangementPropose, busy: _saving, onPressed: _submit, icon: Icons.send),
                ]),
        ),
      ),
    );
  }
}
