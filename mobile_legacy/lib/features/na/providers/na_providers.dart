import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/config.dart';
import '../../../core/router.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/data/models.dart';
import '../../auth/providers/auth_controller.dart';
import '../data/api_notification_repository.dart';
import '../data/mock_notification_repository.dart';
import '../data/models.dart';
import '../data/notification_repository.dart';
import '../data/push_service.dart';
import '../event_titles.dart';
import '../target_route.dart';

/// One-line switch between the backend and mock data (CLAUDE.md §8).
final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => AppConfig.useMock
      ? MockNotificationRepository(ref.watch(mockBackendProvider))
      : ApiNotificationRepository(ref.watch(apiClientProvider)),
);

/// The device's push channel. `main()` overrides it with `FirebasePushService.create()` (real
/// Firebase when configured, Q-17); mock mode and tests use a [FakePushService].
final pushServiceProvider = Provider<PushService>(
  (ref) => AppConfig.useMock ? FakePushService() : FakePushService(deviceToken: null),
);

/// Shows the in-app banner for a push that arrives while the app is open.
final scaffoldMessengerKeyProvider = Provider<GlobalKey<ScaffoldMessengerState>>((ref) => GlobalKey<ScaffoldMessengerState>());

/// The caller's unread count (badge). Refreshed after login, on app resume, on a foreground push,
/// and by the notification center after mark read / mark all read.
class UnreadCountController extends Notifier<int> {
  @override
  int build() {
    final auth = ref.watch(authControllerProvider);
    if (auth is SignedIn) Future.microtask(refresh);
    return 0;
  }

  Future<void> refresh() async {
    if (ref.read(authControllerProvider) is! SignedIn) return;
    try {
      final page = await ref.read(notificationRepositoryProvider).list();
      if (ref.mounted) state = page.unreadCount;
    } on ApiException {
      // The badge is optional; the center shows its own errors.
    }
  }

  void set(int value) => state = value < 0 ? 0 : value;
}

final unreadCountProvider = NotifierProvider<UnreadCountController, int>(UnreadCountController.new);

/// Ties push to the session (PFR-NA-01):
/// - after login: ask permission, register the device token (N1);
/// - a tapped push opens its screen, after login if needed;
/// - a push while the app is open: banner + badge refresh.
class PushCoordinator {
  PushCoordinator(this._ref);

  final Ref _ref;
  PushMessage? _pending;
  String? _registeredFor;

  PushService get _push => _ref.read(pushServiceProvider);
  NotificationRepository get _repo => _ref.read(notificationRepositoryProvider);

  Future<void> onAuthChanged(AuthState auth) async {
    if (auth is SignedOut) {
      _registeredFor = null;
      return;
    }
    if (auth is! SignedIn) return;
    if (_registeredFor != auth.account.id) {
      _registeredFor = auth.account.id;
      try {
        if (await _push.requestPermission()) {
          final token = await _push.token();
          if (token != null) await _repo.registerDevice(token, _push.platform);
        }
      } on ApiException {
        // Push is best effort; it is registered again at the next login.
      }
    }
    final pending = _pending;
    if (pending != null) {
      _pending = null;
      await open(pending);
    }
  }

  Future<void> onTokenRefresh(String token) async {
    if (_ref.read(authControllerProvider) is! SignedIn) return;
    try {
      await _repo.registerDevice(token, _push.platform);
    } on ApiException {
      // Registered again at the next login.
    }
  }

  void onTap(PushMessage message) {
    if (_ref.read(authControllerProvider) is SignedIn) {
      open(message);
    } else {
      _pending = message; // opened after login
    }
  }

  void onForeground(PushMessage message) {
    _ref.read(unreadCountProvider.notifier).refresh();
    final messenger = _ref.read(scaffoldMessengerKeyProvider).currentState;
    final context = _ref.read(scaffoldMessengerKeyProvider).currentContext;
    if (messenger == null || context == null) return;
    final l = AppLocalizations.of(context);
    messenger.showSnackBar(SnackBar(
      key: const Key('push-banner'),
      content: Text(message.title ?? eventTitle(l, message.eventCode) ?? l.notifGeneric),
      action: SnackBarAction(label: l.pushOpen, onPressed: () => open(message)),
    ));
  }

  /// Marks it read and opens the related screen (the center when the screen does not exist yet).
  Future<void> open(PushMessage message) async {
    final auth = _ref.read(authControllerProvider);
    if (auth is! SignedIn) {
      _pending = message;
      return;
    }
    final id = message.notificationId;
    if (id != null) {
      try {
        await _repo.markRead(id);
      } on ApiException {
        // Opening the screen matters more than the read flag.
      }
    }
    await _ref.read(unreadCountProvider.notifier).refresh();
    final route = routeForTarget(auth.account, message.targetType, message.targetId) ?? '/notifications';
    final router = _ref.read(routerProvider);
    isTopLevelRoute(route) ? router.go(route) : router.push(route);
  }
}

final pushCoordinatorProvider = Provider<PushCoordinator>((ref) {
  final coordinator = PushCoordinator(ref);
  final push = ref.watch(pushServiceProvider);
  final subscriptions = [
    push.taps.listen(coordinator.onTap),
    push.foreground.listen(coordinator.onForeground),
    push.tokenRefresh.listen(coordinator.onTokenRefresh),
  ];
  ref.listen(authControllerProvider, (_, next) => coordinator.onAuthChanged(next), fireImmediately: true);
  final lifecycle = AppLifecycleListener(onResume: () => ref.read(unreadCountProvider.notifier).refresh());
  ref.onDispose(() {
    for (final s in subscriptions) {
      s.cancel();
    }
    lifecycle.dispose();
  });
  return coordinator;
});

/// For widget code that needs the signed-in account.
Account? signedInAccount(WidgetRef ref) => switch (ref.watch(authControllerProvider)) {
  SignedIn(:final account) => account,
  _ => null,
};
