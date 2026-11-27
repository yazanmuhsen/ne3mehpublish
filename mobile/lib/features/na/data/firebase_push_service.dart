import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../../core/firebase_config.dart';
import 'models.dart';
import 'push_service.dart';

/// Push through Firebase Cloud Messaging (PFR-NA-01). Notification messages are shown by the system
/// while the app is in the background or closed; taps and foreground messages come back here.
class FirebasePushService implements PushService {
  FirebasePushService._(this._messaging);

  final FirebaseMessaging _messaging;
  final _taps = StreamController<PushMessage>.broadcast();
  final List<StreamSubscription<Object?>> _subscriptions = [];

  /// Firebase when configured and it starts; otherwise a service with no token (push off).
  static Future<PushService> create() async {
    if (!FirebaseConfig.configured) return FakePushService(deviceToken: null);
    try {
      await Firebase.initializeApp(options: FirebaseConfig.options);
      final service = FirebasePushService._(FirebaseMessaging.instance);
      await service._listen();
      return service;
    } catch (e) {
      debugPrint('Push disabled: Firebase did not start ($e)');
      return FakePushService(deviceToken: null);
    }
  }

  static PushMessage _of(RemoteMessage m) =>
      PushMessage.fromData(m.data, title: m.notification?.title, body: m.notification?.body);

  Future<void> _listen() async {
    _subscriptions.add(FirebaseMessaging.onMessageOpenedApp.listen((m) => _taps.add(_of(m))));
    // The app was closed and started from a tap on a push.
    final initial = await _messaging.getInitialMessage();
    if (initial != null) scheduleMicrotask(() => _taps.add(_of(initial)));
  }

  @override
  Future<bool> requestPermission() async {
    final settings = await _messaging.requestPermission();
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  // The backend sends with FCM HTTP v1 `message.token`, which needs this registration token. The newer
  // register()/onRegistered flow yields an installation id for "direct send" instead; it is not used.
  @override
  // ignore: deprecated_member_use
  Future<String?> token() => _messaging.getToken();

  @override
  DevicePlatform get platform => defaultTargetPlatform == TargetPlatform.iOS ? DevicePlatform.ios : DevicePlatform.android;

  @override
  Stream<PushMessage> get taps => _taps.stream;

  @override
  Stream<PushMessage> get foreground => FirebaseMessaging.onMessage.map(_of);

  @override
  // ignore: deprecated_member_use
  Stream<String> get tokenRefresh => _messaging.onTokenRefresh;
}
