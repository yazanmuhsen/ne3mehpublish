import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../../core/backend.dart';

/// Module 2.10 Impact Tracking and Reporting (ITR).
class ImpactApi {
  /// GET /impact/me?from&to · FR-ITR-01/02 (live only)
  static Future<Map<String, dynamic>> mine(DateTime from, DateTime to) async =>
      ((await Backend.call('GET', '/impact/me', query: {'from': isoDate(from), 'to': isoDate(to)})) as Map)['impact']
          as Map<String, dynamic>;

  /// GET /recognition/top-contributors · FR-ORA-01: how many different
  /// charities this business reached, when it is on the list (live only).
  static Future<int?> myDistinctCharities(String period, String myId) async {
    try {
      final r = await Backend.call('GET', '/recognition/top-contributors', query: {'period': period}) as Map;
      for (final e in r['entries'] as List) {
        if (((e as Map)['organization'] as Map)['id'] == myId) return (e['distinct_charities'] as num).toInt();
      }
    } on ApiError {/* shown as "–" */}
    return null;
  }

  /// POST /impact-reports · FR-ITR-04 (format: PDF or CSV). Returns the report id.
  static Future<String> generateReport(String format, {DateTime? from, DateTime? to, String scope = 'ORGANIZATION'}) =>
      Backend.request('POST', '/impact-reports',
          body: {
            'client_request_id': Backend.newId(),
            'scope': scope,
            'format': format,
            'from': from == null ? null : isoDate(from),
            'to': to == null ? null : isoDate(to),
          },
          sample: 'report-1',
          parse: (j) => '${(j['report'] as Map)['id']}');

  /// Waits until the worker has made the file (GET /impact-reports/{id}), then
  /// hands it to the device's "save" dialog (a download in the browser).
  /// Returns false when it is still not ready after about 20 seconds.
  static Future<bool> saveReport(String id, String format) async {
    for (var i = 0; i < 10; i++) {
      final r = ((await Backend.call('GET', '/impact-reports/$id')) as Map)['report'] as Map;
      if (r['status'] == 'READY') {
        final bytes = await Backend.download('/impact-reports/$id/file');
        await FilePicker.saveFile(
            fileName: 'ne3meh-impact.${format.toLowerCase()}', bytes: Uint8List.fromList(bytes));
        return true;
      }
      if (r['status'] == 'FAILED') return false;
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    return false;
  }
}
