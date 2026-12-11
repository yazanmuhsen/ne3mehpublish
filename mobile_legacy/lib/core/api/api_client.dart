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
               receiveTimeout: const Duration(seconds: 30), // A-OVAM-15
               sendTimeout: const Duration(seconds: 30),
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

  /// Uploads may take up to 120 s (A-OVAM-15); other requests 30 s.
  static const uploadTimeout = Duration(seconds: 120);

  Future<Map<String, dynamic>> getJson(String path, {Map<String, Object?>? query}) =>
      _send(() => dio.get<Object?>(path, queryParameters: query == null ? null : {
            for (final e in query.entries)
              if (e.value != null) e.key: e.value,
          }));

  Future<Map<String, dynamic>> postJson(String path, [Object? body]) =>
      _send(() => dio.post<Object?>(path, data: body));

  Future<Map<String, dynamic>> putJson(String path, [Object? body]) =>
      _send(() => dio.put<Object?>(path, data: body));

  Future<Map<String, dynamic>> patchJson(String path, Object? body) =>
      _send(() => dio.patch<Object?>(path, data: body));

  Future<void> postEmpty(String path) async {
    await _send(() => dio.post<Object?>(path));
  }

  Future<void> delete(String path) async {
    await _send(() => dio.delete<Object?>(path));
  }

  /// DELETE that answers with a JSON body (e.g. `DELETE /drafts/{id}`).
  Future<Map<String, dynamic>> deleteJson(String path) => _send(() => dio.delete<Object?>(path));

  /// multipart/form-data with the 120 s upload timeouts.
  Future<Map<String, dynamic>> sendMultipart(String method, String path, FormData form) => _send(
    () => dio.request<Object?>(
      path,
      data: form,
      options: Options(method: method, sendTimeout: uploadTimeout, receiveTimeout: uploadTimeout),
    ),
  );

  /// A file stream (documents, logos) with its content type.
  Future<(List<int>, String)> getBytes(String path) async {
    try {
      final response = await dio.get<List<int>>(path, options: Options(responseType: ResponseType.bytes));
      return (response.data ?? const <int>[], response.headers.value('content-type') ?? 'application/octet-stream');
    } on DioException catch (e) {
      final inner = e.error;
      throw inner is ApiException ? inner : ApiException.fromDio(e);
    }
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
