import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config.dart';
import '../storage/token_store.dart';
import 'api_exception.dart';

/// Called when the backend ends the session (suspended, deactivated, idle, logged out elsewhere).
typedef SessionEndedCallback = void Function(String code);

/// The one HTTP client. Adds `Authorization: Bearer <token>` (NFR-SEC-07: token from secure
/// storage, no cookies) and turns every failure into an [ApiException] with a spec code.
class ApiClient {
  ApiClient({
    required this.tokenStore,
    String baseUrl = AppConfig.apiBaseUrl,
    this.onSessionEnded,
    Dio? dio,
  }) : dio = dio ??
           Dio(
             BaseOptions(
               baseUrl: baseUrl,
               connectTimeout: const Duration(seconds: 10),
               receiveTimeout: const Duration(seconds: 20),
               contentType: Headers.jsonContentType,
               responseType: ResponseType.json,
             ),
           ) {
    this.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await tokenStore.read();
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) {
          final apiError = ApiException.fromDio(error);
          final hadToken = error.requestOptions.headers.containsKey('Authorization');
          if (hadToken && apiError.endsSession) {
            onSessionEnded?.call(apiError.code);
          }
          handler.reject(
            DioException(
              requestOptions: error.requestOptions,
              response: error.response,
              type: error.type,
              error: apiError,
            ),
          );
        },
      ),
    );
  }

  final Dio dio;
  final TokenStore tokenStore;
  final SessionEndedCallback? onSessionEnded;

  Future<Map<String, dynamic>> getJson(String path) => _send(() => dio.get<Object?>(path));

  Future<Map<String, dynamic>> postJson(String path, [Object? body]) =>
      _send(() => dio.post<Object?>(path, data: body));

  Future<Map<String, dynamic>> putJson(String path, [Object? body]) =>
      _send(() => dio.put<Object?>(path, data: body));

  Future<void> postEmpty(String path) async {
    await _send(() => dio.post<Object?>(path));
  }

  Future<Map<String, dynamic>> _send(Future<Response<Object?>> Function() request) async {
    try {
      final response = await request();
      final data = response.data;
      return data is Map<String, dynamic> ? data : const {};
    } on DioException catch (e) {
      final inner = e.error;
      throw inner is ApiException ? inner : ApiException.fromDio(e);
    }
  }
}

/// Sessions the backend ended, as error codes. The auth layer listens and returns to login.
class SessionEvents {
  final _controller = StreamController<String>.broadcast();

  Stream<String> get ended => _controller.stream;

  void report(String code) => _controller.add(code);

  void dispose() => _controller.close();
}

final sessionEventsProvider = Provider<SessionEvents>((ref) {
  final events = SessionEvents();
  ref.onDispose(events.dispose);
  return events;
});

final apiClientProvider = Provider<ApiClient>((ref) {
  final events = ref.watch(sessionEventsProvider);
  return ApiClient(tokenStore: ref.watch(tokenStoreProvider), onSessionEnded: events.report);
});
