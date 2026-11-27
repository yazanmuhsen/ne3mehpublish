import 'models.dart';

/// Module 2.8 endpoints N1–N4 (docs/contracts/na.md).
abstract interface class NotificationRepository {
  /// N2: newest first, 20 per page, with the caller's unread count.
  Future<NotificationPage> list({int page = 1, bool unreadOnly = false});

  /// N3: mark one read (repeat = no change).
  Future<void> markRead(String id);

  /// N4: mark every unread notification of the caller read.
  Future<void> markAllRead();

  /// N1: register this device's push token (idempotent).
  Future<void> registerDevice(String token, DevicePlatform platform);
}
