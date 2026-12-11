import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../dcm/widgets/offer_labels.dart';
import '../data/models.dart';

extension AidieLabels on AppLocalizations {
  String extractionStatusName(ExtractionStatus s) => switch (s) {
    ExtractionStatus.processing => extractionStatusProcessing,
    ExtractionStatus.completed => extractionStatusCompleted,
    ExtractionStatus.noItems => extractionStatusNoItems,
    ExtractionStatus.failed => extractionStatusFailed,
  };

  String failureText(FailureCode? c) => switch (c) {
    FailureCode.aiUnavailable => failureAiUnavailable,
    FailureCode.aiTimeout => failureAiTimeout,
    FailureCode.aiResponseInvalid => failureAiResponseInvalid,
    FailureCode.saveFailed => failureSaveFailed,
    FailureCode.interrupted => failureInterrupted,
    null => extractionFailed,
  };

  /// FR-AIDIE-04: the fixed clarification question for an empty field, by its stored hint.
  String? clarification(String field, FieldHint? hint) {
    final name = offerFieldName(field);
    return switch (hint) {
      FieldHint.notStated => hintNotStated(name),
      FieldHint.ambiguous => hintAmbiguous(name),
      _ => null,
    };
  }

  String descriptionMessage(String code) => code == 'DESCRIPTION_TOO_LONG' ? fieldDescriptionTooLong : fieldDescriptionRequired;
}

/// The "Suggested by AI" mark shown on an AI-filled field until the donor changes it (FR-AIDIE-03).
class AiSuggestedChip extends StatelessWidget {
  const AiSuggestedChip({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: l.suggestedByAi,
      child: Container(
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: scheme.tertiaryContainer, borderRadius: BorderRadius.circular(12)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.auto_awesome, size: 14, color: scheme.onTertiaryContainer),
          const SizedBox(width: 4),
          Flexible(child: Text(l.suggestedByAi, style: TextStyle(color: scheme.onTertiaryContainer, fontSize: 12))),
        ]),
      ),
    );
  }
}

class ExtractionStatusChip extends StatelessWidget {
  const ExtractionStatusChip({super.key, required this.status});

  final ExtractionStatus status;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg) = switch (status) {
      ExtractionStatus.failed => (scheme.errorContainer, scheme.onErrorContainer),
      ExtractionStatus.completed => (scheme.primaryContainer, scheme.onPrimaryContainer),
      _ => (scheme.surfaceContainerHighest, scheme.onSurface),
    };
    return Container(
      key: Key('xstatus-${status.api}'),
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
      child: Text(l.extractionStatusName(status), style: TextStyle(color: fg)),
    );
  }
}
