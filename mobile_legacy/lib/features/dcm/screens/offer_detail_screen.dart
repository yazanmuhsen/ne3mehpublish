import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../ovam/providers/pickers.dart';
import '../../ovam/widgets/admin_dialogs.dart';
import '../data/models.dart';
import '../providers/dcm_providers.dart';
import '../widgets/offer_labels.dart';
import '../widgets/status_chip.dart';
import 'my_offers_screen.dart' show formatQuantity;

/// D3 Offer detail (owner) and D6 administrator view (PFR-DCM-01): fields, windows, photos,
/// effective status, open-proposal count, allowed actions; history behind a button.
class OfferDetailScreen extends ConsumerStatefulWidget {
  const OfferDetailScreen({super.key, required this.id, this.admin = false});

  final String id;
  final bool admin;

  @override
  ConsumerState<OfferDetailScreen> createState() => _OfferDetailScreenState();
}

class _OfferDetailScreenState extends ConsumerState<OfferDetailScreen> {
  Offer? _offer;
  bool _loading = true;
  String? _error;
  bool _photoBusy = false;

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
      final o = await ref.read(offerRepositoryProvider).get(widget.id);
      if (mounted) setState(() => _offer = o);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit() async {
    final saved = await context.push<bool>('/offers/${widget.id}/edit');
    if (saved == true && mounted) await _load();
  }

  Future<void> _cancel() async {
    final l = AppLocalizations.of(context);
    final o = _offer!;
    final done = await showReasonDialog(
      context,
      title: l.offerCancelTitle,
      warning: o.status == OfferStatus.matched ? l.offerCancelMatchedWarning : l.offerCancelWarning,
      reasonRequired: false,
      confirmLabel: l.offerCancelAction,
      onConfirm: (reason) async {
        final r = await ref.read(offerRepositoryProvider).cancel(o.id, reason: reason);
        if (mounted) setState(() => _offer = r.offer);
      },
    );
    if (done && mounted) showToast(context, l.offerCancelled);
  }

  Future<void> _addPhoto() async {
    final l = AppLocalizations.of(context);
    final file = await ref.read(filePickerProvider)(allowPdf: false);
    if (file == null || !mounted) return;
    setState(() => _photoBusy = true);
    try {
      await ref.read(offerRepositoryProvider).addPhoto(widget.id, file);
      if (!mounted) return;
      showToast(context, l.offerPhotoAdded);
      await _load();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.code == 'PHOTO_LIMIT_REACHED' ? l.errorPhotoLimit : errorMessage(l, e.code, types: 'JPG, PNG'));
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  Future<void> _removePhoto(OfferPhoto p) async {
    final l = AppLocalizations.of(context);
    if (!await confirmDialog(context, message: l.offerPhotoRemoveConfirm, action: l.offerRemovePhoto)) return;
    setState(() => _photoBusy = true);
    try {
      await ref.read(offerRepositoryProvider).removePhoto(widget.id, p.id);
      if (mounted) await _load();
    } on ApiException catch (e) {
      if (mounted) showToast(context, apiErrorMessage(l, e));
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final o = _offer;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.admin ? l.offerAdminTitle : l.offerDetailTitle),
        actions: [
          if (o != null)
            IconButton(
              key: const Key('offer-history'),
              tooltip: l.offerHistory,
              icon: const Icon(Icons.history),
              onPressed: () => context.push(widget.admin ? '/admin/offers/${o.id}/history' : '/offers/${o.id}/history'),
            ),
        ],
      ),
      body: SafeArea(
        child: StateView(
          loading: _loading && o == null,
          error: o == null ? _error : null,
          onRetry: _load,
          child: o == null
              ? const SizedBox.shrink()
              : RefreshIndicator(
                  onRefresh: _load,
                  child: FormScroll(children: [
                    Row(children: [
                      Expanded(child: Text(o.itemName, style: theme.textTheme.headlineSmall, key: const Key('offer-item-name'))),
                      OfferStatusChip(status: o.status),
                    ]),
                    if (o.status == OfferStatus.expired) ...[
                      const SizedBox(height: 8),
                      Text(l.offerExpiredNote, key: const Key('expired-note'), style: TextStyle(color: theme.colorScheme.error)),
                    ],
                    const SizedBox(height: 12),
                    InfoRow(label: l.offerCategory, value: l.offerCategoryName(o.category)),
                    InfoRow(label: l.offerQuantity, value: '${formatQuantity(o.quantity, lang)} ${l.offerUnitName(o.unit)}', ltr: false),
                    if (o.expiryDate != null) InfoRow(label: l.offerExpiry, value: formatLongDate(o.expiryDate!, lang)),
                    InfoRow(label: l.offerAvailabilityStart, value: formatLongDate(o.availabilityStart, lang)),
                    InfoRow(label: l.offerAvailabilityEnd, value: formatLongDate(o.availabilityEnd, lang)),
                    if (o.notes != null) InfoRow(label: l.offerNotes, value: o.notes!),
                    InfoRow(label: l.handlingRefrigerated, value: l.answer(o.handling.refrigerated)),
                    InfoRow(label: l.handlingSealed, value: l.answer(o.handling.sealedPackaging)),
                    InfoRow(label: l.handlingFitsCar, value: l.answer(o.handling.fitsPassengerCar)),
                    if (o.pickupAddress != null) InfoRow(label: l.offerPickupAddress, value: o.pickupAddress!),
                    if (o.pendingProposals != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(l.offerOpenProposals('${o.pendingProposals}'), key: const Key('open-proposals')),
                      ),
                    // Module 2.5: the offer's ranked proposals (owner) or all its proposals (administrators).
                    if (o.status != OfferStatus.draft)
                      TextButton.icon(
                        key: const Key('see-proposals'),
                        onPressed: () => context.push(widget.admin ? '/admin/matches?offer_id=${o.id}' : '/offers/${o.id}/matches'),
                        icon: const Icon(Icons.handshake_outlined),
                        label: Text(l.seeProposals),
                      ),
                    const SizedBox(height: 12),
                    Text(l.offerWindows, style: theme.textTheme.titleMedium),
                    for (final w in o.windows)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.schedule),
                        title: Text(formatLongDate(w.date, lang)),
                        subtitle: Text('${w.start} – ${w.end}', textDirection: TextDirection.ltr),
                      ),
                    const SizedBox(height: 12),
                    Text(l.offerPhotos('${o.photos.length}'), style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final p in o.photos)
                        _PhotoThumb(
                          key: Key('photo-${p.id}'),
                          photo: p,
                          onRemove: o.can(OfferAction.removePhoto) && !_photoBusy ? () => _removePhoto(p) : null,
                        ),
                      if (o.can(OfferAction.addPhoto) && o.photos.length < 5)
                        OutlinedButton.icon(
                          key: const Key('add-photo'),
                          onPressed: _photoBusy ? null : _addPhoto,
                          icon: _photoBusy ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.add_a_photo_outlined),
                          label: Text(l.offerAddPhoto),
                        ),
                    ]),
                    const SizedBox(height: 24),
                    if (o.can(OfferAction.edit))
                      FilledButton.icon(key: const Key('offer-edit'), onPressed: _edit, icon: const Icon(Icons.edit_outlined), label: Text(l.offerEditAction)),
                    if (o.can(OfferAction.cancel)) ...[
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        key: const Key('offer-cancel'),
                        onPressed: _cancel,
                        icon: const Icon(Icons.cancel_outlined),
                        label: Text(l.offerCancelAction),
                        style: OutlinedButton.styleFrom(foregroundColor: theme.colorScheme.error),
                      ),
                    ],
                  ]),
                ),
        ),
      ),
    );
  }
}

/// A photo loaded through the authenticated endpoint, with a remove button for the owner.
class _PhotoThumb extends ConsumerStatefulWidget {
  const _PhotoThumb({super.key, required this.photo, this.onRemove});

  final OfferPhoto photo;
  final VoidCallback? onRemove;

  @override
  ConsumerState<_PhotoThumb> createState() => _PhotoThumbState();
}

class _PhotoThumbState extends ConsumerState<_PhotoThumb> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      try {
        final f = await ref.read(offerRepositoryProvider).photo(widget.photo.url);
        if (mounted) setState(() => _bytes = f.bytes);
      } on ApiException {
        // A missing image shows the placeholder.
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Stack(children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 96,
          height: 96,
          color: scheme.surfaceContainerHighest,
          child: _bytes == null
              ? const Icon(Icons.image_outlined)
              : Image.memory(_bytes!, fit: BoxFit.cover, errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined)),
        ),
      ),
      if (widget.onRemove != null)
        PositionedDirectional(
          top: 0,
          end: 0,
          child: IconButton.filledTonal(
            key: Key('remove-photo-${widget.photo.id}'),
            tooltip: l.offerRemovePhoto,
            iconSize: 18,
            onPressed: widget.onRemove,
            icon: const Icon(Icons.close),
          ),
        ),
    ]);
  }
}
