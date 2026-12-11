import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../aidm/widgets/paged_list.dart';
import '../../ovam/data/models.dart' show TagRef;
import '../data/models.dart';
import '../providers/oqst_providers.dart';
import '../widgets/tag_badges.dart';

String tagModeName(AppLocalizations l, TagMode m) => switch (m) {
  TagMode.automatic => l.tagModeAutomatic,
  TagMode.recommended => l.tagModeRecommended,
  TagMode.derived => l.tagModeDerived,
};

String criterionName(AppLocalizations l, String key) => switch (key) {
  'min_average' => l.criterionMinAverage,
  'min_reviews' => l.criterionMinReviews,
  'min_completed' => l.criterionMinCompleted,
  'top_n' => l.criterionTopN,
  _ => key,
};

/// G1 — Tag definitions (FR-OQST-01/02/07): name, icon, group, mode and criteria; administrators edit mode and criteria.
class TagsScreen extends ConsumerStatefulWidget {
  const TagsScreen({super.key});

  @override
  ConsumerState<TagsScreen> createState() => _TagsScreenState();
}

class _TagsScreenState extends ConsumerState<TagsScreen> {
  List<TagDefinition>? _tags;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final t = await ref.read(tagRepositoryProvider).tags();
      if (mounted) setState(() => _tags = t);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    }
  }

  Future<void> _edit(TagDefinition t) async {
    final saved = await showDialog<bool>(context: context, builder: (_) => _TagEditDialog(tag: t));
    if (saved == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final tags = _tags;
    Widget group(String title, Iterable<TagDefinition> items) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsetsDirectional.only(top: 8, bottom: 4), child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
      for (final t in items)
        Card(
          key: Key('tagdef-${t.code}'),
          child: ListTile(
            leading: Icon(tagIcon(t.ref.icon)),
            title: Text(t.ref.name(lang)),
            subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(lang == 'ar' ? t.descriptionAr : t.descriptionEn),
              Text(tagModeName(l, t.mode), key: Key('tagdef-mode-${t.code}')),
              for (final e in t.criteria.entries) Text('${criterionName(l, e.key)}: ${formatNumber(e.value, lang)}'),
            ]),
            isThreeLine: true,
            trailing: t.mode == TagMode.derived
                ? null
                : IconButton(key: Key('tagdef-edit-${t.code}'), tooltip: l.tagEdit, icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(t)),
          ),
        ),
    ]);
    return Scaffold(
      appBar: AppBar(title: Text(l.tagsTitle, key: const Key('tags-title'))),
      body: SafeArea(
        child: StateView(
          loading: tags == null && _error == null,
          error: _error,
          onRetry: _load,
          child: tags == null
              ? const SizedBox.shrink()
              : ListView(padding: const EdgeInsetsDirectional.all(16), children: [
                  group(l.tagGroupQuality, tags.where((t) => !t.ref.isContribution)),
                  group(l.tagGroupContribution, tags.where((t) => t.ref.isContribution)),
                ]),
        ),
      ),
    );
  }
}

class _TagEditDialog extends ConsumerStatefulWidget {
  const _TagEditDialog({required this.tag});

  final TagDefinition tag;

  @override
  ConsumerState<_TagEditDialog> createState() => _TagEditDialogState();
}

class _TagEditDialogState extends ConsumerState<_TagEditDialog> {
  late TagMode _mode = widget.tag.mode;
  late final Map<String, TextEditingController> _fields = {
    for (final e in widget.tag.criteria.entries) e.key: TextEditingController(text: '${e.value}'),
  };
  Map<String, String> _errors = {};
  bool _saving = false;

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final l = AppLocalizations.of(context);
    final criteria = <String, num>{};
    final errors = <String, String>{};
    for (final e in _fields.entries) {
      final v = num.tryParse(e.value.text.trim());
      if (v == null) {
        errors[e.key] = l.fieldRequired;
      } else {
        criteria[e.key] = v;
      }
    }
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      return;
    }
    setState(() {
      _saving = true;
      _errors = {};
    });
    try {
      await ref.read(tagRepositoryProvider).updateTag(widget.tag.code, mode: _mode, criteria: criteria, expectedVersion: widget.tag.version);
      if (!mounted) return;
      showToast(context, l.tagSaved);
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errors = {for (final f in e.fields) f.field: l.fieldInvalidFormat});
      if (e.fields.isEmpty) showToast(context, apiErrorMessage(l, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return AlertDialog(
      title: Text('${l.tagEdit}: ${widget.tag.ref.name(lang)}'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, children: [
            for (final m in [TagMode.automatic, TagMode.recommended])
              ChoiceChip(key: Key('tagmode-${m.api}'), label: Text(tagModeName(l, m)), selected: _mode == m, onSelected: (_) => setState(() => _mode = m)),
          ]),
          for (final e in _fields.entries)
            TextField(
              key: Key('criterion-${e.key}'),
              controller: e.value,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: criterionName(l, e.key), errorText: _errors[e.key]),
            ),
          const SizedBox(height: 8),
          Text(l.tagNextReassessment, style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l.cancel)),
        FilledButton(key: const Key('tag-save'), onPressed: _saving ? null : _save, child: Text(l.save)),
      ],
    );
  }
}

/// G2 — The recommendation queue (FR-OQST-03/06): approve or dismiss.
class TagRecommendationsScreen extends ConsumerStatefulWidget {
  const TagRecommendationsScreen({super.key});

  @override
  ConsumerState<TagRecommendationsScreen> createState() => _TagRecommendationsScreenState();
}

class _TagRecommendationsScreenState extends ConsumerState<TagRecommendationsScreen> {
  int _generation = 0;

  Future<void> _decide(TagRecommendation r, bool approve) async {
    final l = AppLocalizations.of(context);
    try {
      final repo = ref.read(tagRepositoryProvider);
      approve ? await repo.approve(r.id) : await repo.dismiss(r.id);
      if (!mounted) return;
      showToast(context, approve ? l.tagApproved : l.tagDismissed);
    } on ApiException catch (e) {
      if (mounted) showToast(context, apiErrorMessage(l, e));
    }
    if (mounted) setState(() => _generation++);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return Scaffold(
      appBar: AppBar(title: Text(l.tagRecommendationsTitle, key: const Key('tag-recs-title'))),
      body: SafeArea(
        child: PagedList<TagRecommendation>(
          loadKey: _generation,
          load: (ref, page) => ref.read(tagRepositoryProvider).recommendations(page: page),
          emptyText: l.noTagRecommendations,
          itemBuilder: (context, r, _) => Padding(
            key: Key('tagrec-${r.id}'),
            padding: const EdgeInsetsDirectional.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.organization.name, style: Theme.of(context).textTheme.titleMedium),
              Row(children: [
                Icon(tagIcon(r.tag.icon), size: 18),
                const SizedBox(width: 4),
                Expanded(child: Text(r.add ? l.tagRecAdd(r.tag.name(lang)) : l.tagRecRemove(r.tag.name(lang)))),
              ]),
              Text(formatShortDate(r.createdAt.toLocal(), lang), style: Theme.of(context).textTheme.bodySmall),
              Wrap(spacing: 8, children: [
                FilledButton(key: Key('tagrec-approve-${r.id}'), onPressed: () => _decide(r, true), child: Text(l.tagApprove)),
                OutlinedButton(key: Key('tagrec-dismiss-${r.id}'), onPressed: () => _decide(r, false), child: Text(l.tagDismiss)),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The administrator account page's tags (FR-OQST-06): shown tags with Revoke; the account's other tags with Re-enable.
class AccountTagsSection extends ConsumerStatefulWidget {
  const AccountTagsSection({super.key, required this.accountId, required this.orgType, required this.activeTags, required this.onChanged});

  final String accountId;
  final String? orgType;
  final List<TagRef> activeTags;
  final Future<void> Function() onChanged;

  @override
  ConsumerState<AccountTagsSection> createState() => _AccountTagsSectionState();
}

class _AccountTagsSectionState extends ConsumerState<AccountTagsSection> {
  List<TagDefinition>? _defs;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      try {
        final d = await ref.read(tagRepositoryProvider).tags();
        if (mounted) setState(() => _defs = d);
      } on ApiException {
        if (mounted) setState(() => _defs = const []);
      }
    });
  }

  Future<void> _revoke(String code) async {
    final l = AppLocalizations.of(context);
    final reason = TextEditingController();
    final ok = await confirmDialog(context, message: l.tagRevoke, action: l.tagRevoke,
        extra: TextField(key: const Key('tag-revoke-reason'), controller: reason, maxLength: 500, decoration: InputDecoration(labelText: l.tagRevokeReason)));
    if (!ok || !mounted) return;
    await _run(() => ref.read(tagRepositoryProvider).revoke(widget.accountId, code, reason.text), l.tagRevoked);
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    final l = AppLocalizations.of(context);
    try {
      await action();
      if (mounted) showToast(context, done);
      await widget.onChanged();
    } on ApiException catch (e) {
      if (!mounted) return;
      final f = e.fieldCode('reason');
      showToast(context, f == null ? apiErrorMessage(l, e) : (f == 'LENGTH_INVALID' ? l.fieldMaxLength(500) : l.fieldRequired));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final shown = {for (final t in widget.activeTags) t.code};
    final applicable = [for (final d in _defs ?? const <TagDefinition>[]) if (d.appliesTo.contains(widget.orgType)) d];
    return Column(key: const Key('account-tags'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TagBadges(tags: widget.activeTags, dense: false),
      for (final d in applicable)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(tagIcon(d.ref.icon)),
          title: Text(d.ref.name(lang)),
          subtitle: Text(shown.contains(d.code) ? l.tagShown : l.tagNotShown),
          trailing: TileTrailing(
            child: shown.contains(d.code)
                ? TextButton(key: Key('tag-revoke-${d.code}'), onPressed: () => _revoke(d.code), child: Text(l.tagRevoke))
                : TextButton(key: Key('tag-reenable-${d.code}'),
                    onPressed: () => _run(() => ref.read(tagRepositoryProvider).reEnable(widget.accountId, d.code), l.tagReEnabled),
                    child: Text(l.tagReEnable)),
          ),
        ),
    ]);
  }
}
