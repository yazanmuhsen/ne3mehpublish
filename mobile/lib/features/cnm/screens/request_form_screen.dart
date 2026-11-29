import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/providers/auth_controller.dart';
import '../../dcm/data/models.dart';
import '../../dcm/data/offer_rules.dart' show ammanNow;
import '../../dcm/providers/dcm_providers.dart' show datePickerProvider, newClientRequestId, offerNowProvider, timePickerProvider;
import '../../dcm/screens/my_offers_screen.dart' show formatQuantity;
import '../../dcm/widgets/offer_labels.dart';
import '../../ovam/providers/pickers.dart';
import '../../ovam/widgets/pick_fields.dart';
import '../data/models.dart';
import '../data/request_rules.dart';
import '../providers/cnm_providers.dart';
import '../widgets/request_labels.dart';

/// R2 — Create or edit a request (FR-CNM-01..04, 06). [requestId] null = create.
class RequestFormScreen extends ConsumerStatefulWidget {
  const RequestFormScreen({super.key, this.requestId});

  final String? requestId;

  @override
  ConsumerState<RequestFormScreen> createState() => _RequestFormScreenState();
}

class _RequestFormScreenState extends ConsumerState<RequestFormScreen> {
  final _kit = FormKit();
  final _item = TextEditingController();
  final _quantity = TextEditingController();
  final _notes = TextEditingController();
  final _address = TextEditingController();
  final _crid = newClientRequestId();

  OfferCategory? _category;
  OfferUnit? _unit;
  Urgency _urgency = Urgency.low;
  DateTime? _neededBy, _openUntil;
  GeoPoint? _pin;
  bool _reqFridge = false, _reqSealed = false, _reqCar = false;
  List<OfferWindow> _windows = [];

  DonationRequest? _original;
  bool _loading = false;
  String? _loadError;
  bool _busy = false;
  bool _dirty = false;
  String? _error;
  Map<String, String> _errors = {};

  bool get _editing => widget.requestId != null;
  bool get _locked => _original?.hasConfirmedMatch ?? false;

  @override
  void initState() {
    super.initState();
    for (final c in [_item, _quantity, _notes, _address]) {
      c.addListener(() => _dirty = true);
    }
    if (_editing) {
      Future.microtask(_load);
    } else {
      final auth = ref.read(authControllerProvider);
      if (auth is SignedIn) {
        final a = auth.account;
        _address.text = a.addressText ?? '';
        if (a.latitude != null && a.longitude != null) _pin = GeoPoint(a.latitude!, a.longitude!);
      }
      _dirty = false;
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final r = await ref.read(requestRepositoryProvider).get(widget.requestId!);
      if (!mounted) return;
      setState(() {
        _original = r;
        _item.text = r.itemName ?? '';
        _quantity.text = r.quantity.endsWith('.00') ? r.quantity.substring(0, r.quantity.length - 3) : r.quantity;
        _notes.text = r.notes ?? '';
        _address.text = r.address ?? '';
        _category = r.category;
        _unit = r.unit;
        _urgency = r.urgency;
        _neededBy = r.neededBy;
        _openUntil = r.openUntil;
        _pin = r.latitude == null ? null : GeoPoint(r.latitude!, r.longitude!);
        _reqFridge = r.handling.refrigerated;
        _reqSealed = r.handling.sealedPackaging;
        _reqCar = r.handling.fitsPassengerCar;
        _windows = List.of(r.windows);
        _dirty = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _loadError = apiErrorMessage(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _kit.dispose();
    for (final c in [_item, _quantity, _notes, _address]) {
      c.dispose();
    }
    super.dispose();
  }

  RequestInput get _input => RequestInput(
    itemName: _item.text,
    category: _category,
    quantity: _quantity.text,
    unit: _unit,
    urgency: _urgency,
    neededBy: _neededBy,
    openUntil: _openUntil,
    notes: _notes.text,
    address: _address.text,
    latitude: _pin?.latitude,
    longitude: _pin?.longitude,
    handling: HandlingRequired(refrigerated: _reqFridge, sealedPackaging: _reqSealed, fitsPassengerCar: _reqCar),
    windows: _windows,
  );

  Future<void> _submit() async {
    final l = AppLocalizations.of(context);
    final input = _input;
    final errors = validateRequest(input, nowUtc: ref.read(offerNowProvider)(), stored: _original);
    setState(() {
      _errors = errors;
      _error = null;
    });
    if (errors.isNotEmpty) return;
    setState(() => _busy = true);
    final repo = ref.read(requestRepositoryProvider);
    try {
      if (_editing) {
        final r = await repo.update(_original!.id, expectedVersion: _original!.version, input: input);
        if (!mounted) return;
        _dirty = false;
        final changed = r.request.version != _original!.version;
        showToast(context, !changed
            ? l.offerNoChanges
            : (r.cancelledProposals > 0 ? l.offerSavedProposalsCancelled('${r.cancelledProposals}') : l.offerSaved));
        context.pop(true);
      } else {
        final r = await repo.create(input, clientRequestId: _crid);
        if (!mounted) return;
        _dirty = false;
        showToast(context, l.requestCreated); // FR-CNM-01: a confirmation
        context.pushReplacement('/requests/${r.id}');
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'VALIDATION_ERROR' && e.fields.isNotEmpty) {
        setState(() => _errors = {for (final f in e.fields) f.field: f.code});
      } else if (e.code == 'REQUEST_CHANGED') {
        setState(() => _busy = false);
        if (await confirmDialog(context, message: l.errorRequestChanged, action: l.offerReload) && mounted) await _load();
      } else {
        setState(() => _error = apiErrorMessage(l, e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<DateTime?> _pickDate(DateTime? current, {DateTime? last}) {
    final today = ammanNow(ref.read(offerNowProvider)()).today;
    final first = today.subtract(const Duration(days: 365));
    final lastDay = last ?? today.add(const Duration(days: 730));
    var initial = current ?? today;
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(lastDay)) initial = lastDay;
    return ref.read(datePickerProvider)(context, initial: initial, first: first, last: lastDay);
  }

  String? _msg(String path) {
    final code = _errors[path];
    if (code == null) return null;
    final l = AppLocalizations.of(context);
    if (path == 'quantity' && code == 'INVALID_FORMAT' && (_unit?.whole ?? false) && _quantity.text.contains('.')) return l.fieldQuantityWhole;
    final lang = Localizations.localeOf(context).languageCode;
    return l.requestFieldMessage(path, code, matched: _original == null ? '' : formatQuantity(_original!.matched, lang));
  }

  Widget _dateField(String key, String label, DateTime? value, String path, Future<void> Function() onTap, {String? helper}) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        key: Key(key),
        onTap: _busy ? null : onTap,
        child: InputDecorator(
          decoration: InputDecoration(labelText: label, helperText: helper, errorText: _msg(path), errorMaxLines: 3,
              suffixIcon: const Icon(Icons.calendar_today_outlined)),
          child: Text(value == null ? l.offerChooseDate : formatLongDate(value, lang)),
        ),
      ),
    );
  }

  Widget _windowTile(int i) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final w = _windows[i];
    final path = 'collection_windows[$i]';
    final error = _msg(path) ?? _msg('$path.date') ?? _msg('$path.end_time');
    Future<void> pickTime(bool start) async {
      final t = await ref.read(timePickerProvider)(context, initial: start ? w.start : w.end);
      if (t == null || !mounted) return;
      setState(() {
        _dirty = true;
        _windows[i] = OfferWindow(date: w.date, start: start ? t : w.start, end: start ? w.end : t);
      });
    }

    return Card(
      key: Key('rwindow-$i'),
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 4, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(l.offerWindowLabel('${i + 1}'), style: Theme.of(context).textTheme.titleSmall)),
            IconButton(
              key: Key('rremove-window-$i'),
              tooltip: l.offerWindowRemove,
              icon: const Icon(Icons.delete_outline),
              onPressed: _busy ? null : () => setState(() {
                _dirty = true;
                _windows.removeAt(i);
                _errors = {};
              }),
            ),
          ]),
          Wrap(spacing: 8, runSpacing: 4, children: [
            ActionChip(
              key: Key('rwindow-$i-date'),
              avatar: const Icon(Icons.event_outlined, size: 18),
              label: Text(formatShortDate(w.date, lang)),
              onPressed: _busy ? null : () async {
                final d = await _pickDate(w.date, last: _neededBy);
                if (d != null && mounted) setState(() => _windows[i] = OfferWindow(date: d, start: w.start, end: w.end));
              },
            ),
            ActionChip(key: Key('rwindow-$i-start'), label: Text('${l.offerWindowStart} ${w.start}'), onPressed: _busy ? null : () => pickTime(true)),
            ActionChip(key: Key('rwindow-$i-end'), label: Text('${l.offerWindowEnd} ${w.end}'), onPressed: _busy ? null : () => pickTime(false)),
          ]),
          if (error != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 4),
              child: Text(error, key: Key('rwindow-$i-error'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return UnsavedGuard(
      dirty: _dirty && !_busy,
      child: Scaffold(
        appBar: AppBar(title: Text(_editing ? l.requestEditTitle : l.requestNew, key: const Key('request-form-title'))),
        body: SafeArea(
          child: StateView(
            loading: _loading,
            error: _loadError,
            onRetry: _load,
            child: FormScroll(children: [
              if (_editing) ...[
                Card(
                  color: theme.colorScheme.secondaryContainer,
                  child: Padding(padding: const EdgeInsets.all(12), child: Text(l.requestEditWarning, key: const Key('request-edit-warning'))),
                ),
                if (_locked)
                  Padding(padding: const EdgeInsets.only(top: 8), child: Text(l.requestLockedNote, key: const Key('locked-note'))),
                const SizedBox(height: 12),
              ],
              if (_error != null) ...[ErrorBanner(message: _error!), const SizedBox(height: 12)],
              AppTextField(entry: _kit.field('item_name'), controller: _item, label: l.requestItemNameOptional, maxLength: 100,
                  enabled: !_locked, serverError: _msg('item_name')),
              const SizedBox(height: 12),
              DropdownButtonFormField<OfferCategory>(
                key: const Key('request-category'),
                initialValue: _category,
                isExpanded: true,
                decoration: InputDecoration(labelText: l.offerCategory, errorText: _msg('category')),
                items: [for (final c in OfferCategory.values) DropdownMenuItem(value: c, child: Text(l.offerCategoryName(c)))],
                onChanged: _busy || _locked ? null : (c) => setState(() {
                  _dirty = true;
                  _category = c;
                }),
              ),
              const SizedBox(height: 12),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: AppTextField(entry: _kit.field('quantity'), controller: _quantity, label: l.offerQuantity,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true), normalizeDigitsInput: true, forceLtr: true,
                      serverError: _msg('quantity')),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<OfferUnit>(
                    key: const Key('request-unit'),
                    initialValue: _unit,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: l.offerUnit, errorText: _msg('unit')),
                    items: [for (final u in OfferUnit.values) DropdownMenuItem(value: u, child: Text(l.offerUnitName(u)))],
                    onChanged: _busy || _locked ? null : (u) => setState(() {
                      _dirty = true;
                      _unit = u;
                    }),
                  ),
                ),
              ]),
              const SizedBox(height: 16),
              Text(l.requestUrgency, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              SegmentedButton<Urgency>(
                key: const Key('request-urgency'),
                segments: [for (final u in Urgency.values) ButtonSegment(value: u, label: Text(l.urgencyName(u), key: Key('urgency-${u.api}')))],
                selected: {_urgency},
                onSelectionChanged: _busy ? null : (s) => setState(() {
                  _dirty = true;
                  _urgency = s.first;
                }),
              ),
              const SizedBox(height: 16),
              _dateField('request-needed-by', l.requestNeededBy, _neededBy, 'needed_by', () async {
                final d = await _pickDate(_neededBy);
                if (d != null && mounted) setState(() => _neededBy = d);
              }, helper: l.requestNeededByHint),
              _dateField('request-open-until', l.requestOpenUntil, _openUntil, 'open_until', () async {
                final d = await _pickDate(_openUntil, last: _neededBy);
                if (d != null && mounted) setState(() => _openUntil = d);
              }),
              AppTextField(entry: _kit.field('notes'), controller: _notes, label: l.offerNotes, maxLength: 500, maxLines: 4, serverError: _msg('notes')),
              const SizedBox(height: 16),
              Text(l.requestRequiredTitle, style: theme.textTheme.titleMedium),
              Text(l.requestRequiredHint, style: theme.textTheme.bodySmall),
              SwitchListTile(key: const Key('req-fridge'), contentPadding: EdgeInsets.zero, title: Text(l.handlingRefrigerated), value: _reqFridge,
                  onChanged: _busy ? null : (v) => setState(() { _dirty = true; _reqFridge = v; })),
              SwitchListTile(key: const Key('req-sealed'), contentPadding: EdgeInsets.zero, title: Text(l.handlingSealed), value: _reqSealed,
                  onChanged: _busy ? null : (v) => setState(() { _dirty = true; _reqSealed = v; })),
              SwitchListTile(key: const Key('req-car'), contentPadding: EdgeInsets.zero, title: Text(l.handlingFitsCar), value: _reqCar,
                  onChanged: _busy ? null : (v) => setState(() { _dirty = true; _reqCar = v; })),
              const SizedBox(height: 8),
              Text(l.requestLocation, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              AppTextField(entry: _kit.field('address_text'), controller: _address, label: l.requestAddress, maxLength: 200,
                  helper: l.offerPickupHint, serverError: _msg('address_text')),
              const SizedBox(height: 8),
              LocationPickField(
                label: l.requestLocation,
                value: _pin,
                errorCode: _errors.containsKey('latitude') ? 'LOCATION_REQUIRED' : null,
                onChanged: (p) => setState(() {
                  _dirty = true;
                  _pin = p;
                }),
              ),
              const SizedBox(height: 16),
              Text(l.offerWindows, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              for (var i = 0; i < _windows.length; i++) _windowTile(i),
              if (_msg('collection_windows') != null)
                Text(_msg('collection_windows')!, key: const Key('rwindows-error'), style: TextStyle(color: theme.colorScheme.error)),
              if (_windows.length < 10)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton.icon(
                    key: const Key('radd-window'),
                    onPressed: _busy ? null : () async {
                      final d = await _pickDate(null, last: _neededBy);
                      if (d == null || !mounted) return;
                      setState(() {
                        _dirty = true;
                        _windows = [..._windows, OfferWindow(date: d, start: '10:00', end: '12:00')];
                      });
                    },
                    icon: const Icon(Icons.add),
                    label: Text(l.offerWindowAdd),
                  ),
                ),
              const SizedBox(height: 24),
              BusyButton(key: const Key('request-submit'), label: _editing ? l.offerSave : l.requestPublish, busy: _busy, onPressed: _submit),
            ]),
          ),
        ),
      ),
    );
  }
}
