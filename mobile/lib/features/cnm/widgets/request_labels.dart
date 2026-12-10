import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../dcm/widgets/offer_labels.dart';
import '../data/models.dart';

extension RequestLabels on AppLocalizations {
  String urgencyName(Urgency u) => switch (u) {
    Urgency.low => urgencyLow,
    Urgency.medium => urgencyMedium,
    Urgency.high => urgencyHigh,
  };

  String requestStatusName(RequestStatus s) => switch (s) {
    RequestStatus.open => requestStatusOpen,
    RequestStatus.matched => requestStatusMatched,
    RequestStatus.fulfilled => requestStatusFulfilled,
    RequestStatus.closed => requestStatusClosed,
    RequestStatus.expired => requestStatusExpired,
  };

  String ledgerStateName(String s) => switch (s) {
    'COMPLETED' => ledgerCompleted,
    'RELEASED' => ledgerReleased,
    _ => ledgerConfirmed,
  };

  String requestFieldName(String field) => switch (field) {
    'item_name' => requestItemNameOptional,
    'urgency' => requestUrgency,
    'needed_by' => requestNeededBy,
    'open_until' => requestOpenUntil,
    'address_text' => requestAddress,
    'latitude' || 'longitude' => requestLocation,
    'handling_required' => requestRequiredTitle,
    _ => offerFieldName(field),
  };

  /// A precise message per field path + code (docs/contracts/cnm.md).
  String requestFieldMessage(String path, String code, {String matched = ''}) => switch ((code, path)) {
    ('FIELD_LOCKED', _) => fieldLocked,
    ('QUANTITY_BELOW_MATCHED', _) => fieldQuantityBelowMatched(matched),
    ('VALUE_OUT_OF_RANGE', 'open_until') => fieldOpenUntilAfterNeededBy,
    ('VALUE_OUT_OF_RANGE', _) when path.startsWith('collection_windows[') && path.endsWith('.date') => fieldWindowAfterNeededBy,
    ('FIELD_REQUIRED', 'latitude') => fieldPickupRequired,
    ('LENGTH_INVALID', 'address_text') => fieldMaxLength(200),
    _ => offerFieldMessage(path, code),
  };
}

/// The effective request status as a chip.
class RequestStatusChip extends StatelessWidget {
  const RequestStatusChip({super.key, required this.status});

  final RequestStatus status;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = Theme.of(context).colorScheme;
    final (bg, fg) = switch (status) {
      RequestStatus.open => (s.primaryContainer, s.onPrimaryContainer),
      RequestStatus.matched => (s.tertiaryContainer, s.onTertiaryContainer),
      RequestStatus.fulfilled => (s.surfaceContainerHighest, s.onSurface),
      RequestStatus.closed || RequestStatus.expired => (s.errorContainer, s.onErrorContainer),
    };
    return Chip(
      key: Key('rstatus-${status.api}'),
      label: Text(l.requestStatusName(status), style: TextStyle(color: fg)),
      backgroundColor: bg,
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
    );
  }
}

class UrgencyBadge extends StatelessWidget {
  const UrgencyBadge({super.key, required this.urgency});

  final Urgency urgency;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = Theme.of(context).colorScheme;
    final color = switch (urgency) {
      Urgency.high => s.error,
      Urgency.medium => s.tertiary,
      Urgency.low => s.outline,
    };
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.flag, size: 16, color: color, semanticLabel: l.requestUrgency),
      const SizedBox(width: 4),
      Flexible(child: Text(l.urgencyName(urgency), style: TextStyle(color: color))),
    ]);
  }
}
