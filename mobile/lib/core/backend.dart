import 'package:flutter/foundation.dart';

/// PLACEHOLDER BACKEND
///
/// The app does not talk to a server yet. Every button calls a method in one
/// of the `modules/<module>/<module>_api.dart` files, and every one of those
/// methods goes through [Backend.request] below.
///
/// Right now [Backend.request] only prints the call to the console and returns
/// the sample value, so the app keeps working with sample data.
///
/// TO CONNECT THE REAL BACKEND: replace the body of [Backend.request] (or of
/// each API method) with a real HTTP call to the same method and path.
/// Paths follow openapi.yaml (base path /api/v1).
class Backend {
  static const String baseUrl = '/api/v1';

  static Future<T> request<T>(
    String method,
    String path, {
    Map<String, Object?>? body,
    required T sample,
  }) async {
    debugPrint('[backend placeholder] $method $baseUrl$path ${body ?? ''}');
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return sample;
  }
}
