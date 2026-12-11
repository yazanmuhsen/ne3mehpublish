import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/providers/auth_controller.dart';
import '../../ovam/providers/pickers.dart';
import '../../ovam/widgets/pick_fields.dart';
import '../data/models.dart';
import '../data/offer_rules.dart';
import '../providers/dcm_providers.dart';
import '../widgets/offer_labels.dart';

/// D2 — Create or edit an offer (FR-DCM-01..04). [offerId] null = create.
class OfferFormScreen extends ConsumerStatefulWidget {
  const OfferFormScreen({super.key, this.offerId});

  final String? offerId;

  @override
  ConsumerState<OfferFormScreen> createState() => _OfferFormScreenState();
}

class _OfferFormScreenState extends ConsumerState<OfferFormScreen> {
  final _kit = FormKit();
  final _item = TextEditingController();
  final _quantity = TextEditingController();
  final _notes = TextEditingController();
  final _address = TextEditingController();
  final _crid = newClientRequestId(); // one per form: a retried submit returns the same offer (GR-08)

  OfferCategory? _category;
  OfferUnit? _unit;
  DateTime? _expiry, _start, _end;
  GeoPoint? _pin;
  bool? _refrigerated, _sealed, _fitsCar;
  List<OfferWindow> _windows = [];

  Offer? _original;
  bool _loading = false;
  String? _loadError;
  bool _busy = false;
  bool _dirty = false;
  String? _error;
  Map<String, String> _errors = {};

  bool get _editing => widget.offerId != null;

  @override
  void initState() {
    super.initState();
    for (final c in [_item, _quantity, _notes, _address]) {
      c.addListener(_touch);
    }
    if (_editing) {
      Future.microtask(_load);
    } else {
      final auth = ref.read(authControllerProvider);
      if (auth is SignedIn) {
        _address.text = auth.account.addressText ?? '';
        final a = auth.account;
        if (a.latitude != null && a.longitude != null) _pin = GeoPoint(a.latitude!, a.longitude!);
      }
      _dirty = false;
    }
  }

  void _touch() => _dirty = true;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final o = await ref.read(offerRepositoryProvider).get(widget.offerId!);
      if (!mounted) return;
      setState(() {
        _original = o;
        _item.text = o.itemName;
        _quantity.text = o.quantity.endsWith('.00') ? o.quantity.substring(0, o.quantity.length - 3) : o.quantity;
        _notes.text = o.notes ?? '';
        _address.text = o.pickupAddress ?? '';
        _category = o.category;
        _unit = o.unit;
        _expiry = o.expiryDate;
        _start = o.availabilityStart;
        _end = o.availabilityEnd;
        _pin = o.pickupLatitude == null ? null : GeoPoint(o.pickupLatitude!, o.pickupLongitude!);
        _refrigerated = o.handling.refrigerated;
        _sealed = o.handling.sealedPackaging;
        _fitsCar = o.handling.fitsPassengerCar;
        _windows = List.of(o.windows);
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

  OfferInput get _input => OfferInput(
    itemName: _item.text,
    category: _category,
    quantity: _quantity.text,
    unit: _unit,
    expiryDate: _expiry,
    availabilityStart: _start,
    availabilityEnd: _end,
    notes: _notes.text,
    pickupAddress: _address.text,
    pickupLatitude: _pin?.latitude,
    pickupLongitude: _pin?.longitude,
    handling: OfferHandling(refrigerated: _refrigerated, sealedPackaging: _sealed, fitsPassengerCar: _fitsCar),
    windows: _windows,
  );

  Future<void> _submit() async {
    final l = AppLocalizations.of(context);
    final input = _input;
    final now = ref.read(offerNowProvider)();
    final errors = validateOffer(input, nowUtc: now, existingWindows: _original?.windows ?? const [], storedStart: _original?.availabilityStart);
    setState(() {
      _errors = errors;
      _error = null;
    });
    if (errors.isNotEmpty) return; // nothing is sent while a field is invalid (G10)
    setState(() => _busy = true);
    final repo = ref.read(offerRepositoryProvider);
    try {
      if (_editing) {
        final r = await repo.update(_original!.id, expectedVersion: _original!.version, input: input);
        if (!mounted) return;
        _dirty = false;
        final changed = r.offer.version != _original!.version;
        showToast(context, !changed
            ? l.offerNoChanges
            : (r.cancelledProposals > 0 ? l.offerSavedProposalsCancelled('${r.cancelledProposals}') : l.offerSaved));
        context.pop(true);
      } else {
        final o = await repo.create(input, clientRequestId: _crid);
        if (!mounted) return;
        _dirty = false;
        showToast(context, l.offerCreated); // FR-DCM-01: a confirmation message
        context.pushReplacement('/offers/${o.id}');
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'VALIDATION_ERROR' && e.fields.isNotEmpty) {
        setState(() => _errors = {for (final f in e.fields) f.field: f.code});
      } else if (e.code == 'OFFER_CHANGED') {
        setState(() => _busy = false); // the request is over; the dialog decides what happens next
        await _changedElsewhere();
      } else {
        setState(() => _error = e.code == 'INVALID_STATUS' ? l.errorInvalidStatus : apiErrorMessage(l, e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changedElsewhere() async {
    final l = AppLocalizations.of(context);
    final reload = await confirmDialog(context, message: l.errorOfferChanged, action: l.offerReload);
    if (reload && mounted) await _load();
  }

  Future<DateTime?> _pickDate(DateTime? current, {DateTime? first, DateTime? last}) {
    final today = ammanNow(ref.read(offerNowProvider)()).today;
    final f = first ?? today.subtract(const Duration(days: 365));
    final lastDay = last ?? today.add(const Duration(days: 730));
    var initial = current ?? (today.isBefore(f) ? f : today);
    if (initial.isBefore(f)) initial = f;
    if (initial.isAfter(lastDay)) initial = lastDay;
    return ref.read(datePickerProvider)(context, initial: initial, first: f, last: lastDay);
  }

  String? _msg(String path) {
    final code = _errors[path];
    if (code == null) return null;
    final l = AppLocalizations.of(context);
    if (path == 'quantity' && code == 'INVALID_FORMAT' && (_unit?.whole ?? false) && _quantity.text.contains('.')) {
      return l.fieldQuantityWhole;
    }
    if (path == 'availability_end') {
      final afterExpiry = (_category?.isFood ?? false) && _expiry != null && _end != null && _start != null && _start!.isBefore(_end!);
      return l.offerEndMessage(code, afterExpiry: afterExpiry);
    }
    return l.offerFieldMessage(path, code);
  }

  Widget _dateField(String key, String label, DateTime? value, Future<void> Function() onTap, String path) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        key: Key(key),
        onTap: _busy ? null : onTap,
        child: InputDecorator(
          decoration: InputDecoration(labelText: label, errorText: _msg(path), errorMaxLines: 3, suffixIcon: const Icon(Icons.calendar_today_outlined)),
          child: Text(value == null ? l.offerChooseDate : formatLongDate(value, lang)),
        ),
      ),
    );
  }

  Widget _answerRow(String key, String label, bool? value, ValueChanged<bool?> onChanged) {
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label),
        const SizedBox(height: 4),
        Wrap(spacing: 8, children: [
          for (final (v, text, suffix) in [(true, l.answerYes, 'yes'), (false, l.answerNo, 'no'), (null, l.answerUnset, 'unset')])
            ChoiceChip(
              key: Key('$key-$suffix'),
              label: Text(text),
              selected: value == v,
              onSelected: _busy ? null : (_) => setState(() {
                _dirty = true;
                onChanged(v);
              }),
            ),
        ]),
      ]),
    );
  }

  Widget _windowTile(int i) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final w = _windows[i];
    final path = 'collection_windows[$i]';
    final error = _msg(path) ?? _msg('$path.date') ?? _msg('$path.end_time') ?? _msg('$path.start_time');
    Future<void> pickTime(bool start) async {
      final t = await ref.read(timePickerProvider)(context, initial: start ? w.start : w.end);
      if (t == null || !mounted) return;
      setState(() {
        _dirty = true;
        _windows[i] = OfferWindow(date: w.date, start: start ? t : w.start, end: start ? w.end : t);
      });
    }

    return Card(
      key: Key('window-$i'),
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 4, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(l.offerWindowLabel('${i + 1}'), style: Theme.of(context).textTheme.titleSmall)),
            IconButton(
              key: Key('remove-window-$i'),
              tooltip: l.offerWindowRemove,
              icon: const Icon(Icons.delete_outline),
              onPressed: _busy ? null : () => setState(() {
                _dirty = true;
                _windows.removeAt(i);
                _errors = {};
              }),
            ),
          ]),
          Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            ActionChip(
              key: Key('window-$i-date'),
              avatar: const Icon(Icons.event_outlined, size: 18),
              label: Text(formatShortDate(w.date, lang)),
              onPressed: _busy ? null : () async {
                final d = await _pickDate(w.date, first: _start, last: _end);
                if (d != null && mounted) {
                  setState(() {
                    _dirty = true;
                    _windows[i] = OfferWindow(date: d, start: w.start, end: w.end);
                  });
                }
              },
            ),
            ActionChip(key: Key('window-$i-start'), label: Text('${l.offerWindowStart} ${w.start}'), onPressed: _busy ? null : () => pickTime(true)),
            ActionChip(key: Key('window-$i-end'), label: Text('${l.offerWindowEnd} ${w.end}'), onPressed: _busy ? null : () => pickTime(false)),
          ]),
          if (error != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 4),
              child: Text(error, key: Key('window-$i-error'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final food = _category?.isFood ?? false;

    return UnsavedGuard(
      dirty: _dirty && !_busy,
      child: Scaffold(
        appBar: AppBar(title: Text(_editing ? l.offerEditTitle : l.offerNew, key: const Key('offer-form-title'))),
        body: SafeArea(
          child: StateView(
            loading: _loading,
            error: _loadError,
            onRetry: _load,
            child: FormScroll(children: [
              if (_editing) ...[
                Card(
                  color: theme.colorScheme.secondaryContainer,
                  child: Padding(padding: const EdgeInsets.all(12), child: Text(l.offerEditWarning, key: const Key('edit-warning'))),
                ),
                const SizedBox(height: 12),
              ],
              if (_error != null) ...[ErrorBanner(message: _error!), const SizedBox(height: 12)],
              AppTextField(entry: _kit.field('item_name'), controller: _item, label: l.offerItemName, maxLength: 100, serverError: _msg('item_name')),
              const SizedBox(height: 12),
              DropdownButtonFormField<OfferCategory>(
                key: const Key('offer-category'),
                initialValue: _category,
                isExpanded: true,
                decoration: InputDecoration(labelText: l.offerCategory, errorText: _msg('category')),
                items: [for (final c in OfferCategory.values) DropdownMenuItem(value: c, child: Text(l.offerCategoryName(c)))],
                onChanged: _busy ? null : (c) => setState(() {
                  _dirty = true;
                  _category = c;
                }),
              ),
              const SizedBox(height: 12),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: AppTextField(
                    entry: _kit.field('quantity'),
                    controller: _quantity,
                    label: l.offerQuantity,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    normalizeDigitsInput: true,
                    forceLtr: true,
                    serverError: _msg('quantity'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<OfferUnit>(
                    key: const Key('offer-unit'),
                    initialValue: _unit,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: l.offerUnit, errorText: _msg('unit')),
                    items: [for (final u in OfferUnit.values) DropdownMenuItem(value: u, child: Text(l.offerUnitName(u)))],
                    onChanged: _busy ? null : (u) => setState(() {
                      _dirty = true;
                      _unit = u;
                    }),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              if (food)
                _dateField('offer-expiry', l.offerExpiry, _expiry, () async {
                  final d = await _pickDate(_expiry);
                  if (d != null && mounted) setState(() => _expiry = d);
                }, 'expiry_date'),
              _dateField('offer-start', l.offerAvailabilityStart, _start, () async {
                final d = await _pickDate(_start);
                if (d != null && mounted) setState(() => _start = d);
              }, 'availability_start'),
              _dateField('offer-end', l.offerAvailabilityEnd, _end, () async {
                final d = await _pickDate(_end, first: _start);
                if (d != null && mounted) setState(() => _end = d);
              }, 'availability_end'),
              AppTextField(entry: _kit.field('notes'), controller: _notes, label: l.offerNotes, maxLength: 500, maxLines: 4, serverError: _msg('notes')),
              const SizedBox(height: 16),
              Text(l.offerHandlingTitle, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              _answerRow('handling-refrigerated', l.handlingRefrigerated, _refrigerated, (v) => _refrigerated = v),
              _answerRow('handling-sealed', l.handlingSealed, _sealed, (v) => _sealed = v),
              _answerRow('handling-car', l.handlingFitsCar, _fitsCar, (v) => _fitsCar = v),
              const SizedBox(height: 8),
              Text(l.offerPickup, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              AppTextField(
                entry: _kit.field('pickup_address_text'),
                controller: _address,
                label: l.offerPickupAddress,
                maxLength: 200,
                helper: l.offerPickupHint,
                serverError: _msg('pickup_address_text'),
              ),
              const SizedBox(height: 8),
              LocationPickField(
                label: l.offerPickup,
                value: _pin,
                errorCode: _errors.containsKey('pickup_latitude') ? 'LOCATION_REQUIRED' : null,
                onChanged: (p) => setState(() {
                  _dirty = true;
                  _pin = p;
                }),
              ),
              const SizedBox(height: 16),
              Text(l.offerWindows, style: theme.textTheme.titleMedium),
              Text(l.offerWindowsHint, style: theme.textTheme.bodySmall),
              const SizedBox(height: 8),
              for (var i = 0; i < _windows.length; i++) _windowTile(i),
              if (_msg('collection_windows') != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(_msg('collection_windows')!, key: const Key('windows-error'), style: TextStyle(color: theme.colorScheme.error)),
                ),
              if (_windows.length < 10)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton.icon(
                    key: const Key('add-window'),
                    onPressed: _busy ? null : () async {
                      final d = await _pickDate(_start ?? _end, first: _start, last: _end);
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
              BusyButton(key: const Key('offer-submit'), label: _editing ? l.offerSave : l.offerPublish, busy: _busy, onPressed: _submit),
            ]),
          ),
        ),
      ),
    );
  }
}
