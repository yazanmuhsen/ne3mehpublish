import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../dcm/screens/my_offers_screen.dart' show formatQuantity;
import '../../dcm/widgets/offer_labels.dart';
import '../data/models.dart';
import '../providers/aidie_providers.dart';
import '../widgets/aidie_labels.dart';

/// One extraction: its description and state. Processing polls (SD §4); Failed offers Try again,
/// Discard and the manual form; No items found offers Discard and the manual form; Completed lists
/// its Drafts and published offers (FR-AIDIE-05/06, BR-AIDIE-03).
class ExtractionScreen extends ConsumerStatefulWidget {
  const ExtractionScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<ExtractionScreen> createState() => _ExtractionScreenState();
}

class _ExtractionScreenState extends ConsumerState<ExtractionScreen> {
  ExtractionDetail? _detail;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    _poll?.cancel();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await ref.read(extractionRepositoryProvider).extraction(widget.id);
      if (!mounted) return;
      setState(() => _detail = d);
      final every = ref.read(extractionPollProvider);
      if (d.extraction.status == ExtractionStatus.processing && every != null) _poll = Timer(every, _load);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _retry() async {
    setState(() => _busy = true);
    try {
      await ref.read(extractionRepositoryProvider).retry(widget.id);
      if (mounted) await _load();
    } on ApiException catch (e) {
      if (mounted) showToast(context, apiErrorMessage(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _discard() async {
    final l = AppLocalizations.of(context);
    if (!await confirmDialog(context, message: l.extractionDiscardConfirm, action: l.extractionDiscard) || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(extractionRepositoryProvider).discard(widget.id);
      if (!mounted) return;
      showToast(context, l.extractionDiscarded);
      context.pop(true);
    } on ApiException catch (e) {
      if (mounted) showToast(context, apiErrorMessage(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(String path) async {
    await context.push(path);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final d = _detail;
    final e = d?.extraction;
    return Scaffold(
      appBar: AppBar(title: Text(l.extractionTitle, key: const Key('extraction-title'))),
      body: SafeArea(
        child: StateView(
          loading: _loading && d == null,
          error: d == null ? _error : null,
          onRetry: _load,
          child: d == null || e == null
              ? const SizedBox.shrink()
              : RefreshIndicator(
                  onRefresh: _load,
                  child: FormScroll(children: [
                    Row(children: [
                      Expanded(child: Text(l.extractionAttempt('${e.attempts}'), style: theme.textTheme.labelLarge)),
                      ExtractionStatusChip(status: e.status),
                    ]),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(d.description, key: const Key('extraction-description')), // shown as written (GR-14)
                      ),
                    ),
                    const SizedBox(height: 16),
                    ...switch (e.status) {
                      ExtractionStatus.processing => [
                        const Center(child: CircularProgressIndicator()),
                        const SizedBox(height: 12),
                        Text(l.extractionProcessing, textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
                        Text(l.extractionProcessingNote, textAlign: TextAlign.center),
                      ],
                      ExtractionStatus.failed => [
                        ErrorBanner(message: l.failureText(e.failureCode)),
                        const SizedBox(height: 12),
                        BusyButton(key: const Key('extraction-retry'), label: l.extractionTryAgain, busy: _busy, onPressed: _retry),
                      ],
                      ExtractionStatus.noItems => [Text(l.extractionNoItems, key: const Key('no-items'), style: theme.textTheme.titleMedium)],
                      ExtractionStatus.completed => [
                        if (e.moreItemsFound)
                          Card(
                            color: theme.colorScheme.secondaryContainer,
                            child: Padding(padding: const EdgeInsets.all(12), child: Text(l.moreItemsFound, key: const Key('more-items'))),
                          ),
                        Text(l.extractionDrafts, style: theme.textTheme.titleMedium),
                        for (final x in d.drafts)
                          ListTile(
                            key: Key('xdraft-${x.id}'),
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.edit_note),
                            title: Text(x.itemName ?? l.draftUntitled),
                            subtitle: x.quantity == null
                                ? null
                                : Text('${formatQuantity(x.quantity!, lang)} ${x.unit == null ? '' : l.offerUnitName(x.unit!)}'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => _open('/drafts/${x.id}'),
                          ),
                        if (d.offers.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(l.extractionOffers, style: theme.textTheme.titleMedium),
                          for (final o in d.offers)
                            ListTile(
                              key: Key('xoffer-${o.id}'),
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.inventory_2_outlined),
                              title: Text(o.itemName),
                              trailing: Text(l.offerStatusName(o.status)),
                              onTap: () => _open('/offers/${o.id}'),
                            ),
                        ],
                      ],
                    },
                    if (e.status == ExtractionStatus.failed || e.status == ExtractionStatus.noItems) ...[
                      const SizedBox(height: 8),
                      OutlinedButton(key: const Key('extraction-discard'), onPressed: _busy ? null : _discard, child: Text(l.extractionDiscard)),
                      TextButton(
                        key: const Key('extraction-manual'),
                        onPressed: _busy ? null : () => context.push('/offers/new'),
                        child: Text(l.describeManual),
                      ),
                    ],
                  ]),
                ),
        ),
      ),
    );
  }
}
