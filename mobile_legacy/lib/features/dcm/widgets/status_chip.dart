import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../data/models.dart';
import 'offer_labels.dart';

/// The effective status of an offer (GR-09), with a colour per group.
class OfferStatusChip extends StatelessWidget {
  const OfferStatusChip({super.key, required this.status});

  final OfferStatus status;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg) = switch (status) {
      OfferStatus.available => (scheme.primaryContainer, scheme.onPrimaryContainer),
      OfferStatus.matched || OfferStatus.collected => (scheme.tertiaryContainer, scheme.onTertiaryContainer),
      OfferStatus.underReview => (scheme.secondaryContainer, scheme.onSecondaryContainer),
      OfferStatus.completed => (scheme.surfaceContainerHighest, scheme.onSurface),
      OfferStatus.cancelled || OfferStatus.expired => (scheme.errorContainer, scheme.onErrorContainer),
      OfferStatus.draft => (scheme.surfaceContainer, scheme.onSurfaceVariant),
    };
    return Chip(
      key: Key('status-${status.api}'),
      label: Text(l.offerStatusName(status), style: TextStyle(color: fg)),
      backgroundColor: bg,
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
    );
  }
}
