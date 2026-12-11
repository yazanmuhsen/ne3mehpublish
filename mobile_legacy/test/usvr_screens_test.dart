import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/features/ovam/data/mock_backend.dart';
import 'package:ne3meh/features/usvr/data/mock_volunteer_store.dart';
import 'package:ne3meh/features/usvr/data/models.dart';
import 'package:ne3meh/l10n/app_localizations.dart';

import 'helpers.dart';

/// Module 2.16 screens against the MockRepository (STEP 3). The clock starts 2026-12-01 09:00 in Amman.
void main() {
  setUpAll(initDates);

  late AppLocalizations en;
  late AppLocalizations ar;
  setUpAll(() async {
    en = await AppLocalizations.delegate.load(const Locale('en'));
    ar = await AppLocalizations.delegate.load(const Locale('ar'));
  });

  var now = DateTime.utc(2026, 12, 1, 6);

  Future<MockVolunteerStore> open(WidgetTester tester, String email, {List<DateTime>? dates}) async {
    now = DateTime.utc(2026, 12, 1, 6);
    final backend = MockBackend(clock: () => now);
    final store = MockVolunteerStore(backend);
    final queue = [...?dates];
    await pumpApp(tester, backend: backend, volunteering: store,
        datePicker: dates == null ? null : (context, {required initial, required first, required last}) async => queue.removeAt(0),
        timePicker: (context, {required initial}) async => initial == '09:00' ? '10:00' : '14:00');
    await logIn(tester, email);
    return store;
  }

  Future<void> go(WidgetTester tester, String path) async {
    GoRouter.of(tester.element(find.byType(Scaffold).first)).push(path);
    await tester.pumpAndSettle();
  }

  void as(MockVolunteerStore s, String email) => s.backend.login(email, MockBackend.password);

  ApplicationInput app(int count, {bool declared = true}) =>
      ApplicationInput(participantCount: count, contactName: 'Rana Haddad', contactPhone: '+962776661234', declaration: declared);

  group('charity (FR-USVR-01/02/09)', () {
    testWidgets('FR-USVR-01: a charity publishes an opportunity; it is Open and every Approved provider is notified', (tester) async {
      final store = await open(tester, 'receiver@ne3meh.test', dates: [DateTime(2026, 12, 12)]);
      await tapVisible(tester, find.byKey(const Key('home-opportunities')));
      await tapVisible(tester, find.byKey(const Key('opp-new')));
      await tester.enterText(find.byKey(const Key('opp-title')), 'Food parcel packing day');
      await tester.enterText(find.byKey(const Key('opp-activity_description')), 'Packing 300 parcels.');
      await tester.enterText(find.byKey(const Key('opp-responsibilities')), 'Sorting and packing.');
      await tester.enterText(find.byKey(const Key('opp-volunteers_needed')), '٢٠'); // Eastern digits normalized
      await tester.enterText(find.byKey(const Key('opp-minimum_age')), '14');
      await tapVisible(tester, find.byKey(const Key('opp-date')));
      await tapVisible(tester, find.byKey(const Key('opp-save')));
      expect(find.text(ar.oppSaved), findsOneWidget);
      expect(find.text(ar.oppStatusOpen), findsOneWidget);
      expect(find.text(ar.oppMinAgeLine('14')), findsOneWidget);
      expect(store.backend.unreadFor('school@ne3meh.test'), greaterThan(0)); // OPPORTUNITY_PUBLISHED
      expect(store.backend.unreadFor('volunteer@ne3meh.test'), greaterThan(0));
    });

    testWidgets('FR-USVR-01/09: title length, end after start, not before today; needed not below accepted; cancel needs a reason',
        (tester) async {
      final store = await open(tester, 'receiver@ne3meh.test');
      OpportunityInput input({String title = 'Clothes sorting', int needed = 6, DateTime? date, String end = '13:00'}) => OpportunityInput(
          title: title, activity: 'Sorting', responsibilities: 'Folding', volunteersNeeded: needed, addressText: 'Amman', latitude: 32.0,
          longitude: 35.9, date: date ?? DateTime(2026, 12, 5), startTime: '09:00', endTime: end);
      expect(() => store.create(input(title: 'Bad'), clientRequestId: 'a'), throwsA(isA<ApiException>().having((e) => e.fields.single.field, 'f', 'title')));
      expect(() => store.create(input(end: '08:00'), clientRequestId: 'b'), throwsA(isA<ApiException>().having((e) => e.fields.single.field, 'f', 'end_time')));
      expect(() => store.create(input(date: DateTime(2026, 11, 30)), clientRequestId: 'c'),
          throwsA(isA<ApiException>().having((e) => e.fields.single.field, 'f', 'date')));
      as(store, 'school@ne3meh.test');
      store.apply('mock-opp-b', app(5), clientRequestId: 'x');
      as(store, 'receiver@ne3meh.test');
      store.accept(store.applications('mock-opp-b').items.single.id);
      final o = store.get('mock-opp-b');
      expect(() => store.update(o.id, input(needed: 4), expectedVersion: o.version),
          throwsA(isA<ApiException>().having((e) => e.fields.single.field, 'f', 'volunteers_needed')));
      expect(() => store.update(o.id, input(needed: 6), expectedVersion: 99), throwsA(isA<ApiException>().having((e) => e.code, 'c', 'OPPORTUNITY_CHANGED')));
      expect(store.update(o.id, input(needed: 5), expectedVersion: o.version).status, OpportunityStatus.filled); // re-evaluated
      expect(() => store.cancel(o.id, '  '), throwsA(isA<ApiException>()));
      expect(store.cancel(o.id, 'Venue unavailable.').status, OpportunityStatus.cancelled);
      as(store, 'school@ne3meh.test');
      expect(store.myApplications().items.single.status, ApplicationStatus.cancelled);
    });
  });

  group('providers (FR-USVR-04/06, AC-USVR-01)', () {
    testWidgets('FR-USVR-04/06: a school finds an opportunity and applies with 12; contact prefilled; the declaration is required',
        (tester) async {
      final store = await open(tester, 'school@ne3meh.test');
      await tapVisible(tester, find.byKey(const Key('home-find-opportunities')));
      expect(find.byKey(const Key('opp-mock-opp-b')), findsOneWidget); // soonest first
      await tester.enterText(find.byKey(const Key('opps-search')), 'يوم');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('opp-mock-opp-b')), findsNothing);
      await tapVisible(tester, find.byKey(const Key('opp-mock-opp-a')));
      await tapVisible(tester, find.byKey(const Key('opp-apply')));
      expect(find.text('Rana Haddad'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('apply-count')), '12');
      await tapVisible(tester, find.byKey(const Key('apply-send')));
      expect(find.text(en.fieldRequired), findsOneWidget); // declaration
      await tapVisible(tester, find.byKey(const Key('apply-declaration')));
      await tapVisible(tester, find.byKey(const Key('apply-send')));
      expect(find.text(en.appMine(en.appStatusPending)), findsOneWidget);
      expect(() => store.apply('mock-opp-a', app(3), clientRequestId: 'again'), throwsA(isA<ApiException>().having((e) => e.code, 'c', 'ALREADY_EXISTS')));
      expect(store.backend.unreadFor('receiver@ne3meh.test'), greaterThan(0)); // APPLICATION_RECEIVED
    });

    testWidgets('AC-USVR-01: an independent account with 4 participants cannot apply; with 6 it may apply for up to 6', (tester) async {
      final store = await open(tester, 'volunteer@ne3meh.test');
      store.backend.setParticipants('mock-6', 4);
      expect(() => store.apply('mock-opp-a', app(4), clientRequestId: 'a'),
          throwsA(isA<ApiException>().having((e) => e.code, 'c', 'PARTICIPANTS_BELOW_MINIMUM')));
      store.backend.setParticipants('mock-6', 6);
      expect(() => store.apply('mock-opp-a', app(7), clientRequestId: 'b'),
          throwsA(isA<ApiException>().having((e) => e.fields.single.field, 'f', 'participant_count')));
      expect(store.apply('mock-opp-a', app(6), clientRequestId: 'c').participantCount, 6);
    });
  });

  testWidgets('AC-USVR-02: 20 needed; 12 and 8 accepted → Filled with contacts; withdrawing 8 → Open', (tester) async {
    final store = await open(tester, 'receiver@ne3meh.test');
    as(store, 'school@ne3meh.test');
    store.apply('mock-opp-a', app(12), clientRequestId: 's');
    as(store, 'volunteer@ne3meh.test');
    final indep = store.apply('mock-opp-a', ApplicationInput(participantCount: 8, contactName: 'Lina Nasser', contactPhone: '+962799991234',
        declaration: true), clientRequestId: 'v');
    as(store, 'receiver@ne3meh.test');
    await go(tester, '/opportunities/mock-opp-a');
    for (final a in store.applications('mock-opp-a').items) {
      await tapVisible(tester, find.byKey(Key('app-accept-${a.id}')));
    }
    expect(find.text(ar.oppStatusFilled), findsOneWidget);
    expect(find.byKey(Key('app-contact-${indep.id}')), findsOneWidget); // the provider's contact for the charity
    as(store, 'volunteer@ne3meh.test');
    expect(store.myApplications().items.single.contact?.phone, '+962795551234'); // the charity's profile phone
    store.withdraw(indep.id);
    expect(store.statusOf('mock-opp-a'), 'OPEN');
  });

  testWidgets('FR-USVR-07: accepting over the number needed asks for confirmation', (tester) async {
    final store = await open(tester, 'receiver@ne3meh.test');
    as(store, 'school@ne3meh.test');
    store.apply('mock-opp-b', app(6), clientRequestId: 's');
    as(store, 'volunteer@ne3meh.test');
    store.apply('mock-opp-b', app(5), clientRequestId: 'v');
    as(store, 'receiver@ne3meh.test');
    final apps = store.applications('mock-opp-b').items;
    store.accept(apps.first.id);
    expect(() => store.accept(apps.last.id), throwsA(isA<ApiException>().having((e) => e.code, 'c', 'CONFIRMATION_REQUIRED')));
    await go(tester, '/opportunities/mock-opp-b');
    await tapVisible(tester, find.byKey(Key('app-accept-${apps.last.id}')));
    expect(find.text(ar.appOverCapacity), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('dialog-confirm')));
    expect(store.applications('mock-opp-b').items.every((a) => a.status == ApplicationStatus.accepted), isTrue);
  });

  testWidgets('FR-USVR-10: after the end time the charity records attendance for each accepted application, then Completed', (tester) async {
    final store = await open(tester, 'school@ne3meh.test');
    final a = store.apply('mock-opp-b', app(5), clientRequestId: 's');
    as(store, 'receiver@ne3meh.test');
    store.accept(a.id);
    expect(() => store.complete('mock-opp-b', {a.id: 5}), throwsA(isA<ApiException>().having((e) => e.code, 'c', 'INVALID_STATUS')));
    now = DateTime.utc(2026, 12, 5, 12); // 15:00 in Amman on the day, after 13:00
    expect(() => store.complete('mock-opp-b', {a.id: 6}), throwsA(isA<ApiException>().having((e) => e.fields.single.field, 'f', 'attendance')));
    expect(store.complete('mock-opp-b', {a.id: 4}).status, OpportunityStatus.completed);
    as(store, 'school@ne3meh.test');
    expect(store.myApplications().items.single.attendedCount, 4);
    expect(() => store.withdraw(a.id), throwsA(isA<ApiException>()));
  });

  testWidgets('FR-BIA-02: browse and the opportunity page are RTL and fit 360 dp at 200% text', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 740 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, 'receiver@ne3meh.test');
    await go(tester, '/opportunities/mock-opp-a');
    expect(directionOf(tester), TextDirection.rtl);
    expect(tester.takeException(), isNull);
    await go(tester, '/opportunities/new');
    expect(tester.takeException(), isNull);
  });
}
