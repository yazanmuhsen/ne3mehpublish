import 'package:material_ui/material_ui.dart';

import '../../ovam/data/models.dart' show TagRef;

IconData tagIcon(String icon) => switch (icon) {
  'verified' => Icons.verified,
  'star' => Icons.star,
  'workspace_premium' => Icons.workspace_premium,
  'emoji_events' => Icons.emoji_events,
  _ => Icons.label_outline,
};

/// Tags with name and icon (FR-OQST-04); quality and contribution tags as separate groups (FR-OQST-07).
class TagBadges extends StatelessWidget {
  const TagBadges({super.key, required this.tags, this.dense = true});

  final List<TagRef> tags;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    if (tags.isEmpty) return const SizedBox.shrink();
    final lang = Localizations.localeOf(context).languageCode;
    final scheme = Theme.of(context).colorScheme;
    Widget badge(TagRef t) => Semantics(
      label: t.name(lang),
      excludeSemantics: true,
      child: Row(key: Key('tag-${t.code}'), mainAxisSize: MainAxisSize.min, children: [
        Icon(tagIcon(t.icon), size: dense ? 16 : 20, color: t.isContribution ? scheme.tertiary : scheme.primary),
        const SizedBox(width: 2),
        Flexible(child: Text(t.name(lang))),
      ]),
    );
    final quality = [for (final t in tags) if (!t.isContribution) t];
    final contribution = [for (final t in tags) if (t.isContribution) t];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      if (quality.isNotEmpty) Wrap(key: const Key('tags-quality'), spacing: 8, runSpacing: 4, children: [for (final t in quality) badge(t)]),
      if (contribution.isNotEmpty) Wrap(key: const Key('tags-contribution'), spacing: 8, runSpacing: 4, children: [for (final t in contribution) badge(t)]),
    ]);
  }
}
