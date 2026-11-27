/// Module 2.8 models (docs/contracts/na.md).
library;

/// One stored notification (openapi `Notification`). The text is built in the app from
/// [eventCode] + [params] in the app language (FR-BIA-04); user text in params is shown as entered.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.eventCode,
    required this.params,
    required this.read,
    required this.createdAt,
    this.targetType,
    this.targetId,
  });

  final String id;
  final String eventCode;
  final Map<String, dynamic> params;
  final String? targetType;
  final String? targetId;
  final bool read;
  final DateTime createdAt;

  AppNotification copyWith({bool? read}) => AppNotification(
    id: id,
    eventCode: eventCode,
    params: params,
    targetType: targetType,
    targetId: targetId,
    read: read ?? this.read,
    createdAt: createdAt,
  );

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
    id: j['id'] as String,
    eventCode: j['event_code'] as String,
    params: Map<String, dynamic>.from(j['params'] as Map? ?? const {}),
    targetType: j['target_type'] as String?,
    targetId: j['target_id'] as String?,
    read: j['read'] as bool? ?? false,
    createdAt: DateTime.parse(j['created_at'] as String),
  );
}

/// A page of the notification center plus the caller's total unread count (badge).
class NotificationPage {
  const NotificationPage({required this.items, required this.page, required this.total, required this.unreadCount, this.pageSize = 20});

  final List<AppNotification> items;
  final int page;
  final int total;
  final int unreadCount;
  final int pageSize;

  bool get hasMore => page * pageSize < total;

  factory NotificationPage.fromJson(Map<String, dynamic> j) => NotificationPage(
    items: [for (final i in j['items'] as List) AppNotification.fromJson(i as Map<String, dynamic>)],
    page: j['page'] as int,
    total: j['total'] as int,
    unreadCount: j['unread_count'] as int? ?? 0,
    pageSize: j['page_size'] as int? ?? 20,
  );
}

enum DevicePlatform {
  android('ANDROID'),
  ios('IOS');

  const DevicePlatform(this.api);
  final String api;
}

/// What a push carries in its data (contract "Push message"), also used for taps.
class PushMessage {
  const PushMessage({this.notificationId, required this.eventCode, this.targetType, this.targetId, this.title, this.body});

  final String? notificationId;
  final String eventCode;
  final String? targetType;
  final String? targetId;
  final String? title;
  final String? body;

  factory PushMessage.fromData(Map<String, dynamic> data, {String? title, String? body}) {
    String? s(String k) {
      final v = data[k];
      return v == null || '$v'.isEmpty ? null : '$v';
    }

    return PushMessage(
      notificationId: s('notification_id'),
      eventCode: s('event_code') ?? '',
      targetType: s('target_type'),
      targetId: s('target_id'),
      title: title,
      body: body,
    );
  }
}
