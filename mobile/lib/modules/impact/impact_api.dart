import '../../core/backend.dart';

/// Module 2.10 Impact Tracking and Reporting (ITR).
class ImpactApi {
  /// POST /impact-reports · FR-ITR-04 (format: PDF or CSV)
  static Future<void> generateReport(String format, {DateTime? from, DateTime? to}) =>
      Backend.request<void>('POST', '/impact-reports',
          body: {'format': format, 'from': from?.toIso8601String(), 'to': to?.toIso8601String()}, sample: null);
}
