import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../aidm/widgets/paged_list.dart';
import '../../dcc/data/models.dart';
import '../providers/thc_providers.dart';

/// Administrators: donations Under Review, oldest first, with their age; highlighted after 5 days (FR-THC-06).
class UnderReviewScreen extends ConsumerWidget {
  const UnderReviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final s = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(l.underReviewListTitle, key: const Key('under-review-title'))),
      body: SafeArea(
        child: PagedList<DonationSummary>(
          load: (ref, page) => ref.read(thcRepositoryProvider).underReview(page: page),
          emptyText: l.underReviewEmpty,
          itemBuilder: (context, d, reload) => ListTile(
            key: Key('ur-${d.id}'),
            tileColor: d.highlight ? s.errorContainer : null,
            title: Text(d.itemName),
            subtitle: Text('${d.counterparty.name} · ${l.underReviewAge('${d.underReviewAgeHours ?? 0}')}'),
            trailing: d.highlight ? Icon(Icons.priority_high, key: Key('ur-highlight-${d.id}'), color: s.error) : null,
            onTap: () async {
              await context.push('/admin/donations/${d.id}');
              await reload();
            },
          ),
        ),
      ),
    );
  }
}
