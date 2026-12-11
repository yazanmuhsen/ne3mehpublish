import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../orr/providers/orr_providers.dart';
import '../../oqst/widgets/tag_badges.dart';
import '../../orr/widgets/review_widgets.dart';
import '../data/models.dart';
import '../providers/ovam_providers.dart';
import '../widgets/labels.dart';
import '../widgets/logo_avatar.dart';

/// S7 — Public profile of another Approved organization (BR-OVAM-06, AC-OVAM-23).
/// Never shows contact data, address, pin or registration number.
class OrganizationScreen extends ConsumerStatefulWidget {
  const OrganizationScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<OrganizationScreen> createState() => _OrganizationScreenState();
}

class _OrganizationScreenState extends ConsumerState<OrganizationScreen> {
  PublicOrganization? _org;
  ApiException? _error;
  bool _loading = true;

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
      ref.read(reviewRepositoryProvider); // the mock review store keeps the profile's rating (2.13)
      final org = await ref.read(ovamRepositoryProvider).organization(widget.id);
      if (mounted) setState(() => _org = org);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;

    if (_error?.code == 'NOT_FOUND') {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(l.orgNotAvailable, key: const Key('org-not-available'), style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              OutlinedButton(onPressed: () => Navigator.of(context).maybePop(), child: Text(l.back)),
            ]),
          ),
        ),
      );
    }

    final org = _org;
    return Scaffold(
      appBar: AppBar(title: Text(org?.name ?? '')),
      body: SafeArea(
        child: StateView(
          loading: _loading && org == null,
          error: _error == null ? null : apiErrorMessage(l, _error!),
          onRetry: _load,
          child: org == null
              ? const SizedBox.shrink()
              : FormScroll(padding: const EdgeInsets.all(16), children: [
                  Row(children: [
                    LogoAvatar(name: org.name, logoUrl: org.logoUrl, radius: 32),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(org.name, style: theme.textTheme.titleLarge),
                        Text(l.typeAndKind(org.orgType, org.kind)),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 16),
                  Text(
                    org.rating == null ? l.noRatings : l.ratingSummary(formatNumber(org.rating!.average, lang), org.rating!.count),
                    key: const Key('org-rating'),
                  ),
                  const SizedBox(height: 12),
                  if ((org.description ?? '').isNotEmpty) Text(org.description!, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 16),
                  Text(l.tagsLabel, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 4),
                  org.tags.isEmpty
                      ? Text(l.noTags)
                      : TagBadges(key: const Key('org-tags'), tags: org.tags, dense: false),
                  const SizedBox(height: 24),
                  OrganizationReviews(organizationId: org.id),
                ]),
        ),
      ),
    );
  }
}
