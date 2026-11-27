import 'dart:async';

import 'models.dart';

/// The device side of push (PFR-NA-01). The Firebase implementation comes with STEP 5;
/// [FakePushService] serves mock mode and widget tests.
abstract interface class PushService {
  /// Ask the user for permission (Android 13+, iOS). True when pushes may be shown.
  Future<bool> requestPermission();

  /// This device's push token, or null when push is not available (no Firebase config).
  Future<String?> token();

  DevicePlatform get platform;

  /// The user tapped a push (app in background or closed).
  Stream<PushMessage> get taps;

  /// A push arrived while the app was open.
  Stream<PushMessage> get foreground;

  /// The push token changed (FCM rotates tokens): register the new one.
  Stream<String> get tokenRefresh;
}

class FakePushService implements PushService {
  FakePushService({this.deviceToken = 'fake-device-token-0001', this.granted = true});

  final String? deviceToken;
  final bool granted;
  final _taps = StreamController<PushMessage>.broadcast();
  final _foreground = StreamController<PushMessage>.broadcast();
  final _refresh = StreamController<String>.broadcast();
  int permissionRequests = 0;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return granted;
  }

  @override
  Future<String?> token() async => deviceToken;

  @override
  DevicePlatform get platform => DevicePlatform.android;

  @override
  Stream<PushMessage> get taps => _taps.stream;

  @override
  Stream<PushMessage> get foreground => _foreground.stream;

  @override
  Stream<String> get tokenRefresh => _refresh.stream;

  /// Test hook: the push token rotates.
  void rotate(String token) => _refresh.add(token);

  /// Test hooks: simulate the system delivering a push.
  void tap(PushMessage m) => _taps.add(m);
  void arrive(PushMessage m) => _foreground.add(m);
}
