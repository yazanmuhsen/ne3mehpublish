import '../../core/backend.dart';

/// Module 2.8 Notifications and Alerts (NA).
class NotificationsApi {
  /// POST /notifications/read-all · FR-NA-05
  static Future<void> markAllRead() => Backend.request<void>('POST', '/notifications/read-all', sample: null);

  /// POST /notifications/{id}/read · FR-NA-05
  static Future<void> markRead(String id) => Backend.request<void>('POST', '/notifications/$id/read', sample: null);
}
