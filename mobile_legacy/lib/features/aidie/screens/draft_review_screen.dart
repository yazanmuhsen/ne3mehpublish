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
import '../../dcm/data/offer_rules.dart';
import '../../dcm/providers/dcm_providers.dart';
import '../../dcm/widgets/offer_labels.dart';
import '../../ovam/providers/pickers.dart';
import '../../ovam/widgets/pick_fields.dart';
import '../data/models.dart';
import '../providers/aidie_providers.dart';
import '../widgets/aidie_labels.dart';

/// A4 — Review one Draft beside the original description (FR-AIDIE-03/04/06).
/// AI-filled fields show "Suggested by AI" until changed; an empty field needed for confirmation
/// shows its fixed clarification question; Confirm (after a dialog) applies every 2.2 creation rule.
class DraftReviewScreen extends ConsumerStatefulWidget {
  const DraftReviewScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<DraftReviewScreen> createState() => _DraftReviewScreenState();
}

class _DraftReviewScreenState extends ConsumerState<DraftReviewScreen> {
  final _kit = FormKit();
  final _item = TextEditingController();
  final _quantity = TextEditingController();
  final _notes = TextEditingController();
  final _address = TextEditingController();

  OfferCategory? _category;
  OfferUnit? _unit;
  DateTime? _expiry, _start, _end;
  GeoPoint? _pin;
  bool? _refrigerated, _sealed, _fitsCar;
  List<OfferWindow> _windows = [];

  DraftDetail? _detail;
  bool _loading = true;
  String? _loadError;
  bool _busy = false;
  bool _dirty = false;
  String? _error;
  Map<String, String> _errors = {};

  Draft? get _draft => _detail?.draft;

  @override
  void initState() {
    super.initState();
    for (final c in [_item, _quantity, _notes, _address]) {
      c.addListener(() => setState(() => _dirty = true));
    }
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _kit.dispose();
    for (final c in [_item, _quantity, _notes, _address]) {
      c.dispose();
    }
    super.dispose();
  }

  static String _plainQty(String? q) => q == null ? '' : (q.endsWith('.00') ? q.substring(0, q.length - 3) : q);

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final d = await ref.read(extractionRepositoryProvider).draft(widget.id);
      if (!mounted) return;
      _fill(d);
    } on ApiException catch (e) {
      if (mounted) setState(() => _loadError = apiErrorMessage(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _fill(DraftDetail d) {
    final x = d.draft;
    setState(() {
      _detail = d;
      _item.text = x.itemName ?? '';
      _quantity.text = _plainQty(x.quantity);
      _notes.text = x.notes ?? '';
      _category = x.category;
      _unit = x.unit;
      _expiry = x.expiryDate;
      _start = x.availabilityStart;
      _end = x.availabilityEnd;
      _refrigerated = x.handling.refrigerated;
      _sealed = x.handling.sealedPackaging;
      _fitsCar = x.handling.fitsPassengerCar;
      _windows = List.of(x.windows);
      // The pickup is never taken from the AI (FR-AIDIE-02); the profile prefills it (Part I §5).
      final auth = ref.read(authControllerProvider);
      final account = auth is SignedIn ? auth.account : null;
      _address.text = x.pickupAddress ?? account?.addressText ?? '';
      _pin = x.pickupLatitude != null
          ? GeoPoint(x.pickupLatitude!, x.pickupLongitude!)
          : (account?.latitude != null && account?.longitude != null ? GeoPoint(account!.latitude!, account.longitude!) : null);
      _errors = {};
      _error = null;
      _dirty = false;
    });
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

  /// The current value of an AI field equals what the Draft holds (so its hint still applies).
  bool _unchanged(String field) {
    final d = _draft!;
    return switch (field) {
      'item_name' => _item.text.trim() == (d.itemName ?? ''),
      'quantity' => _quantity.text.trim() == _plainQty(d.quantity),
      'unit' => _unit == d.unit,
      'category' => _category == d.category,
      'expiry_date' => _expiry == d.expiryDate,
      'notes' => _notes.text.trim() == (d.notes ?? ''),
      _ => true,
    };
  }

  bool _empty(String field) => switch (field) {
    'item_name' => _item.text.trim().isEmpty,
    'quantity' => _quantity.text.trim().isEmpty,
    'unit' => _unit == null,
    'category' => _category == null,
    'expiry_date' => _expiry == null,
    _ => false,
  };

  /// The "Suggested by AI" mark, or the clarification question for an empty needed field.
  Widget _aiNote(String field) {
    final hint = _draft?.hints[field];
    if (hint == FieldHint.aiFilled && _unchanged(field)) {
      return Padding(padding: const EdgeInsetsDirectional.only(top: 4), child: AiSuggestedChip(key: Key('ai-$field')));
    }
    final needed = field != 'notes' && (field != 'expiry_date' || (_category?.isFood ?? false));
    final question = needed && _empty(field) ? AppLocalizations.of(context).clarification(field, hint) : null;
    if (question == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.help_outline, size: 18, color: Theme.of(context).colorScheme.tertiary),
        const SizedBox(width: 6),
        Expanded(child: Text(question, key: Key('ask-$field'))),
      ]),
    );
  }

  Future<void> _save() async {
    final l = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _errors = {};
      _error = null;
    });
    try {
      final saved = await ref.read(extractionRepositoryProvider).save(widget.id, expectedVersion: _draft!.version, input: _input);
      if (!mounted) return;
      _fill(DraftDetail(draft: saved, description: _detail!.description, moreItemsFound: _detail!.moreItemsFound));
      showToast(context, l.draftSaved);
    } on ApiException catch (e) {
      if (mounted) await _handle(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm() async {
    final l = AppLocalizations.of(context);
    final input = _input;
    final errors = validateOffer(input, nowUtc: ref.read(offerNowProvider)());
    setState(() {
      _errors = errors;
      _error = null;
    });
    if (errors.isNotEmpty) return; // the Draft stays as it is; each field says why
    if (!await confirmDialog(context, message: l.draftConfirmMessage, action: l.draftConfirm) || !mounted) return;
    setState(() => _busy = true);
    try {
      final offer = await ref.read(extractionRepositoryProvider).confirm(widget.id, expectedVersion: _draft!.version, input: input);
      if (!mounted) return;
      _dirty = false;
      showToast(context, l.draftConfirmed);
      context.pushReplacement('/offers/${offer.id}');
    } on ApiException catch (e) {
      if (mounted) await _handle(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final l = AppLocalizations.of(context);
    if (!await confirmDialog(context, message: l.draftDeleteConfirm, action: l.draftDelete) || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(extractionRepositoryProvider).deleteDraft(widget.id);
      if (!mounted) return;
      _dirty = false;
      showToast(context, l.draftDeleted);
      context.pop(true);
    } on ApiException catch (e) {
      if (mounted) await _handle(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handle(ApiException e) async {
    final l = AppLocalizations.of(context);
    if (e.code == 'VALIDATION_ERROR' && e.fields.isNotEmpty) {
      setState(() => _errors = {for (final f in e.fields) f.field: f.code});
    } else if (e.code == 'OFFER_CHANGED') {
      setState(() => _busy = false);
      if (await confirmDialog(context, message: l.errorOfferChanged, action: l.offerReload) && mounted) await _load();
    } else {
      setState(() => _error = apiErrorMessage(l, e));
    }
  }

  Future<DateTime?> _pickDate(DateTime? current, {DateTime? first, DateTime? last}) {
    final today = ammanNow(ref.read(offerNowProvider)()).today;
    final f = first ?? today.subtract(const Duration(days: 365));
    final lastDay = last ?? today.add(const Duration(days: 730));
    var initial = current ?? today;
    if (initial.isBefore(f)) initial = f;
    if (initial.isAfter(lastDay)) initial = lastDay;
    return ref.read(datePickerProvider)(context, initial: initial, first: f, last: lastDay);
  }

  String? _msg(String path) {
    final code = _errors[path];
    return code == null ? null : AppLocalizations.of(context).offerFieldMessage(path, code);
  }

  Widget _dateField(String key, String label, DateTime? value, String path, Future<void> Function() onTap) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return InkWell(
      key: Key(key),
      onTap: _busy ? null : onTap,
      child: InputDecorator(
        decoration: InputDecoration(labelText: label, errorText: _msg(path), errorMaxLines: 3, suffixIcon: const Icon(Icons.calendar_today_outlined)),
        child: Text(value == null ? l.offerChooseDate : formatLongDate(value, lang)),
      ),
    );
  }

  Widget _answerRow(String key, String label, bool? value, ValueChanged<bool?> onChanged) {
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label),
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
      key: Key('dwindow-$i'),
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 4, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(l.offerWindowLabel('${i + 1}'), style: Theme.of(context).textTheme.titleSmall)),
            IconButton(
              tooltip: l.offerWindowRemove,
              icon: const Icon(Icons.delete_outline),
              onPressed: _busy ? null : () => setState(() {
                _dirty = true;
                _windows.removeAt(i);
              }),
            ),
          ]),
          Wrap(spacing: 8, runSpacing: 4, children: [
            ActionChip(
              avatar: const Icon(Icons.event_outlined, size: 18),
              label: Text(formatShortDate(w.date, lang)),
              onPressed: _busy ? null : () async {
                final d = await _pickDate(w.date, first: _start, last: _end);
                if (d != null && mounted) setState(() => _windows[i] = OfferWindow(date: d, start: w.start, end: w.end));
              },
            ),
            ActionChip(label: Text('${l.offerWindowStart} ${w.start}'), onPressed: _busy ? null : () => pickTime(true)),
            ActionChip(label: Text('${l.offerWindowEnd} ${w.end}'), onPressed: _busy ? null : () => pickTime(false)),
          ]),
          if (error != null) Text(error, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final d = _detail;
    final showExpiry = _category == null || _category!.isFood; // BR-AIDIE-06: expiry for food or an empty category
    return UnsavedGuard(
      dirty: _dirty && !_busy,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l.draftReviewTitle, key: const Key('draft-title')),
          actions: [
            if (d != null)
              IconButton(key: const Key('draft-delete'), tooltip: l.draftDelete, icon: const Icon(Icons.delete_outline), onPressed: _busy ? null : _delete),
          ],
        ),
        body: SafeArea(
          child: StateView(
            loading: _loading && d == null,
            error: d == null ? _loadError : null,
            onRetry: _load,
            child: d == null
                ? const SizedBox.shrink()
                : FormScroll(children: [
                    Text(l.draftOriginal, style: theme.textTheme.titleSmall),
                    Card(
                      color: theme.colorScheme.surfaceContainerHigh,
                      child: Padding(padding: const EdgeInsets.all(12), child: Text(d.description, key: const Key('draft-description'))),
                    ),
                    if (d.moreItemsFound)
                      Padding(padding: const EdgeInsets.only(top: 8), child: Text(l.moreItemsFound, key: const Key('draft-more-items'))),
                    const SizedBox(height: 16),
                    if (_error != null) ...[ErrorBanner(message: _error!), const SizedBox(height: 12)],
                    AppTextField(entry: _kit.field('item_name'), controller: _item, label: l.offerItemName, maxLength: 100, serverError: _msg('item_name')),
                    _aiNote('item_name'),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<OfferCategory>(
                      key: const Key('draft-category'),
                      initialValue: _category,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: l.offerCategory, errorText: _msg('category')),
                      items: [for (final c in OfferCategory.values) DropdownMenuItem(value: c, child: Text(l.offerCategoryName(c)))],
                      onChanged: _busy ? null : (c) => setState(() {
                        _dirty = true;
                        _category = c;
                      }),
                    ),
                    _aiNote('category'),
                    const SizedBox(height: 12),
                    AppTextField(
                      entry: _kit.field('quantity'),
                      controller: _quantity,
                      label: l.offerQuantity,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      normalizeDigitsInput: true,
                      forceLtr: true,
                      serverError: _msg('quantity'),
                    ),
                    _aiNote('quantity'),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<OfferUnit>(
                      key: const Key('draft-unit'),
                      initialValue: _unit,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: l.offerUnit, errorText: _msg('unit')),
                      items: [for (final u in OfferUnit.values) DropdownMenuItem(value: u, child: Text(l.offerUnitName(u)))],
                      onChanged: _busy ? null : (u) => setState(() {
                        _dirty = true;
                        _unit = u;
                      }),
                    ),
                    _aiNote('unit'),
                    const SizedBox(height: 12),
                    if (showExpiry) ...[
                      _dateField('draft-expiry', l.offerExpiry, _expiry, 'expiry_date', () async {
                        final x = await _pickDate(_expiry);
                        if (x != null && mounted) {
                          setState(() {
                            _dirty = true;
                            _expiry = x;
                          });
                        }
                      }),
                      _aiNote('expiry_date'),
                      const SizedBox(height: 12),
                    ],
                    AppTextField(entry: _kit.field('notes'), controller: _notes, label: l.offerNotes, maxLength: 500, maxLines: 3, serverError: _msg('notes')),
                    _aiNote('notes'),
                    const SizedBox(height: 12),
                    _dateField('draft-start', l.offerAvailabilityStart, _start, 'availability_start', () async {
                      final x = await _pickDate(_start);
                      if (x != null && mounted) setState(() => _start = x);
                    }),
                    const SizedBox(height: 12),
                    _dateField('draft-end', l.offerAvailabilityEnd, _end, 'availability_end', () async {
                      final x = await _pickDate(_end, first: _start);
                      if (x != null && mounted) setState(() => _end = x);
                    }),
                    const SizedBox(height: 16),
                    Text(l.offerHandlingTitle, style: theme.textTheme.titleMedium),
                    _answerRow('dhandling-refrigerated', l.handlingRefrigerated, _refrigerated, (v) => _refrigerated = v),
                    _answerRow('dhandling-sealed', l.handlingSealed, _sealed, (v) => _sealed = v),
                    _answerRow('dhandling-car', l.handlingFitsCar, _fitsCar, (v) => _fitsCar = v),
                    const SizedBox(height: 8),
                    Text(l.offerPickup, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    AppTextField(entry: _kit.field('pickup_address_text'), controller: _address, label: l.offerPickupAddress, maxLength: 200,
                        serverError: _msg('pickup_address_text')),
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
                    const SizedBox(height: 8),
                    for (var i = 0; i < _windows.length; i++) _windowTile(i),
                    if (_msg('collection_windows') != null)
                      Text(_msg('collection_windows')!, key: const Key('dwindows-error'), style: TextStyle(color: theme.colorScheme.error)),
                    if (_windows.length < 10)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: OutlinedButton.icon(
                          key: const Key('dadd-window'),
                          onPressed: _busy ? null : () async {
                            final x = await _pickDate(_start ?? _end, first: _start, last: _end);
                            if (x == null || !mounted) return;
                            setState(() {
                              _dirty = true;
                              _windows = [..._windows, OfferWindow(date: x, start: '10:00', end: '12:00')];
                            });
                          },
                          icon: const Icon(Icons.add),
                          label: Text(l.offerWindowAdd),
                        ),
                      ),
                    const SizedBox(height: 24),
                    BusyButton(key: const Key('draft-confirm'), label: l.draftConfirm, busy: _busy, onPressed: _confirm),
                    const SizedBox(height: 8),
                    OutlinedButton(key: const Key('draft-save'), onPressed: _busy ? null : _save, child: Text(l.draftSave)),
                  ]),
          ),
        ),
      ),
    );
  }
}
