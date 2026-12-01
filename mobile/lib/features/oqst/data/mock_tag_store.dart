import '../../../core/api/api_exception.dart';
import '../../auth/data/models.dart';
import '../../ovam/data/mock_backend.dart';
import '../../ovam/data/models.dart' show PageResult;
import 'models.dart';

/// In-memory stand-in for the module 2.15 backend (docs/contracts/oqst.md), answering in the contract's JSON.
/// Verified is derived (Approved and not revoked); the other tags are held per account. The reassessment itself
/// runs only in the backend worker; the mock starts with a held Top Contributor and a pending Premium recommendation.
class MockTagStore {
  MockTagStore(this.backend, {bool seed = true}) {
    backend.tagsFor = tagsFor;
    if (seed) _seed();
  }

  final MockBackend backend;
  final Map<String, Map<String, dynamic>> _defs = {};
  final Map<String, Set<String>> _held = {};
  final Map<String, Set<String>> _revoked = {};
  final List<Map<String, dynamic>> _recs = [];

  static const _codes = ['VERIFIED', 'HIGHLY_RATED', 'PREMIUM', 'TOP_CONTRIBUTOR'];

  Map<String, dynamic> _ref(String code) {
    final d = _defs[code]!;
    return {'code': code, 'group': d['group'], 'name_en': d['name_en'], 'name_ar': d['name_ar'], 'icon': d['icon']};
  }

  /// The tags an organization shows (FR-OQST-04/07): QUALITY first, then CONTRIBUTION; none unless Approved.
  List<Map<String, dynamic>> tagsFor(String accountId) {
    final Account a;
    try {
      a = backend.view(accountId);
    } catch (_) {
      return [_ref('VERIFIED')]; // sample organizations outside the mock account list
    }
    if (a.isAdmin || a.status != AccountStatus.approved) return const [];
    final revoked = _revoked[accountId] ?? const {};
    final held = _held[accountId] ?? const {};
    return [
      for (final c in _codes)
        if ((c == 'VERIFIED' && !revoked.contains(c)) || held.contains(c)) _ref(c),
    ];
  }

  void _admin() {
    if (!backend.me().isAdmin) throw const ApiException('FORBIDDEN', statusCode: 403);
  }

  static Never _field(String field, String code) =>
      throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: [FieldError(field, code)]);

  bool _applies(String accountId, String code) {
    final type = backend.view(accountId).orgType?.api;
    return (_defs[code]!['applies_to'] as List).contains(type);
  }

  // ------------------------------------------------------------------------------------ endpoints

  List<TagDefinition> tags() {
    final me = backend.me();
    if (!me.isAdmin && me.status != AccountStatus.approved) throw const ApiException('ACCOUNT_NOT_APPROVED', statusCode: 403);
    return [for (final c in _codes) TagDefinition.fromJson({..._defs[c]!, 'code': c})];
  }

  static const _ranges = {'min_average': (1.0, 5.0), 'min_reviews': (1, 1000), 'min_completed': (1, 1000), 'top_n': (1, 50)};

  TagDefinition updateTag(String code, {required TagMode mode, required Map<String, num> criteria, required int expectedVersion}) {
    _admin();
    final d = _defs[code] ?? (throw const ApiException('NOT_FOUND', statusCode: 404));
    if (code == 'VERIFIED') throw const ApiException('INVALID_STATUS', statusCode: 409, currentStatus: 'DERIVED');
    if (mode == TagMode.derived) _field('mode', 'INVALID_FORMAT');
    if (d['version'] != expectedVersion) throw ApiException('TAG_CHANGED', statusCode: 409, currentVersion: d['version'] as int);
    final keys = (d['criteria'] as Map).keys.toSet();
    for (final k in criteria.keys) {
      if (!keys.contains(k)) _field(k, 'VALUE_OUT_OF_RANGE');
    }
    for (final k in keys) {
      final v = criteria[k] ?? _field(k as String, 'FIELD_REQUIRED');
      final (lo, hi) = _ranges[k]!;
      if (v < lo || v > hi || (k != 'min_average' && v != v.roundToDouble()) || (k == 'min_average' && (v * 10) != (v * 10).roundToDouble())) {
        _field(k as String, 'VALUE_OUT_OF_RANGE');
      }
    }
    final changed = d['mode'] != mode.api || criteria.entries.any((e) => (d['criteria'] as Map)[e.key] != e.value);
    if (changed) {
      d
        ..['mode'] = mode.api
        ..['criteria'] = Map<String, num>.of(criteria)
        ..['version'] = (d['version'] as int) + 1;
    }
    return TagDefinition.fromJson({...d, 'code': code});
  }

  TagRecommendation _out(Map<String, dynamic> r) {
    final a = backend.view(r['org'] as String);
    return TagRecommendation.fromJson({
      ...r, 'tag': _ref(r['code'] as String), 'organization': {'id': a.id, 'name': a.name, 'org_type': a.orgType?.api},
    });
  }

  PageResult<TagRecommendation> recommendations({int page = 1}) {
    _admin();
    final all = _recs.where((r) => r['status'] == 'PENDING').toList()
      ..sort((a, b) => (a['created_at'] as String).compareTo(b['created_at'] as String));
    return PageResult(items: [for (final r in all.skip((page - 1) * 20).take(20)) _out(r)], page: page, total: all.length);
  }

  Map<String, dynamic> _pending(String id) {
    final r = _recs.where((x) => x['id'] == id).firstOrNull ?? (throw const ApiException('NOT_FOUND', statusCode: 404));
    if (r['status'] != 'PENDING') throw ApiException('INVALID_STATUS', statusCode: 409, currentStatus: r['status'] as String);
    return r;
  }

  TagRecommendation approve(String id) {
    _admin();
    final r = _pending(id);
    final org = r['org'] as String;
    final code = r['code'] as String;
    if (r['action'] == 'ADD') {
      if (backend.view(org).status != AccountStatus.approved) {
        throw ApiException('INVALID_STATUS', statusCode: 409, currentStatus: backend.view(org).status.api);
      }
      if (_revoked[org]?.contains(code) ?? false) throw const ApiException('INVALID_STATUS', statusCode: 409, currentStatus: 'REVOKED');
      _held.putIfAbsent(org, () => {}).add(code);
      backend.notify(org, 'TAG_ADDED', {'tag_code': code});
    } else {
      _held[org]?.remove(code);
      backend.notify(org, 'TAG_REMOVED', {'tag_code': code});
    }
    r['status'] = 'APPROVED';
    return _out(r);
  }

  TagRecommendation dismiss(String id) {
    _admin();
    final r = _pending(id)..['status'] = 'DISMISSED';
    return _out(r);
  }

  void revoke(String accountId, String code, String reason) {
    _admin();
    final a = backend.view(accountId);
    if (a.isAdmin) throw const ApiException('NOT_FOUND', statusCode: 404);
    final text = reason.trim();
    if (text.isEmpty) _field('reason', 'REASON_REQUIRED');
    if (text.length > 500) _field('reason', 'LENGTH_INVALID');
    if (!_applies(accountId, code)) _field('code', 'VALUE_OUT_OF_RANGE');
    final revoked = _revoked.putIfAbsent(accountId, () => {});
    if (revoked.contains(code)) throw const ApiException('INVALID_STATUS', statusCode: 409, currentStatus: 'REVOKED');
    final shown = tagsFor(accountId).any((t) => t['code'] == code);
    revoked.add(code);
    _held[accountId]?.remove(code);
    for (final r in _recs.where((r) => r['org'] == accountId && r['code'] == code && r['status'] == 'PENDING')) {
      r['status'] = 'SUPERSEDED';
    }
    if (shown) backend.notify(accountId, 'TAG_REMOVED', {'tag_code': code});
  }

  void reEnable(String accountId, String code) {
    _admin();
    if (backend.view(accountId).isAdmin) throw const ApiException('NOT_FOUND', statusCode: 404);
    if (!(_revoked[accountId]?.remove(code) ?? false)) throw const ApiException('INVALID_STATUS', statusCode: 409, currentStatus: 'ACTIVE');
    if (code == 'VERIFIED' && tagsFor(accountId).any((t) => t['code'] == code)) backend.notify(accountId, 'TAG_ADDED', {'tag_code': code});
  }

  // ------------------------------------------------------------------------------------ test hooks

  bool holds(String accountId, String code) => tagsFor(accountId).any((t) => t['code'] == code);

  // ------------------------------------------------------------------------------------ seed

  void _seed() {
    Map<String, dynamic> def(String group, List<String> applies, String en, String ar, String dEn, String dAr, String icon, String mode,
            Map<String, num> criteria) =>
        {'group': group, 'applies_to': applies, 'name_en': en, 'name_ar': ar, 'description_en': dEn, 'description_ar': dAr, 'icon': icon,
         'mode': mode, 'criteria': criteria, 'version': 1};
    _defs.addAll({
      'VERIFIED': def('QUALITY', ['DONATOR', 'RECEIVER', 'VOLUNTEER_PROVIDER'], 'Verified', 'موثّقة',
          'The organization\'s registration was checked and approved.', 'تم التحقق من تسجيل المنظمة واعتماده.', 'verified', 'DERIVED', {}),
      'HIGHLY_RATED': def('QUALITY', ['DONATOR', 'RECEIVER'], 'Highly Rated', 'تقييم مرتفع',
          'An average rating of at least 4.5 from at least 5 reviews.', 'متوسط تقييم 4.5 على الأقل من 5 تقييمات على الأقل.', 'star', 'AUTOMATIC',
          {'min_average': 4.5, 'min_reviews': 5}),
      'PREMIUM': def('QUALITY', ['DONATOR'], 'Premium', 'متميّزة',
          'Rated 4.5 or more in at least 10 reviews, with at least 20 completed donations.', 'تقييم 4.5 أو أكثر في 10 تقييمات على الأقل، مع 20 تبرعاً مكتملاً على الأقل.',
          'workspace_premium', 'RECOMMENDED', {'min_average': 4.5, 'min_reviews': 10, 'min_completed': 20}),
      'TOP_CONTRIBUTOR': def('CONTRIBUTION', ['DONATOR'], 'Top Contributor', 'من أبرز المساهمين',
          'Among the top donors of the last completed quarter.', 'من أبرز المتبرعين في آخر ربع سنة مكتمل.', 'emoji_events', 'AUTOMATIC', {'top_n': 10}),
    });
    _held['mock-2'] = {'TOP_CONTRIBUTOR'};
    _recs.add({'id': 'mock-tag-rec-1', 'org': 'mock-2', 'code': 'PREMIUM', 'action': 'ADD', 'status': 'PENDING',
               'created_at': backend.now.subtract(const Duration(days: 1)).toIso8601String()});
  }
}
