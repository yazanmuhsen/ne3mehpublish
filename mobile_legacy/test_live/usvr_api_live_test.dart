// Live integration check for module 2.16 (STEP 7): ApiVolunteerRepository against a running backend. Each run publishes
// a new opportunity (two weeks ahead) and cancels it at the end, so the demo database stays tidy.
//
//   cd backend; uvicorn app.main:app
//   cd mobile;  flutter test test_live/usvr_api_live_test.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1 \
//                 --dart-define=SEED_PASSWORD=<the value of SEED_PASSWORD in backend/app/seed.py>
import 'package:flutter_test/flutter_test.dart';
import 'package:ne3meh/core/api/api_client.dart';
import 'package:ne3meh/core/config.dart';
import 'package:ne3meh/core/storage/token_store.dart';
import 'package:ne3meh/features/auth/data/api_auth_repository.dart';
import 'package:ne3meh/features/dcm/data/offer_rules.dart' show ammanNow;
import 'package:ne3meh/features/dcm/providers/dcm_providers.dart' show newClientRequestId;
import 'package:ne3meh/features/usvr/data/api_volunteer_repository.dart';
import 'package:ne3meh/features/usvr/data/models.dart';

const _seedPassword = String.fromEnvironment('SEED_PASSWORD');

Future<ApiVolunteerRepository> _repo(String email) async {
  final tokens = MemoryTokenStore();
  final client = ApiClient(tokenStore: tokens, baseUrl: AppConfig.apiBaseUrl);
  await ApiAuthRepository(client, tokens).login(email, _seedPassword);
  return ApiVolunteerRepository(client);
}

void main() {
  test('demo: a charity posts; a school applies with 12, an independent group with 8; both accepted → Filled; a withdrawal → Open',
      () async {
    expect(_seedPassword, isNotEmpty, reason: 'pass --dart-define=SEED_PASSWORD=…');
    final day = ammanNow(DateTime.now().toUtc()).today.add(const Duration(days: 14));

    final charity = await _repo('receiver@ne3meh.test');
    final o = await charity.create(OpportunityInput(
      title: 'يوم تغليف الطرود الغذائية', activity: 'تجهيز 300 طرد غذائي للأسر.', responsibilities: 'الفرز والتغليف والتحميل.',
      volunteersNeeded: 20, addressText: 'شارع الجامعة 45، عمّان', latitude: 32.0136, longitude: 35.8711, date: day,
      startTime: '09:00', endTime: '13:00', minimumAge: 14,
    ), clientRequestId: newClientRequestId());
    expect(o.status, OpportunityStatus.open);

    final school = await _repo('school@ne3meh.test');
    expect((await school.browse()).items.map((x) => x.id), contains(o.id));
    final s = await school.apply(o.id, const ApplicationInput(participantCount: 12, contactName: 'Rana Haddad', contactPhone: '+962776661234',
        declaration: true, note: 'Grade 11 with two teachers.'), clientRequestId: newClientRequestId());

    final group = await _repo('volunteer@ne3meh.test');
    final g = await group.apply(o.id, const ApplicationInput(participantCount: 8, contactName: 'Lina Nasser', contactPhone: '+962799991234',
        declaration: true), clientRequestId: newClientRequestId());

    expect((await charity.accept(s.id)).status, ApplicationStatus.accepted);
    final accepted = await charity.accept(g.id);
    expect(accepted.contact?.phone, '+962799991234'); // contacts after acceptance (FR-USVR-07)
    var detail = await charity.get(o.id);
    expect((detail.status, detail.acceptedParticipants), (OpportunityStatus.filled, 20)); // AC-USVR-02

    final mine = (await group.myApplications()).items.firstWhere((a) => a.id == g.id);
    expect(mine.contact, isNotNull); // the charity's profile contact
    expect((await group.withdraw(g.id)).status, ApplicationStatus.withdrawn);
    detail = await charity.get(o.id);
    expect((detail.status, detail.acceptedParticipants), (OpportunityStatus.open, 12)); // back to Open

    expect((await charity.cancel(o.id, 'Live check finished.')).status, OpportunityStatus.cancelled);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
