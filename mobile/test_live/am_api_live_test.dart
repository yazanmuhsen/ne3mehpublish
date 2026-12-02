// Live integration check for module 2.11 (STEP 7): ApiAdminRepository against a running backend. Run after the 2.6/2.7 live
// checks so donations exist. The charity reports one of its donations; the administrator resolves it, reads the action log
// and changes a reminder setting (then puts it back).
//
//   cd backend; uvicorn app.main:app
//   cd mobile;  flutter test test_live/am_api_live_test.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1 \
//                 --dart-define=SEED_PASSWORD=<the value of SEED_PASSWORD in backend/app/seed.py>
import 'package:flutter_test/flutter_test.dart';
import 'package:ne3meh/core/api/api_client.dart';
import 'package:ne3meh/core/config.dart';
import 'package:ne3meh/core/storage/token_store.dart';
import 'package:ne3meh/features/am/data/api_admin_repository.dart';
import 'package:ne3meh/features/am/data/models.dart';
import 'package:ne3meh/features/auth/data/api_auth_repository.dart';
import 'package:ne3meh/features/dcc/data/api_donation_repository.dart';
import 'package:ne3meh/features/dcc/data/models.dart';
import 'package:ne3meh/features/dcm/providers/dcm_providers.dart' show newClientRequestId;
import 'package:ne3meh/features/orr/data/models.dart' show ReportStatus;

const _seedPassword = String.fromEnvironment('SEED_PASSWORD');

Future<ApiClient> _client(String email) async {
  final tokens = MemoryTokenStore();
  final client = ApiClient(tokenStore: tokens, baseUrl: AppConfig.apiBaseUrl);
  await ApiAuthRepository(client, tokens).login(email, _seedPassword);
  return client;
}

void main() {
  test('demo: the administrator home shows live counts; a donation report is resolved; the action log and a reminder setting', () async {
    expect(_seedPassword, isNotEmpty, reason: 'pass --dart-define=SEED_PASSWORD=…');
    final admin = ApiAdminRepository(await _client('admin@ne3meh.test'));
    final before = await admin.dashboard();

    // The charity reports a donation it is part of (any view; the queue takes both types).
    final charity = ApiDonationRepository(await _client('receiver@ne3meh.test'));
    final mine = [...(await charity.list()).items, ...(await charity.list(view: DonationView.completed)).items];
    expect(mine, isNotEmpty, reason: 'run the 2.6 live check first');
    final d = await charity.get(mine.first.id);
    if (d.myOpenReport == null) {
      await charity.report(d.id, ProblemType.other, 'Live check: please confirm the pickup contact.', clientRequestId: newClientRequestId());
    }
    final after = await admin.dashboard();
    expect(after.unresolvedReports, greaterThanOrEqualTo(before.unresolvedReports));
    expect(after.unresolvedReports, greaterThan(0)); // live count

    final open = (await admin.reports(type: 'DONATION', status: ReportStatus.open)).items.firstWhere((r) => r.donationId == d.id);
    await admin.addNote(open.id, 'Called both sides.');
    await admin.investigate(open.id);
    final resolved = await admin.resolve(open.id, 'Contact confirmed by phone.');
    expect((resolved.status, resolved.resolutionText, resolved.notes.length), (ReportStatus.resolved, 'Contact confirmed by phone.', 1));

    final log = await admin.actionLog(filters: const ActionLogFilters(action: 'REPORT'));
    expect(log.items.map((a) => a.action).take(3), ['REPORT_RESOLVED', 'REPORT_INVESTIGATING', 'REPORT_NOTE_ADDED']);

    final s = await admin.settings();
    final changed = await admin.updateSettings({...s.values, 'collection_reminder_first_hours': 12}, s.schedule, expectedVersion: s.version);
    expect((changed.values['collection_reminder_first_hours'], changed.version), (12, s.version + 1));
    final history = await admin.settingsHistory();
    expect(history.items.first.changes.any((c) => c.$1 == 'collection_reminder_first_hours' && c.$2 == '${s.values['collection_reminder_first_hours']}'),
        isTrue);
    await admin.updateSettings(s.values, s.schedule, expectedVersion: changed.version); // put it back

    final m = await admin.monitoring(DateTime(2026, 11, 1), DateTime(2026, 11, 30));
    expect(m.accountsActive, greaterThan(0));
  }, timeout: const Timeout(Duration(minutes: 2)));
}
