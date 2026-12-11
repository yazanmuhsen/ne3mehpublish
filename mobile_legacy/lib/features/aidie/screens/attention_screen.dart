import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../data/models.dart';
import '../providers/aidie_providers.dart';
import '../widgets/aidie_labels.dart';

/// A2 — Needs attention: Processing, Failed and No items found extractions (PFR-AIDIE-01).
class AttentionScreen extends ConsumerStatefulWidget {
  const AttentionScreen({super.key});

  @override
  ConsumerState<AttentionScreen> createState() => _AttentionScreenState();
}

class _AttentionScreenState extends ConsumerState<AttentionScreen> {
  static const _filters = [null, ExtractionStatus.processing, ExtractionStatus.failed, ExtractionStatus.noItems];

  ExtractionStatus? _status;
  final List<AttentionItem> _items = [];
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
      final r = await ref.read(extractionRepositoryProvider).attention(status: _status, page: _page + 1);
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
    return Scaffold(
      appBar: AppBar(title: Text(l.attentionTitle, key: const Key('attention-title'))),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('attention-describe'),
        onPressed: () async {
          await context.push('/describe');
          if (mounted) await _reload();
        },
        icon: const Icon(Icons.auto_awesome),
        label: Text(l.describeTitle),
      ),
      body: SafeArea(
        child: Column(children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(children: [
              for (final s in _filters)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    key: Key('xfilter-${s?.api ?? 'ALL'}'),
                    label: Text(s == null ? l.filterAll : l.extractionStatusName(s)),
                    selected: _status == s,
                    onSelected: (_) {
                      setState(() => _status = s);
                      _reload();
                    },
                  ),
                ),
            ]),
          ),
          Expanded(
            child: StateView(
              loading: _loading && _items.isEmpty,
              error: _items.isEmpty ? _error : null,
              onRetry: _reload,
              empty: !_loading && _items.isEmpty && _error == null,
              emptyText: l.attentionEmpty,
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
                    final x = _items[i];
                    return ListTile(
                      key: Key('attention-${x.id}'),
                      title: Text(x.preview, maxLines: 2, overflow: TextOverflow.ellipsis),
                      // The status sits under the text, not beside it: at 200% text a trailing chip takes the whole row.
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text([
                            formatShortDate(x.createdAt.toLocal(), lang),
                            if (x.status == ExtractionStatus.failed) l.failureText(x.failureCode),
                          ].join(' · ')),
                          const SizedBox(height: 4),
                          ExtractionStatusChip(status: x.status),
                        ],
                      ),
                      onTap: () async {
                        await context.push('/extractions/${x.id}');
                        if (mounted) await _reload();
                      },
                    );
                  },
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
