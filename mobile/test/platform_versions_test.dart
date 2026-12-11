// NFR-COMP-01 / NFR-COMP-02 (D-35): the app supports Android 10 or later and iOS 16 or later.
// The build files must say so, otherwise stores offer the app to older, untested systems.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('NFR-COMP-01: the Android build targets Android 10 (API 29) or later', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    final m = RegExp(r'minSdk\s*=\s*(\d+)').firstMatch(gradle);
    expect(m, isNotNull, reason: 'minSdk must be a fixed number, not the Flutter default');
    expect(int.parse(m!.group(1)!), greaterThanOrEqualTo(29));
  });

  test('NFR-COMP-02: the iOS build targets iOS 16 or later', () {
    final project = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
    final targets = RegExp(r'IPHONEOS_DEPLOYMENT_TARGET = ([\d.]+);').allMatches(project).map((m) => double.parse(m.group(1)!));
    expect(targets, isNotEmpty);
    expect(targets.every((v) => v >= 16.0), isTrue, reason: 'found $targets');
  });
}
