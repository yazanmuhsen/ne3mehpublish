import 'dart:math' as math;

import '../../../core/api/api_exception.dart';
import '../../auth/data/models.dart';
import '../../dcm/data/models.dart' show formatApiDate;
import '../../dcm/data/offer_rules.dart' show ammanNow;
import '../../ovam/data/mock_backend.dart';
import '../../ovam/data/models.dart' show PageResult;
import 'models.dart';

/// In-memory stand-in for the module 2.16 backend (docs/contracts/usvr.md), answering in the contract's JSON.
class MockVolunteerStore {
  MockVolunteerStore(this.backend, {bool seed = true}) {
    if (seed) _seed();
  }

  final MockBackend backend;
  final List<Map<String, dynamic>> _opps = [];
  final List<Map<String, dynamic>> _apps = [];
  int _ids = 1;

  // ------------------------------------------------------------------------------------ time (Asia/Amman wall time)

  DateTime get _nowAmman => backend.now.toUtc().add(const Duration(hours: 3));
  DateTime get _today => ammanNow(backend.now).today;
  DateTime _at(Map<String, dynamic> o, String key) {
    final d = DateTime.parse(o['date'] as String);
    final t = o[key] as String;
    return DateTime(d.year, d.month, d.day, int.parse(t.substring(0, 2)), int.parse(t.substring(3, 5)));
  }

  bool _started(Map<String, dynamic> o) => !_at(o, 'start_time').isAfter(_nowAmman);
  bool _ended(Map<String, dynamic> o) => !_at(o, 'end_time').isAfter(_nowAmman);
  bool _beforeDate(Map<String, dynamic> o) => _today.isBefore(DateTime.parse(o['date'] as String));

  // ------------------------------------------------------------------------------------ helpers

  static Never _field(String field, String code) =>
      throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: [FieldError(field, code)]);
  static Never _status(String s) => throw ApiException('INVALID_STATUS', statusCode: 409, currentStatus: s);

  Account _me({OrgType? type}) {
    final me = backend.me();
    if (me.isAdmin) throw const ApiException('FORBIDDEN', statusCode: 403);
    if (me.status != AccountStatus.approved) throw const ApiException('ACCOUNT_NOT_APPROVED', statusCode: 403);
    if (type != null && me.orgType != type) throw const ApiException('FORBIDDEN', statusCode: 403);
    return me;
  }

  int _accepted(String oppId) =>
      _apps.where((a) => a['opp'] == oppId && a['status'] == 'ACCEPTED').fold(0, (s, a) => s + (a['count'] as int));

  Map<String, dynamic> _charityJson(String id) {
    final a = backend.view(id);
    return {'id': a.id, 'name': a.name, 'org_type': a.orgType?.api, 'kind': null, 'description': a.description, 'logo_url': null,
            'tags': backend.tagsFor?.call(id) ?? const [], 'rating': null};
  }

  Opportunity _out(Map<String, dynamic> o) {
    final me = backend.me();
    final mine = me.isAdmin ? null : _apps.where((a) => a['opp'] == o['id'] && a['provider'] == me.id).firstOrNull;
    int? km;
    if (me.orgType == OrgType.volunteerProvider && me.latitude != null) {
      final dLat = (me.latitude! - (o['latitude'] as double)).abs() * 111;
      final dLon = (me.longitude! - (o['longitude'] as double)).abs() * 94;
      km = math.sqrt(dLat * dLat + dLon * dLon).round();
    }
    return Opportunity.fromJson({
      ...o, 'charity': _charityJson(o['charity'] as String), 'accepted_participants': _accepted(o['id'] as String),
      'approx_distance_km': km, 'my_application_id': mine?['id'],
    });
  }

  Application _appOut(Map<String, dynamic> a) {
    final me = backend.me();
    final o = _opps.firstWhere((x) => x['id'] == a['opp']);
    final provider = backend.view(a['provider'] as String);
    Map<String, dynamic>? contact;
    if (a['status'] == 'ACCEPTED') {
      if (me.id == a['provider']) {
        final c = backend.view(o['charity'] as String);
        contact = {'name': c.contactPersonName, 'phone': c.phone};
      } else {
        contact = {'name': a['contact_name'], 'phone': a['contact_phone']};
      }
    }
    return Application.fromJson({
      ...a, 'opportunity_id': a['opp'], 'opportunity_title': o['title'], 'participant_count': a['count'],
      'provider': {'id': provider.id, 'name': provider.name, 'kind': provider.kind?.api}, 'counterpart_contact': contact,
    });
  }

  PageResult<T> _page<T>(List<T> all, int page) => PageResult(items: all.skip((page - 1) * 20).take(20).toList(), page: page, total: all.length);

  void _notify(Iterable<String> ids, String event, Map<String, dynamic> o) {
    for (final id in ids.toSet()) {
      backend.notify(id, event, {'opportunity_id': o['id'], 'title': o['title']});
    }
  }

  void _reevaluate(Map<String, dynamic> o) {
    if (o['status'] != 'OPEN' && o['status'] != 'FILLED') return;
    o['status'] = _accepted(o['id'] as String) >= (o['needed'] as int) ? 'FILLED' : 'OPEN';
  }

  Map<String, dynamic> _check(OpportunityInput i) {
    final title = i.title.trim();
    if (title.length < 5 || title.length > 100) _field('title', 'LENGTH_INVALID');
    if (i.activity.trim().isEmpty) _field('activity_description', 'FIELD_REQUIRED');
    if (i.activity.trim().length > 1000) _field('activity_description', 'LENGTH_INVALID');
    if (i.responsibilities.trim().isEmpty) _field('responsibilities', 'FIELD_REQUIRED');
    if (i.responsibilities.trim().length > 1000) _field('responsibilities', 'LENGTH_INVALID');
    final n = i.volunteersNeeded ?? _field('volunteers_needed', 'FIELD_REQUIRED');
    if (n < 1 || n > 500) _field('volunteers_needed', 'VALUE_OUT_OF_RANGE');
    if (i.addressText.trim().isEmpty) _field('address_text', 'FIELD_REQUIRED');
    if (i.latitude == null || i.longitude == null) _field('latitude', 'FIELD_REQUIRED');
    if (i.date.isBefore(_today)) _field('date', 'VALUE_OUT_OF_RANGE');
    if (i.endTime.compareTo(i.startTime) <= 0) _field('end_time', 'VALUE_OUT_OF_RANGE');
    if ((i.requiredSkills ?? '').trim().length > 300) _field('required_skills', 'LENGTH_INVALID');
    if (i.minimumAge != null && (i.minimumAge! < 5 || i.minimumAge! > 99)) _field('minimum_age', 'VALUE_OUT_OF_RANGE');
    final j = i.toJson();
    return {
      'title': j['title'], 'activity_description': j['activity_description'], 'responsibilities': j['responsibilities'], 'needed': n,
      'volunteers_needed': n, 'address_text': j['address_text'], 'latitude': i.latitude, 'longitude': i.longitude, 'date': j['date'],
      'start_time': i.startTime, 'end_time': i.endTime, 'required_skills': j['required_skills'], 'minimum_age': i.minimumAge,
    };
  }

  Map<String, dynamic> _own(String id) {
    final me = _me(type: OrgType.receiver);
    final o = _opps.where((x) => x['id'] == id && x['charity'] == me.id).firstOrNull;
    return o ?? (throw const ApiException('NOT_FOUND', statusCode: 404));
  }

  // ------------------------------------------------------------------------------------ opportunities

  Opportunity create(OpportunityInput input, {required String clientRequestId}) {
    final me = _me(type: OrgType.receiver);
    final again = _opps.where((o) => o['charity'] == me.id && o['crid'] == clientRequestId).firstOrNull;
    if (again != null) return _out(again);
    final o = {'id': 'mock-opp-${_ids++}', 'charity': me.id, 'crid': clientRequestId, 'status': 'OPEN', 'version': 1,
               'created_at': backend.now.toIso8601String(), 'cancel_reason': null, ..._check(input)};
    _opps.add(o);
    _notify(backend.approvedProviders(), 'OPPORTUNITY_PUBLISHED', o);
    return _out(o);
  }

  Opportunity update(String id, OpportunityInput input, {required int expectedVersion}) {
    final o = _own(id);
    if (!(o['status'] == 'OPEN' || o['status'] == 'FILLED') || !_beforeDate(o)) _status(o['status'] as String);
    if (o['version'] != expectedVersion) throw ApiException('OPPORTUNITY_CHANGED', statusCode: 409, currentVersion: o['version'] as int);
    final values = _check(input);
    if ((values['needed'] as int) < _accepted(id)) _field('volunteers_needed', 'VALUE_OUT_OF_RANGE');
    final changed = values.entries.where((e) => o[e.key] != e.value).map((e) => e.key).toSet();
    if (changed.isEmpty) return _out(o);
    final where = changed.intersection({'date', 'start_time', 'end_time', 'address_text', 'latitude', 'longitude'}).isNotEmpty;
    o
      ..addAll(values)
      ..['version'] = (o['version'] as int) + 1;
    _reevaluate(o);
    if (where) {
      _notify([for (final a in _apps) if (a['opp'] == id && (a['status'] == 'PENDING' || a['status'] == 'ACCEPTED')) a['provider'] as String],
          'OPPORTUNITY_CHANGED', o);
    }
    return _out(o);
  }

  Opportunity cancel(String id, String reason) {
    final o = _own(id);
    final text = reason.trim();
    if (text.isEmpty) _field('reason', 'REASON_REQUIRED');
    if (text.length > 500) _field('reason', 'LENGTH_INVALID');
    if (!(o['status'] == 'OPEN' || o['status'] == 'FILLED')) _status(o['status'] as String);
    final affected = [for (final a in _apps) if (a['opp'] == id && (a['status'] == 'PENDING' || a['status'] == 'ACCEPTED')) a];
    for (final a in affected) {
      a['status'] = 'CANCELLED';
    }
    o
      ..['status'] = 'CANCELLED'
      ..['cancel_reason'] = text;
    _notify([for (final a in affected) a['provider'] as String], 'OPPORTUNITY_CANCELLED', o);
    return _out(o);
  }

  Opportunity complete(String id, Map<String, int> attendance) {
    final o = _own(id);
    if (!(o['status'] == 'OPEN' || o['status'] == 'FILLED') || !_ended(o)) _status(o['status'] as String);
    final accepted = [for (final a in _apps) if (a['opp'] == id && a['status'] == 'ACCEPTED') a];
    if (attendance.keys.toSet().length != accepted.length || !accepted.every((a) => attendance.containsKey(a['id']))) {
      _field('attendance', 'VALUE_OUT_OF_RANGE');
    }
    for (final a in accepted) {
      final n = attendance[a['id']]!;
      if (n < 0 || n > (a['count'] as int)) _field('attendance', 'VALUE_OUT_OF_RANGE');
    }
    for (final a in accepted) {
      a['attended_count'] = attendance[a['id']];
    }
    for (final a in _apps.where((a) => a['opp'] == id && a['status'] == 'PENDING')) {
      a['status'] = 'CLOSED';
    }
    o['status'] = 'COMPLETED';
    return _out(o);
  }

  Opportunity get(String id) {
    final me = backend.me();
    final o = _opps.where((x) => x['id'] == id).firstOrNull ?? (throw const ApiException('NOT_FOUND', statusCode: 404));
    if (me.isAdmin || o['charity'] == me.id) return _out(o);
    _me();
    final applied = _apps.any((a) => a['opp'] == id && a['provider'] == me.id);
    final open = (o['status'] == 'OPEN' || o['status'] == 'FILLED') && !_started(o);
    if (me.orgType == OrgType.volunteerProvider && (applied || open)) return _out(o);
    throw const ApiException('NOT_FOUND', statusCode: 404);
  }

  PageResult<Opportunity> browse({BrowseFilters filters = const BrowseFilters(), int page = 1}) {
    final me = _me(type: OrgType.volunteerProvider);
    if (filters.from != null && filters.to != null && filters.to!.isBefore(filters.from!)) _field('to', 'VALUE_OUT_OF_RANGE');
    final q = (filters.q ?? '').trim().toLowerCase();
    final all = [
      for (final o in _opps)
        if (o['status'] == 'OPEN' && !_started(o) && backend.view(o['charity'] as String).status == AccountStatus.approved) o,
    ].where((o) {
      final d = DateTime.parse(o['date'] as String);
      if (filters.from != null && d.isBefore(filters.from!)) return false;
      if (filters.to != null && d.isAfter(filters.to!)) return false;
      if (q.isNotEmpty && !'${o['title']} ${o['activity_description']} ${o['responsibilities']} ${backend.view(o['charity'] as String).name}'
          .toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).map(_out).where((o) => filters.maxKm == null || me.latitude == null || (o.approxKm ?? 0) <= filters.maxKm!).toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    return _page(all, page);
  }

  PageResult<Opportunity> mine({OpportunityStatus? status, int page = 1}) {
    final me = _me(type: OrgType.receiver);
    final all = [for (final o in _opps) if (o['charity'] == me.id && (status == null || o['status'] == status.api)) _out(o)]
      ..sort((a, b) => b.start.compareTo(a.start));
    return _page(all, page);
  }

  PageResult<Opportunity> adminList({OpportunityStatus? status, int page = 1}) {
    if (!backend.me().isAdmin) throw const ApiException('FORBIDDEN', statusCode: 403);
    final all = [for (final o in _opps) if (status == null || o['status'] == status.api) _out(o)]..sort((a, b) => b.start.compareTo(a.start));
    return _page(all, page);
  }

  // ------------------------------------------------------------------------------------ applications

  PageResult<Application> applications(String opportunityId, {int page = 1}) {
    final me = backend.me();
    if (!me.isAdmin) _own(opportunityId);
    final all = [for (final a in _apps) if (a['opp'] == opportunityId) _appOut(a)];
    return _page(all, page);
  }

  Application apply(String opportunityId, ApplicationInput input, {required String clientRequestId}) {
    final me = _me(type: OrgType.volunteerProvider);
    final again = _apps.where((a) => a['provider'] == me.id && a['crid'] == clientRequestId).firstOrNull;
    if (again != null) return _appOut(again);
    get(opportunityId);
    final o = _opps.firstWhere((x) => x['id'] == opportunityId);
    if (o['status'] != 'OPEN' || _started(o)) _status(o['status'] as String);
    final count = input.participantCount ?? _field('participant_count', 'FIELD_REQUIRED');
    if (me.kind == ProviderKind.independent && ((me.participantCount ?? 0) < 5 || count < 5)) {
      throw const ApiException('PARTICIPANTS_BELOW_MINIMUM', statusCode: 400);
    }
    if (count < 1 || count > (o['needed'] as int) || (me.kind == ProviderKind.independent && count > me.participantCount!)) {
      _field('participant_count', 'VALUE_OUT_OF_RANGE');
    }
    if ((input.note ?? '').trim().length > 500) _field('note', 'LENGTH_INVALID');
    final name = input.contactName.trim();
    if (name.length < 2 || name.length > 100) _field('contact_name', 'LENGTH_INVALID');
    if (!RegExp(r'^\+?[0-9]{8,15}$').hasMatch(input.contactPhone.trim())) _field('contact_phone', 'INVALID_FORMAT');
    if (!input.declaration) _field('declaration_accepted', 'FIELD_REQUIRED');
    if (_apps.any((a) => a['opp'] == opportunityId && a['provider'] == me.id)) throw const ApiException('ALREADY_EXISTS', statusCode: 409);
    final a = {'id': 'mock-app-${_ids++}', 'opp': opportunityId, 'provider': me.id, 'crid': clientRequestId, 'count': count,
               'note': (input.note ?? '').trim().isEmpty ? null : input.note!.trim(), 'contact_name': name, 'contact_phone': input.contactPhone.trim(),
               'status': 'PENDING', 'decision_reason': null, 'attended_count': null, 'created_at': backend.now.toIso8601String()};
    _apps.add(a);
    _notify([o['charity'] as String], 'APPLICATION_RECEIVED', o);
    return _appOut(a);
  }

  PageResult<Application> myApplications({ApplicationStatus? status, int page = 1}) {
    final me = _me(type: OrgType.volunteerProvider);
    final all = [for (final a in _apps.reversed) if (a['provider'] == me.id && (status == null || a['status'] == status.api)) _appOut(a)];
    return _page(all, page);
  }

  (Map<String, dynamic>, Map<String, dynamic>) _decidable(String applicationId) {
    final me = _me(type: OrgType.receiver);
    final a = _apps.where((x) => x['id'] == applicationId).firstOrNull ?? (throw const ApiException('NOT_FOUND', statusCode: 404));
    final o = _opps.firstWhere((x) => x['id'] == a['opp']);
    if (o['charity'] != me.id) throw const ApiException('NOT_FOUND', statusCode: 404);
    if (a['status'] != 'PENDING') _status(a['status'] as String);
    if (!(o['status'] == 'OPEN' || o['status'] == 'FILLED') || _started(o)) _status(o['status'] as String);
    return (a, o);
  }

  Application accept(String applicationId, {bool confirmOverCapacity = false}) {
    final (a, o) = _decidable(applicationId);
    if (_accepted(o['id'] as String) + (a['count'] as int) > (o['needed'] as int) && !confirmOverCapacity) {
      throw const ApiException('CONFIRMATION_REQUIRED', statusCode: 409);
    }
    a['status'] = 'ACCEPTED';
    _reevaluate(o);
    _notify([a['provider'] as String], 'APPLICATION_ACCEPTED', o);
    return _appOut(a);
  }

  Application reject(String applicationId, {String? reason}) {
    final (a, o) = _decidable(applicationId);
    if ((reason ?? '').trim().length > 500) _field('reason', 'LENGTH_INVALID');
    a
      ..['status'] = 'REJECTED'
      ..['decision_reason'] = (reason ?? '').trim().isEmpty ? null : reason!.trim();
    _notify([a['provider'] as String], 'APPLICATION_REJECTED', o);
    return _appOut(a);
  }

  Application withdraw(String applicationId) {
    final me = _me(type: OrgType.volunteerProvider);
    final a = _apps.where((x) => x['id'] == applicationId && x['provider'] == me.id).firstOrNull ??
        (throw const ApiException('NOT_FOUND', statusCode: 404));
    final o = _opps.firstWhere((x) => x['id'] == a['opp']);
    if (!(a['status'] == 'PENDING' || a['status'] == 'ACCEPTED') || _started(o)) _status(a['status'] as String);
    final wasAccepted = a['status'] == 'ACCEPTED';
    a['status'] = 'WITHDRAWN';
    if (wasAccepted && o['status'] == 'FILLED' && _accepted(o['id'] as String) < (o['needed'] as int) && _beforeDate(o)) {
      o['status'] = 'OPEN'; // AC-USVR-02
    }
    _notify([o['charity'] as String], 'APPLICATION_WITHDRAWN', o);
    return _appOut(a);
  }

  // ------------------------------------------------------------------------------------ test hooks

  String statusOf(String opportunityId) => _opps.firstWhere((o) => o['id'] == opportunityId)['status'] as String;

  // ------------------------------------------------------------------------------------ seed

  void _seed() {
    String day(int n) => formatApiDate(_today.add(Duration(days: n)));
    Map<String, dynamic> opp(String id, String title, int needed, int inDays, {String status = 'OPEN'}) => {
      'id': id, 'charity': 'mock-3', 'crid': id, 'status': status, 'version': 1, 'created_at': backend.now.toIso8601String(),
      'cancel_reason': null, 'title': title, 'activity_description': 'تجهيز وتغليف الطرود الغذائية للأسر المستفيدة.',
      'responsibilities': 'الفرز والتغليف والتحميل.', 'needed': needed, 'volunteers_needed': needed,
      'address_text': 'شارع الجامعة 45، عمّان', 'latitude': 32.0136, 'longitude': 35.8711, 'date': day(inDays),
      'start_time': '09:00', 'end_time': '13:00', 'required_skills': null, 'minimum_age': 14,
    };
    _opps.addAll([
      opp('mock-opp-a', 'يوم تغليف الطرود الغذائية', 20, 10),
      opp('mock-opp-b', 'Winter clothes sorting', 6, 4),
    ]);
  }
}
