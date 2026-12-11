import '../../ovam/data/mock_backend.dart';
import 'models.dart';
import 'notification_repository.dart';

/// Notification center against the in-memory [MockBackend] (CLAUDE.md §8).
class MockNotificationRepository implements NotificationRepository {
  MockNotificationRepository(this.backend);

  final MockBackend backend;

  Future<T> _run<T>(T Function() fn) async {
    await backend.tick();
    return fn();
  }

  @override
  Future<NotificationPage> list({int page = 1, bool unreadOnly = false}) =>
      _run(() => backend.notifications(page: page, unreadOnly: unreadOnly));

  @override
  Future<void> markRead(String id) => _run(() => backend.markNotificationRead(id));

  @override
  Future<void> markAllRead() => _run(backend.markAllNotificationsRead);

  @override
  Future<void> registerDevice(String token, DevicePlatform platform) => _run(() => backend.registerDevice(token, platform));
}
