import '../../../core/api/api_client.dart';
import 'models.dart';
import 'notification_repository.dart';

class ApiNotificationRepository implements NotificationRepository {
  ApiNotificationRepository(this._api);

  final ApiClient _api;

  @override
  Future<NotificationPage> list({int page = 1, bool unreadOnly = false}) async => NotificationPage.fromJson(
    await _api.getJson('/notifications', query: {'page': page, if (unreadOnly) 'unread_only': true}),
  );

  @override
  Future<void> markRead(String id) => _api.postEmpty('/notifications/$id/read');

  @override
  Future<void> markAllRead() => _api.postEmpty('/notifications/read-all');

  @override
  Future<void> registerDevice(String token, DevicePlatform platform) =>
      _api.postJson('/me/device-tokens', {'token': token, 'platform': platform.api});
}
