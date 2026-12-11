import '../../core/backend.dart';

/// Module 2.8 Notifications and Alerts (NA).
class NotificationsApi {
  /// GET /notifications · FR-NA-05 (live only; newest first)
  static Future<Map<String, dynamic>> list() async =>
      (await Backend.call('GET', '/notifications') as Map).cast<String, dynamic>();

  /// The badge number: every unread notification of this account.
  static Future<int> unreadCount() async {
    try {
      return ((await list())['unread_count'] as num?)?.toInt() ?? 0;
    } on ApiError {
      return 0;
    }
  }

  /// POST /notifications/read-all · FR-NA-05
  static Future<void> markAllRead() => Backend.request<void>('POST', '/notifications/read-all', sample: null);

  /// POST /notifications/{id}/read · FR-NA-05
  static Future<void> markRead(String id) => Backend.request<void>('POST', '/notifications/$id/read', sample: null);
}
