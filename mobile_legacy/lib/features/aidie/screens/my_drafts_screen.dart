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

/// A3 — My drafts (PFR-AIDIE-01): never expire, unlimited, newest description first.
class MyDraftsScreen extends ConsumerStatefulWidget {
  const MyDraftsScreen({super.key});

  @override
  ConsumerState<MyDraftsScreen> createState() => _MyDraftsScreenState();
}

class _MyDraftsScreenState extends ConsumerState<MyDraftsScreen> {
  final List<DraftSummary> _items = [];
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_reload);
  }

  Future<void> _reload() async {
    setState(() {
      _items.clear();
      _page = 0;
      _hasMore = true;
      _error = null;
    });
    await _more();
  }

  Future<void> _more() async {
    if (_loading || !_hasMore) return;
    setState(() => _loading = true);
    try {
      final r = await ref.read(extractionRepositoryProvider).drafts(page: _page + 1);
      if (!mounted) return;
      setState(() {
        _items.addAll(r.items);
        _page = r.page;
        _hasMore = r.hasMore;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.draftsTitle, key: const Key('drafts-title'))),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('drafts-describe'),
        onPressed: () async {
          await context.push('/describe');
          if (mounted) await _reload();
        },
        icon: const Icon(Icons.auto_awesome),
        label: Text(l.describeTitle),
      ),
      body: SafeArea(
        child: StateView(
          loading: _loading && _items.isEmpty,
          error: _items.isEmpty ? _error : null,
          onRetry: _reload,
          empty: !_loading && _items.isEmpty && _error == null,
          emptyText: l.draftsEmpty,
          child: RefreshIndicator(
            onRefresh: _reload,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsetsDirectional.only(bottom: 88),
              itemCount: _items.length + (_hasMore ? 1 : 0),
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (_, i) {
                if (i >= _items.length) {
                  Future.microtask(_more);
                  return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
                }
                final d = _items[i];
                return ListTile(
                  key: Key('draft-${d.id}'),
                  leading: const Icon(Icons.edit_note),
                  title: Text(d.itemName ?? l.draftUntitled),
                  // "Incomplete" sits under the text, not beside it (it would take the whole row at 200% text).
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text([
                        if (d.quantity != null) '${formatQuantity(d.quantity!, lang)} ${d.unit == null ? '' : l.offerUnitName(d.unit!)}'.trim(),
                        if (d.category != null) l.offerCategoryName(d.category!),
                      ].join(' · ')),
                      if (d.incomplete)
                        Text(l.draftIncomplete, key: Key('incomplete-${d.id}'), style: TextStyle(color: theme.colorScheme.error)),
                    ],
                  ),
                  onTap: () async {
                    await context.push('/drafts/${d.id}');
                    if (mounted) await _reload();
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
