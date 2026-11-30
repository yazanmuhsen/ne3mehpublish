import 'dart:convert';

import '../../../core/api/api_exception.dart';
import '../../dcm/data/models.dart' show formatApiDate;
import '../../ovam/data/mock_backend.dart';
import '../../ovam/data/models.dart' show PageResult;
import 'models.dart';

/// In-memory stand-in for the module 2.10 backend (docs/contracts/itr.md). Figures are fixed sample data;
/// reports are READY at once and keep the figures they were created with (D-33).
class MockImpactStore {
  MockImpactStore(this.backend);

  final MockBackend backend;
  final List<Map<String, dynamic>> _factors = [
    {'id': 'mock-factor-1', 'kind': 'KG_PER_MEAL', 'name': 'Kilograms of food per meal', 'value': '0.5', 'unit': 'kg/meal', 'category': null,
     'source': 'Part I §6 default (A-10)', 'effective_date': '2000-01-01'},
  ];
  final Map<String, (Map<String, dynamic>, String)> _reports = {}; // id → (json, owner)
  int _ids = 1;

  void _period(DateTime from, DateTime to) {
    if (to.isBefore(from)) throw const ApiException('VALIDATION_ERROR', statusCode: 400, fields: [FieldError('to', 'VALUE_OUT_OF_RANGE')]);
  }

  Map<String, dynamic> _estimates() => {
    'estimates': [
      {'metric': 'MEALS', 'category': null, 'value': '76.00', 'unit': 'meals', 'label': 'ESTIMATED', 'formula': 'food kg ÷ kg per meal',
       'factors': [{'factor_id': 'mock-factor-1', 'kind': 'KG_PER_MEAL', 'value': '0.5', 'unit': 'kg/meal',
                    'source': 'Part I §6 default (A-10)', 'effective_date': '2000-01-01'}]},
    ],
  };

  Map<String, dynamic> _mineJson(DateTime from, DateTime to) => {
    'from': formatApiDate(from), 'to': formatApiDate(to), 'donations_confirmed': 4, 'donations_completed': 3, 'donations_cancelled': 1,
    'verified_totals': [
      {'unit': 'KG', 'category': 'PACKAGED_FOOD', 'quantity': '38.00', 'label': 'VERIFIED'},
      {'unit': 'BOXES', 'category': 'PACKAGED_FOOD', 'quantity': '9.00', 'label': 'VERIFIED'},
      {'unit': 'PIECES', 'category': 'COOKED_FOOD', 'quantity': '25.00', 'label': 'VERIFIED'},
    ],
    ..._estimates(),
  };

  Map<String, dynamic> _overviewJson(DateTime from, DateTime to) => {
    'from': formatApiDate(from), 'to': formatApiDate(to),
    'accounts_by_type_and_status': [
      {'org_type': 'DONATOR', 'status': 'APPROVED', 'count': 12}, {'org_type': 'DONATOR', 'status': 'PENDING', 'count': 2},
      {'org_type': 'RECEIVER', 'status': 'APPROVED', 'count': 8}, {'org_type': 'VOLUNTEER_PROVIDER', 'status': 'APPROVED', 'count': 5},
    ],
    'available_offers': 7, 'active_requests': 5, 'donations_confirmed': 10, 'donations_completed': 8, 'completion_rate': 0.8,
    'verified_totals': [{'unit': 'KG', 'category': 'PACKAGED_FOOD', 'quantity': '120.50', 'label': 'VERIFIED'}],
    ..._estimates(),
  };

  ImpactSummary mine(DateTime from, DateTime to) {
    final me = backend.me();
    if (me.isAdmin) throw const ApiException('FORBIDDEN', statusCode: 403);
    _period(from, to);
    return ImpactSummary.fromJson(_mineJson(from, to));
  }

  PlatformOverview overview(DateTime from, DateTime to) {
    if (!backend.me().isAdmin) throw const ApiException('FORBIDDEN', statusCode: 403);
    _period(from, to);
    return PlatformOverview.fromJson(_overviewJson(from, to));
  }

  List<ImpactFactor> factors({FactorKind? kind}) {
    if (!backend.me().isAdmin) throw const ApiException('FORBIDDEN', statusCode: 403);
    return [for (final f in _factors.reversed) if (kind == null || f['kind'] == kind.api) ImpactFactor.fromJson(f)];
  }

  ImpactFactor addFactor(FactorInput input) {
    if (!backend.me().isAdmin) throw const ApiException('FORBIDDEN', statusCode: 403);
    final v = double.tryParse(input.value.trim());
    final fields = <FieldError>[
      if (input.name.trim().length < 2 || input.name.trim().length > 100) const FieldError('name', 'LENGTH_INVALID'),
      if (v == null || v <= 0) const FieldError('value', 'VALUE_OUT_OF_RANGE'),
      if (input.unit.trim().isEmpty) const FieldError('unit', 'LENGTH_INVALID'),
      if (input.source.trim().isEmpty) const FieldError('source', 'LENGTH_INVALID'),
      if (input.kind.perCategory && input.category == null) const FieldError('category', 'FIELD_REQUIRED'),
    ];
    if (fields.isNotEmpty) throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: fields);
    final json = {...input.toJson(), 'id': 'mock-factor-${_ids++}'};
    if (_factors.any((f) => f['kind'] == json['kind'] && f['category'] == json['category'] && f['effective_date'] == json['effective_date'])) {
      throw const ApiException('ALREADY_EXISTS', statusCode: 409);
    }
    _factors.add(json);
    return ImpactFactor.fromJson(json);
  }

  GeneratedReport createReport({required bool platform, required DateTime from, required DateTime to, required ReportFormat format,
      required String clientRequestId}) {
    final me = backend.me();
    if (platform && !me.isAdmin) throw const ApiException('FORBIDDEN', statusCode: 403);
    _period(from, to);
    final again = _reports.values.where((r) => r.$2 == me.id && r.$1['crid'] == clientRequestId).firstOrNull;
    if (again != null) return GeneratedReport.fromJson(again.$1);
    final id = 'mock-report-${_ids++}';
    final json = {
      'id': id, 'scope': platform ? 'PLATFORM' : 'ORGANIZATION', 'from': formatApiDate(from), 'to': formatApiDate(to),
      'format': format == ReportFormat.pdf ? 'PDF' : 'CSV', 'status': 'READY', 'crid': clientRequestId,
      'figures': platform ? _overviewJson(from, to) : _mineJson(from, to), 'created_at': backend.now.toIso8601String(),
    };
    _reports[id] = (json, me.id);
    return GeneratedReport.fromJson(json);
  }

  PageResult<GeneratedReport> reports({int page = 1}) {
    final me = backend.me();
    final mine = [for (final r in _reports.values.toList().reversed) if (r.$2 == me.id) GeneratedReport.fromJson(r.$1)];
    return PageResult(items: mine, page: 1, total: mine.length);
  }

  GeneratedReport report(String id) {
    final r = _reports[id];
    if (r == null || r.$2 != backend.me().id) throw const ApiException('NOT_FOUND', statusCode: 404);
    return GeneratedReport.fromJson(r.$1);
  }

  (List<int>, String) file(String id) {
    final r = report(id);
    return r.format == ReportFormat.pdf
        ? (utf8.encode('%PDF-1.4 mock'), 'application/pdf')
        : ([0xEF, 0xBB, 0xBF, ...utf8.encode('Impact report\n')], 'text/csv; charset=utf-8');
  }
}
