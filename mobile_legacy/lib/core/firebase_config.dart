import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Firebase settings from `--dart-define` (Q-17). They are the values of the Firebase project's
/// `google-services.json` / `GoogleService-Info.plist`; nothing secret is committed, and without
/// them the app runs with push turned off (the notification center still works).
///
///   flutter run --dart-define=FIREBASE_PROJECT_ID=… --dart-define=FIREBASE_MESSAGING_SENDER_ID=… \
///     --dart-define=FIREBASE_API_KEY=… --dart-define=FIREBASE_ANDROID_APP_ID=… [--dart-define=FIREBASE_IOS_APP_ID=…]
class FirebaseConfig {
  const FirebaseConfig._();

  static const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const messagingSenderId = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const androidAppId = String.fromEnvironment('FIREBASE_ANDROID_APP_ID');
  static const iosAppId = String.fromEnvironment('FIREBASE_IOS_APP_ID');
  static const iosBundleId = String.fromEnvironment('FIREBASE_IOS_BUNDLE_ID', defaultValue: 'com.ne3meh.ne3meh');

  static String get _appId => defaultTargetPlatform == TargetPlatform.iOS ? iosAppId : androidAppId;

  static bool get configured =>
      !kIsWeb && projectId.isNotEmpty && messagingSenderId.isNotEmpty && apiKey.isNotEmpty && _appId.isNotEmpty;

  static FirebaseOptions get options => FirebaseOptions(
    apiKey: apiKey,
    appId: _appId,
    messagingSenderId: messagingSenderId,
    projectId: projectId,
    iosBundleId: defaultTargetPlatform == TargetPlatform.iOS ? iosBundleId : null,
  );
}
