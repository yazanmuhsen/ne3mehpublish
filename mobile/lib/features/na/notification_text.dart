import '../../l10n/app_localizations.dart';
import 'data/models.dart';
import 'event_titles.dart';

/// The visible text of a notification in the app language (FR-BIA-04). User text inside
/// `params` (reasons, names) is shown exactly as entered (GR-14).
({String title, List<String> lines}) notificationText(AppLocalizations l, AppNotification n) =>
    eventText(l, n.eventCode, n.params);

({String title, List<String> lines}) eventText(AppLocalizations l, String eventCode, Map<String, dynamic> params) {
  final title = eventTitle(l, eventCode) ?? l.notifGeneric;
  final lines = <String>[];

  String? str(Object? v) => v == null || '$v'.trim().isEmpty ? null : '$v';
  String fieldLabel(String key) => switch (key) {
    'name' => l.notifFieldName,
    'registration_number' => l.notifFieldRegistrationNumber,
    _ => key,
  };

  // Change notifications carry previous and new values (FR-NA-04.1).
  final previous = params['previous'];
  final next = params['new'];
  if (previous is Map && next is Map) {
    for (final key in next.keys) {
      lines.add(l.notifChangeLine(fieldLabel('$key'), str(previous[key]) ?? '—', str(next[key]) ?? '—'));
    }
  }
  final requested = params['requested'];
  if (requested is Map) {
    if (str(requested['name']) != null) lines.add(l.notifRequestedName(str(requested['name'])!));
    if (str(requested['registration_number']) != null) lines.add(l.notifRequestedNumber(str(requested['registration_number'])!));
  }
  final sender = str(params['sender_name']);
  if (sender != null) lines.add(l.notifFrom(sender));
  final itemTitle = str(params['title']);
  if (itemTitle != null) lines.add(itemTitle);
  final reason = str(params['reason']);
  if (reason != null) {
    // PROPOSAL_CANCELLED carries a reason code (Q-16); other events carry the text an admin or org entered.
    lines.add(l.notifReasonLine(cancelReasonText(l, reason) ?? reason));
  }
  return (title: title, lines: lines);
}
