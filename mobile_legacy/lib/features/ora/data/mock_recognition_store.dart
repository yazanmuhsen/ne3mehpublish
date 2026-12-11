import '../../../core/api/api_exception.dart';
import '../../aidm/data/mock_match_store.dart';
import '../../auth/data/models.dart';
import '../../dcm/data/models.dart' show formatApiDate;
import '../../dcm/data/offer_rules.dart' show ammanNow;
import '../../ovam/data/mock_backend.dart';
import '../../ovam/data/models.dart' show PageResult;
import 'models.dart';

/// In-memory stand-in for the module 2.14 backend (docs/contracts/ora.md), answering in the contract's JSON.
/// The ranking is seeded (the mock has no donation history to compute it from); placements follow the
/// contract's rules (cap per day, Approved organization, FEATURED for Donators, effective end).
class MockRecognitionStore {
  MockRecognitionStore(this.backend, {MockMatchStore? matches, bool seed = true}) {
    matches?.featured = () => [for (final p in _active()) _json(p)];
    if (seed) _seed();
  }

  final MockBackend backend;
  final List<Map<String, dynamic>> _placements = [];
  int _ids = 1;
  int maxActive = 5;

  DateTime get _today => ammanNow(backend.now).today;

  // ------------------------------------------------------------------------------------ helpers

  void _admin() {
    if (!backend.me().isAdmin) throw const ApiException('FORBIDDEN', statusCode: 403);
  }

  void _approvedViewer() {
    final me = backend.me();
    if (!me.isAdmin && me.status != AccountStatus.approved) throw const ApiException('ACCOUNT_NOT_APPROVED', statusCode: 403);
  }

  static Never _field(String field, String code) =>
      throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: [FieldError(field, code)]);

  DateTime _d(Object v) => DateTime.parse(v as String);

  bool _covers(Map<String, dynamic> p, DateTime day) => !_d(p['start']).isAfter(day) && !_d(p['end']).isBefore(day);

  bool _orgApproved(String id) => backend.view(id).status == AccountStatus.approved;

  String _state(Map<String, dynamic> p) =>
      p['removed'] == true ? 'REMOVED' : (_d(p['end']).isBefore(_today) ? 'ENDED' : (_covers(p, _today) ? 'ACTIVE' : 'SCHEDULED'));

  List<Map<String, dynamic>> _active() => _placements.where((p) => _state(p) == 'ACTIVE' && _orgApproved(p['org'] as String)).toList()
    ..sort((a, b) {
      final l = (a['label'] as String).compareTo(b['label'] as String); // FEATURED before SPONSORED
      return l != 0 ? l : (a['start'] as String).compareTo(b['start'] as String);
    });

  Map<String, dynamic> _json(Map<String, dynamic> p) {
    final a = backend.view(p['org'] as String);
    return {
      'id': p['id'], 'organization': {'id': a.id, 'name': a.name, 'org_type': a.orgType?.api}, 'label': p['label'],
      'start_date': p['start'], 'end_date': p['end'], 'active_today': _state(p) == 'ACTIVE', 'version': p['version'],
      'created_at': p['created_at'],
    };
  }

  void _checkDates(PlacementInput input, {Map<String, dynamic>? current}) {
    final startChanged = current == null || formatApiDate(input.startDate) != current['start'];
    if (startChanged && input.startDate.isBefore(_today)) _field('start_date', 'VALUE_OUT_OF_RANGE');
    if (input.endDate.isBefore(input.startDate)) _field('end_date', 'VALUE_OUT_OF_RANGE');
  }

  void _checkCap(DateTime start, DateTime end, {String? except}) {
    for (var day = start; !day.isAfter(end); day = day.add(const Duration(days: 1))) {
      final n = _placements.where((p) => p['id'] != except && p['removed'] != true && _covers(p, day)).length;
      if (n >= maxActive) throw const ApiException('LIMIT_REACHED', statusCode: 409);
    }
  }

  // ------------------------------------------------------------------------------------ endpoints

  TopContributors topContributors(RankingPeriod period, {DateTime? from, DateTime? to}) {
    _approvedViewer();
    final anchor = from ?? _today;
    final (start, end) = switch (period) {
      RankingPeriod.month => (DateTime(anchor.year, anchor.month), DateTime(anchor.year, anchor.month + 1, 0)),
      RankingPeriod.quarter => (DateTime(anchor.year, (anchor.month - 1) ~/ 3 * 3 + 1), DateTime(anchor.year, (anchor.month - 1) ~/ 3 * 3 + 4, 0)),
      RankingPeriod.year => (DateTime(anchor.year), DateTime(anchor.year, 12, 31)),
      RankingPeriod.custom => (from ?? _field('from', 'FIELD_REQUIRED'), to ?? _field('to', 'FIELD_REQUIRED')),
    };
    if (end.isBefore(start)) _field('to', 'VALUE_OUT_OF_RANGE');
    final capped = end.isAfter(_today) ? _today : end;
    return TopContributors(from: start, to: capped, entries: [for (final e in _ranking) RankingEntry.fromJson(e)]);
  }

  List<Placement> activePlacements() {
    final me = backend.me();
    if (me.isAdmin) throw const ApiException('FORBIDDEN', statusCode: 403);
    _approvedViewer();
    return [for (final p in _active()) Placement.fromJson(_json(p))];
  }

  PageResult<Placement> adminPlacements({bool includeEnded = false, int page = 1}) {
    _admin();
    final all = _placements.where((p) => p['removed'] != true && (includeEnded || _state(p) != 'ENDED')).toList()
      ..sort((a, b) => (b['created_at'] as String).compareTo(a['created_at'] as String));
    final items = [for (final p in all.skip((page - 1) * 20).take(20)) Placement.fromJson(_json(p))];
    return PageResult(items: items, page: page, total: all.length);
  }

  Placement createPlacement(PlacementInput input) {
    _admin();
    final orgId = input.organizationId ?? _field('organization_id', 'FIELD_REQUIRED');
    final Account org;
    try {
      org = backend.view(orgId);
    } catch (_) {
      throw const ApiException('NOT_FOUND', statusCode: 404);
    }
    if (org.isAdmin) throw const ApiException('NOT_FOUND', statusCode: 404);
    if (org.status != AccountStatus.approved) throw ApiException('INVALID_STATUS', statusCode: 409, currentStatus: org.status.api);
    if (input.label == PlacementLabel.featured && org.orgType != OrgType.donator) _field('organization_id', 'VALUE_OUT_OF_RANGE');
    _checkDates(input);
    _checkCap(input.startDate, input.endDate);
    final p = {'id': 'mock-placement-${_ids++}', 'org': orgId, 'label': input.label.api, 'start': formatApiDate(input.startDate),
               'end': formatApiDate(input.endDate), 'version': 1, 'created_at': backend.now.toIso8601String(), 'removed': false};
    _placements.add(p);
    return Placement.fromJson(_json(p));
  }

  Map<String, dynamic> _editable(String id) {
    final p = _placements.where((x) => x['id'] == id).firstOrNull;
    if (p == null) throw const ApiException('NOT_FOUND', statusCode: 404);
    final state = _state(p);
    if (state == 'ENDED' || state == 'REMOVED') throw ApiException('INVALID_STATUS', statusCode: 409, currentStatus: state);
    return p;
  }

  Placement updatePlacement(String id, PlacementInput input) {
    _admin();
    final p = _editable(id);
    if (input.expectedVersion == null) _field('expected_version', 'FIELD_REQUIRED');
    if (input.expectedVersion != p['version']) {
      throw ApiException('PLACEMENT_CHANGED', statusCode: 409, currentVersion: p['version'] as int);
    }
    final same = p['label'] == input.label.api && p['start'] == formatApiDate(input.startDate) && p['end'] == formatApiDate(input.endDate);
    if (same) return Placement.fromJson(_json(p)); // no-op (GR-08)
    if (input.label == PlacementLabel.featured && backend.view(p['org'] as String).orgType != OrgType.donator) {
      _field('organization_id', 'VALUE_OUT_OF_RANGE');
    }
    _checkDates(input, current: p);
    _checkCap(input.startDate, input.endDate, except: id);
    p
      ..['label'] = input.label.api
      ..['start'] = formatApiDate(input.startDate)
      ..['end'] = formatApiDate(input.endDate)
      ..['version'] = (p['version'] as int) + 1;
    return Placement.fromJson(_json(p));
  }

  void removePlacement(String id) {
    _admin();
    _editable(id)['removed'] = true;
  }

  List<RankingEntry> suggestions() {
    _admin();
    return [for (final e in _ranking) RankingEntry.fromJson(e)];
  }

  // ------------------------------------------------------------------------------------ test hooks

  int get placementCount => _placements.where((p) => p['removed'] != true).length;

  // ------------------------------------------------------------------------------------ seed

  late final List<Map<String, dynamic>> _ranking;

  void _seed() {
    Map<String, dynamic> org(String id, String name, Map<String, Object>? rating) =>
        {'id': id, 'name': name, 'org_type': 'DONATOR', 'kind': null, 'description': null, 'logo_url': null, 'tags': const [], 'rating': rating};
    _ranking = [
      {'rank': 1, 'organization': org('mock-2', 'مطعم الياسمين', {'average': 4.5, 'count': 2}), 'score': 91.0, 'completed_donations': 6,
       'estimated_kg': 84.5, 'consistency': 0.8, 'average_rating': 4.5, 'distinct_charities': 3,
       'totals_per_unit': [{'unit': 'KG', 'category': 'PACKAGED_FOOD', 'quantity': 60.0, 'label': 'VERIFIED'},
                           {'unit': 'PIECES', 'category': 'COOKED_FOOD', 'quantity': 49.0, 'label': 'VERIFIED'}]},
      {'rank': 2, 'organization': org('mock-donor-b', 'Green Market', null), 'score': 58.33, 'completed_donations': 4,
       'estimated_kg': 40.0, 'consistency': 0.6, 'average_rating': null, 'distinct_charities': 2,
       'totals_per_unit': [{'unit': 'KG', 'category': 'FRESH_PRODUCE', 'quantity': 40.0, 'label': 'VERIFIED'},
                           {'unit': 'LITRES', 'category': 'PACKAGED_FOOD', 'quantity': 12.0, 'label': 'VERIFIED'}]},
      {'rank': 3, 'organization': org('mock-donor-c', 'مخابز الشام', {'average': 4.0, 'count': 3}), 'score': 41.5, 'completed_donations': 2,
       'estimated_kg': 15.0, 'consistency': 0.4, 'average_rating': 4.0, 'distinct_charities': 1,
       'totals_per_unit': [{'unit': 'BOXES', 'category': 'COOKED_FOOD', 'quantity': 6.0, 'label': 'VERIFIED'}]},
    ];
    _placements.add({'id': 'mock-placement-0', 'org': 'mock-2', 'label': 'FEATURED', 'start': formatApiDate(_today.subtract(const Duration(days: 2))),
                     'end': formatApiDate(_today.add(const Duration(days: 5))), 'version': 1,
                     'created_at': backend.now.subtract(const Duration(days: 2)).toIso8601String(), 'removed': false});
  }
}
