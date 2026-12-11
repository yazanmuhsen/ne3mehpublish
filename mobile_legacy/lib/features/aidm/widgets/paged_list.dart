import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../ovam/data/models.dart' show PageResult;

/// A 20-per-page list with the four states (loading, error, empty, data) and pull to refresh.
/// Changing [loadKey] reloads from page 1.
class PagedList<T> extends ConsumerStatefulWidget {
  const PagedList({super.key, required this.load, required this.itemBuilder, required this.emptyText, this.loadKey, this.header});

  final Future<PageResult<T>> Function(WidgetRef ref, int page) load;
  final Widget Function(BuildContext context, T item, Future<void> Function() reload) itemBuilder;
  final String emptyText;
  final Object? loadKey;
  final Widget? header;

  @override
  ConsumerState<PagedList<T>> createState() => _PagedListState<T>();
}

class _PagedListState<T> extends ConsumerState<PagedList<T>> {
  final List<T> _items = [];
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  String? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(_reload);
  }

  @override
  void didUpdateWidget(covariant PagedList<T> old) {
    super.didUpdateWidget(old);
    if (old.loadKey != widget.loadKey) Future.microtask(_reload);
  }

  Future<void> _reload() async {
    _generation++;
    setState(() {
      _items.clear();
      _page = 0;
      _hasMore = true;
      _error = null;
      _loading = false;
    });
    await _more();
  }

  Future<void> _more() async {
    if (_loading || !_hasMore) return;
    final gen = _generation;
    setState(() => _loading = true);
    try {
      final r = await widget.load(ref, _page + 1);
      if (!mounted || gen != _generation) return;
      setState(() {
        _items.addAll(r.items);
        _page = r.page;
        _hasMore = r.hasMore;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted && gen == _generation) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    } finally {
      if (mounted && gen == _generation) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // With a header (e.g. the 2.14 suggestions), the empty state keeps the header above the empty text.
    if (widget.header != null && !_loading && _items.isEmpty && _error == null) {
      return RefreshIndicator(
        onRefresh: _reload,
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
          widget.header!,
          Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(widget.emptyText, key: const Key('paged-empty')))),
        ]),
      );
    }
    return StateView(
      loading: _loading && _items.isEmpty,
      error: _items.isEmpty ? _error : null,
      onRetry: _reload,
      empty: !_loading && _items.isEmpty && _error == null,
      emptyText: widget.emptyText,
      child: RefreshIndicator(
        onRefresh: _reload,
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsetsDirectional.only(bottom: 24),
          itemCount: (widget.header == null ? 0 : 1) + _items.length + (_hasMore || _error != null ? 1 : 0),
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, index) {
            var i = index;
            if (widget.header != null) {
              if (i == 0) return widget.header!;
              i--;
            }
            if (i >= _items.length) {
              if (_error != null) return Padding(padding: const EdgeInsets.all(16), child: ErrorBanner(message: _error!, onRetry: _more));
              if (_hasMore) Future.microtask(_more);
              return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
            }
            return widget.itemBuilder(context, _items[i], _reload);
          },
        ),
      ),
    );
  }
}
