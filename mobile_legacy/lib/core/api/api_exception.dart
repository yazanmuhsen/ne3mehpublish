import 'package:dio/dio.dart';

/// One field problem from the backend's `error.fields` (GR-04).
class FieldError {
  const FieldError(this.field, this.code);

  final String field;
  final String code;
}

/// A backend error, always carrying a spec error code (GR-04). The app shows its own
/// Arabic/English text for the code (SR-05); `message` from the server is never shown.
class ApiException implements Exception {
  const ApiException(
    this.code, {
    this.statusCode,
    this.fields = const [],
    this.currentStatus,
    this.lockedUntil,
    this.currentVersion,
  });

  /// Client-side only: the server could not be reached. Not an API code.
  static const networkError = 'NETWORK_ERROR';
  static const unknownError = 'UNKNOWN_ERROR';

  final String code;
  final int? statusCode;
  final List<FieldError> fields;
  final String? currentStatus;

  /// With ACCOUNT_LOCKED: when login is allowed again (FR-OVAM-04.2).
  final DateTime? lockedUntil;

  /// With *_CHANGED (GR-08): the record's current version.
  final int? currentVersion;

  /// The code of the first field error for [field], if any.
  String? fieldCode(String field) => fields.where((f) => f.field == field).firstOrNull?.code;

  /// Codes after which the app must forget the session and return to login (GR-01, AC-OVAM-38).
  static const sessionEndingCodes = {
    'UNAUTHENTICATED',
    'SESSION_EXPIRED',
    'ACCOUNT_SUSPENDED',
    'ACCOUNT_DEACTIVATED',
  };

  bool get endsSession => sessionEndingCodes.contains(code);

  /// Parses `{"error": {"code", "message", "fields"?, "current_status"?, "current_version"?}}`.
  factory ApiException.fromBody(Object? body, {int? statusCode}) {
    if (body is Map && body['error'] is Map) {
      final error = body['error'] as Map;
      final code = error['code'];
      if (code is String && code.isNotEmpty) {
        final fields = <FieldError>[
          for (final f in (error['fields'] as List? ?? const []))
            if (f is Map && f['field'] is String && f['code'] is String)
              FieldError(f['field'] as String, f['code'] as String),
        ];
        return ApiException(
          code,
          statusCode: statusCode,
          fields: fields,
          currentStatus: error['current_status'] as String?,
          lockedUntil: error['locked_until'] is String ? DateTime.tryParse(error['locked_until'] as String) : null,
          currentVersion: error['current_version'] as int?,
        );
      }
    }
    return ApiException(unknownError, statusCode: statusCode);
  }

  factory ApiException.fromDio(DioException e) {
    final response = e.response;
    if (response == null) {
      return const ApiException(networkError);
    }
    return ApiException.fromBody(response.data, statusCode: response.statusCode);
  }

  @override
  String toString() => 'ApiException($code)';
}
