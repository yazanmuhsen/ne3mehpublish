import '../../../core/api/api_exception.dart';
import '../../auth/data/models.dart';
import '../../dcm/data/models.dart' show OfferCategory, formatApiDate;
import '../../ovam/data/mock_backend.dart';
import '../../ovam/data/models.dart' show PageResult;
import 'models.dart';

/// In-memory stand-in for the module 2.5 backend (docs/contracts/aidm.md), on the shared [MockBackend].
/// It answers in the contract's JSON shape and parses it with the models' fromJson.
class MockMatchStore {
  MockMatchStore(this.backend, {bool seed = true}) {
    if (seed) _seed();
  }

  final MockBackend backend;

  /// Module 2.14: the browse placement slot (set by the recognition store).
  List<Map<String, dynamic>> Function()? featured;
  final Map<String, _Match> _matches = {};
  final List<Map<String, dynamic>> _browse = [];
  final List<Map<String, dynamic>> _settingLog = [];
  Map<String, dynamic> _settings = {
    'weights': MatchWeights.defaults.toJson(), 'near_distance_km': 10, 'max_distance_km': 50, 'min_handoff_minutes': 30,
    'min_score': 50, 'response_window_hours': 24, 'version': 1, 'updated_at': '2026-11-21T00:00:00Z',
  };
  int _ids = 100;

  // ------------------------------------------------------------------------------------ access

  Account _org() {
    final me = backend.me();
    if (me.isAdmin || (me.orgType != OrgType.donator && me.orgType != OrgType.receiver)) {
      throw const ApiException('FORBIDDEN', statusCode: 403);
    }
    if (me.status != AccountStatus.approved) throw const ApiException('ACCOUNT_NOT_APPROVED', statusCode: 403);
    return me;
  }

  Account _admin() {
    final me = backend.me();
    if (!me.isAdmin) throw const ApiException('FORBIDDEN', statusCode: 403);
    return me;
  }

  _Match _party(String id) {
    final me = _org();
    final m = _matches[id];
    if (m == null || (m.donorId != me.id && m.receiverId != me.id)) throw const ApiException('NOT_FOUND', statusCode: 404);
    return m;
  }

  // ------------------------------------------------------------------------------------ rules

  DateTime get _now => backend.now;

  DateTime _closesAt(_Match m) => m.expiresAt.isAfter(m.viableUntil) ? m.viableUntil : m.expiresAt;

  /// C7: an open match past its closing time is EXPIRED (expiry first or tie) or CANCELLED.
  MatchStatus _effective(_Match m) {
    if (!m.status.isOpen || _now.isBefore(_closesAt(m))) return m.status;
    return m.expiresAt.isAfter(m.viableUntil) ? MatchStatus.cancelled : MatchStatus.expired;
  }

  String? _effectiveCancel(_Match m) =>
      m.status.isOpen && _effective(m) == MatchStatus.cancelled ? 'COLLECTION_WINDOW_ENDED' : m.cancelReason;

  static double _round(double v, int dp) {
    final f = [1, 10, 100, 1000, 10000][dp];
    return (v * f + 1e-9).roundToDouble() / f;
  }

  double _score(_Match m) {
    final w = m.weights.list;
    final c = m.components;
    var t = 0.0;
    for (var i = 0; i < 5; i++) {
      t += w[i] * c[i];
    }
    return _round(t, 2);
  }

  MatchSide _side(_Match m, String me) => m.donorId == me ? MatchSide.donor : MatchSide.receiver;

  bool _iAccepted(_Match m, MatchSide side) => side == MatchSide.donor ? m.donorAccepted : m.receiverAccepted;

  static String _q(double v) => v.toStringAsFixed(2);
  static double _n(String s) => double.tryParse(s) ?? 0;

  // ------------------------------------------------------------------------------------ JSON views

  Map<String, dynamic> _summary(_Match m, MatchSide side) {
    final status = _effective(m);
    final open = status.isOpen;
    final closes = _closesAt(m);
    return {
      'id': m.id, 'status': status.api, 'my_side': side.api,
      'needs_my_response': open && !_iAccepted(m, side), 'score': _score(m), 'quantity_fit': m.fit.api,
      'offer': {'id': m.offer['id'], 'item_name': m.offer['item_name'], 'category': m.offer['category'],
                'quantity': m.offer['quantity'], 'unit': m.offer['unit']},
      'request': {'id': m.request['id'], 'item_name': m.request['item_name'], 'category': m.request['category'],
                  'remaining_quantity': m.request['remaining_quantity'], 'unit': m.request['unit'],
                  'urgency': m.request['urgency'], 'needed_by': m.request['needed_by']},
      'counterparty': side == MatchSide.donor ? {'id': m.receiverId, 'name': m.receiverName} : {'id': m.donorId, 'name': m.donorName},
      'expires_at': m.expiresAt.toIso8601String(),
      'closes_at': open ? closes.toIso8601String() : null,
      'closes_because': open ? (m.expiresAt.isAfter(m.viableUntil) ? 'WINDOWS' : 'EXPIRY') : null,
      'time_left_seconds': open ? closes.difference(_now).inSeconds : null,
      'created_at': m.createdAt.toIso8601String(),
    };
  }

  static const _verified = [{'code': 'VERIFIED', 'group': 'QUALITY', 'name_en': 'Verified', 'name_ar': 'موثّقة', 'icon': 'verified'}];

  /// Module 2.15: the tags the tag store gives (read now), else the derived Verified.
  List<Map<String, dynamic>> _tags(String id) => backend.tagsFor?.call(id) ?? _verified;

  Map<String, dynamic> _pubOrg(String id, String name, String type) => {
    'id': id, 'name': name, 'org_type': type, 'kind': null, 'description': null, 'logo_url': null,
    'tags': _tags(id),
    'rating': null,
  };

  Map<String, dynamic> _detail(_Match m, MatchSide side, {bool admin = false}) {
    final status = _effective(m);
    final open = status.isOpen;
    final closes = _closesAt(m);
    final remaining = _n(m.request['remaining_quantity'] as String);
    final sameUnit = m.offer['unit'] == m.request['unit'];
    final confirmed = status == MatchStatus.confirmed || status == MatchStatus.completed;
    return {
      'id': m.id, 'status': status.api, 'my_side': side.api, 'score': _score(m),
      'components': {'suitability': m.components[0], 'quantity': m.components[1], 'location': m.components[2],
                     'availability': m.components[3], 'urgency': m.components[4]},
      'weights': m.weights.toJson(), 'quantity_fit': m.fit.api, 'suitability_source': m.source.api,
      'current_fit': {'remaining_quantity': _q(remaining),
                      'would_count': _q(sameUnit ? (_n(m.offer['quantity'] as String) < remaining ? _n(m.offer['quantity'] as String) : remaining) : 0)},
      'explanation': {'source': m.aiEn == null ? 'TEMPLATE' : 'AI', 'text_en': m.aiEn, 'text_ar': m.aiAr, 'template_params': {}},
      'approx_distance_km': m.approxKm,
      'offer': m.offer, 'request': m.request,
      'counterparty': side == MatchSide.donor ? _pubOrg(m.receiverId, m.receiverName, 'RECEIVER') : _pubOrg(m.donorId, m.donorName, 'DONATOR'),
      'counterparty_location': confirmed && !admin ? (side == MatchSide.donor ? m.requestAddress : m.offerPickup) : null,
      'can_accept': !admin && open && !_iAccepted(m, side),
      'can_reject': !admin && open && !_iAccepted(m, side),
      'cancel_reason': _effectiveCancel(m), 'reject_reason': m.rejectReason,
      'expires_at': m.expiresAt.toIso8601String(), 'closes_at': open ? closes.toIso8601String() : null,
      'time_left_seconds': open ? closes.difference(_now).inSeconds : null,
      'confirmed_at': m.confirmedAt?.toIso8601String(), 'counted_quantity': m.counted,
      'status_history': [for (final h in m.history.reversed) h],
      'created_at': m.createdAt.toIso8601String(),
    };
  }

  // ------------------------------------------------------------------------------------ parties

  PageResult<MatchSummary> inbox({InboxFilter filter = InboxFilter.needsResponse, int page = 1}) {
    final me = _org();
    final mine = _matches.values.where((m) => m.donorId == me.id || m.receiverId == me.id).where((m) {
      final s = _effective(m);
      final side = _side(m, me.id);
      return switch (filter) {
        InboxFilter.needsResponse => s.isOpen && !_iAccepted(m, side),
        InboxFilter.waiting => s.isOpen && _iAccepted(m, side),
        InboxFilter.confirmed => s == MatchStatus.confirmed || s == MatchStatus.completed,
        InboxFilter.closed => s == MatchStatus.rejected || s == MatchStatus.expired || s == MatchStatus.cancelled,
      };
    }).toList();
    if (filter == InboxFilter.needsResponse) {
      mine.sort((a, b) => _closesAt(a).compareTo(_closesAt(b)));
    } else {
      mine.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
    return _page([for (final m in mine) MatchSummary.fromJson(_summary(m, _side(m, me.id)))], page);
  }

  PageResult<MatchSummary> _ranked(bool Function(_Match) where, String me, {required bool perOffer}) {
    final list = _matches.values.where(where).toList()
      ..sort((a, b) {
        final s = _score(b).compareTo(_score(a));
        if (s != 0) return s;
        if (perOffer) {
          final an = a.request['needed_by'] as String?, bn = b.request['needed_by'] as String?;
          if (an != bn) return an == null ? 1 : (bn == null ? -1 : an.compareTo(bn));
        }
        return a.createdAt.compareTo(b.createdAt);
      });
    return _page([for (final m in list) MatchSummary.fromJson(_summary(m, _side(m, me)))], 1);
  }

  PageResult<MatchSummary> forOffer(String offerId) {
    final me = _org();
    if (me.orgType != OrgType.donator) throw const ApiException('FORBIDDEN', statusCode: 403);
    return _ranked((m) => m.offer['id'] == offerId && m.donorId == me.id, me.id, perOffer: true);
  }

  PageResult<MatchSummary> forRequest(String requestId) {
    final me = _org();
    if (me.orgType != OrgType.receiver) throw const ApiException('FORBIDDEN', statusCode: 403);
    return _ranked((m) => m.request['id'] == requestId && m.receiverId == me.id, me.id, perOffer: false);
  }

  MatchDetail get(String id) {
    final m = _party(id);
    return MatchDetail.fromJson(_detail(m, _side(m, backend.me().id)));
  }

  void _log(_Match m, String event, MatchStatus to, {String actor = 'System', String? reason, String? cancel}) =>
      m.history.add({'event': event, 'from_status': m.status.api, 'to_status': to.api, 'actor_type': actor == 'System' ? 'SYSTEM' : 'ORGANIZATION',
                     'actor_name': actor, 'reason': reason, 'cancel_reason': cancel, 'at': _now.toIso8601String()});

  void _checkOpen(_Match m, MatchSide side) {
    final s = _effective(m);
    if (!s.isOpen) throw ApiException('INVALID_STATUS', statusCode: 409, currentStatus: s.api);
    if (_iAccepted(m, side)) throw const ApiException('ALREADY_RESPONDED', statusCode: 409);
  }

  AcceptResult accept(String id) {
    final m = _party(id);
    final me = backend.me();
    final side = _side(m, me.id);
    _checkOpen(m, side);
    final otherAccepted = side == MatchSide.donor ? m.receiverAccepted : m.donorAccepted;
    if (!otherAccepted) {
      final to = side == MatchSide.donor ? MatchStatus.donorAccepted : MatchStatus.receiverAccepted;
      _log(m, to.api, to, actor: me.name);
      m.status = to;
      if (side == MatchSide.donor) {
        m.donorAccepted = true;
      } else {
        m.receiverAccepted = true;
      }
      backend.notify(side == MatchSide.donor ? m.receiverId : m.donorId, 'MATCH_ACCEPTED_BY_OTHER', {}, targetType: 'MATCH', targetId: m.id);
      return AcceptResult(match: get(id), confirmed: false);
    }
    // Second acceptance (FR-AIDM-07): confirm, count, cancel competitors.
    final remaining = _n(m.request['remaining_quantity'] as String);
    final sameUnit = m.offer['unit'] == m.request['unit'];
    final offerQty = _n(m.offer['quantity'] as String);
    final counted = sameUnit ? (offerQty < remaining ? offerQty : remaining) : 0.0;
    final left = remaining - counted;
    _log(m, 'CONFIRMED', MatchStatus.confirmed, actor: me.name);
    m
      ..status = MatchStatus.confirmed
      ..donorAccepted = true
      ..receiverAccepted = true
      ..confirmedAt = _now
      ..counted = _q(counted);
    var cancelled = 0;
    for (final c in _matches.values) {
      if (c.id == m.id || !_effective(c).isOpen) continue;
      final sameOffer = c.offer['id'] == m.offer['id'];
      final sameRequestCovered = c.request['id'] == m.request['id'] && left <= 0;
      if (!sameOffer && !sameRequestCovered) continue;
      final reason = sameOffer ? 'COMPETING_OFFER_MATCHED' : 'REQUEST_FULLY_COVERED';
      _log(c, 'CANCELLED', MatchStatus.cancelled, cancel: reason);
      c
        ..status = MatchStatus.cancelled
        ..cancelReason = reason;
      cancelled++;
    }
    for (final c in _matches.values.where((c) => c.request['id'] == m.request['id'])) {
      c.request = {...c.request, 'remaining_quantity': _q(left)};
    }
    backend.notify(m.donorId, 'MATCH_CONFIRMED', {}, targetType: 'MATCH', targetId: m.id);
    backend.notify(m.receiverId, 'MATCH_CONFIRMED', {}, targetType: 'MATCH', targetId: m.id);
    return AcceptResult(match: get(id), confirmed: true, counted: _q(counted), remaining: _q(left), cancelledCompeting: cancelled);
  }

  MatchDetail reject(String id, {String? reason}) {
    final m = _party(id);
    final me = backend.me();
    final side = _side(m, me.id);
    _checkOpen(m, side);
    final text = reason?.trim();
    if (text != null && text.length > 500) {
      throw const ApiException('VALIDATION_ERROR', statusCode: 400, fields: [FieldError('reason', 'LENGTH_INVALID')]);
    }
    _log(m, 'REJECTED', MatchStatus.rejected, actor: me.name, reason: text?.isEmpty ?? true ? null : text);
    m
      ..status = MatchStatus.rejected
      ..rejectReason = text?.isEmpty ?? true ? null : text;
    backend.notify(side == MatchSide.donor ? m.receiverId : m.donorId, 'MATCH_REJECTED', {'reason': m.rejectReason}, targetType: 'MATCH', targetId: m.id);
    return get(id);
  }

  // ------------------------------------------------------------------------------------ browse

  Account _receiver() {
    final me = _org();
    if (me.orgType != OrgType.receiver) throw const ApiException('FORBIDDEN', statusCode: 403);
    return me;
  }

  String? _myMatch(String offerId, String me) {
    final mine = _matches.values.where((m) => m.offer['id'] == offerId && m.receiverId == me).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return mine.isEmpty ? null : mine.first.id;
  }

  BrowsePage browse({OfferCategory? category, int page = 1}) {
    final me = _receiver();
    final all = _browse.where((o) => category == null || o['offer']['category'] == category.api).toList()
      ..sort((a, b) => (b['created_at'] as String).compareTo(a['created_at'] as String));
    final p = _page([
      for (final o in all)
        BrowseOffer.fromJson({
          ...o['offer'] as Map<String, dynamic>, 'approx_distance_km': o['km'], 'created_at': o['created_at'],
          'donor': {...o['donor'] as Map<String, dynamic>, 'tags': _tags(o['donor']['id'] as String)}, 'has_proposal_with_me': _myMatch(o['offer']['id'] as String, me.id) != null,
        }),
    ], page);
    return BrowsePage(items: p.items, page: p.page, total: p.total, featured: featured?.call() ?? const []);
  }

  BrowseOfferDetail browseOffer(String offerId) {
    final me = _receiver();
    final o = _browse.where((o) => o['offer']['id'] == offerId).firstOrNull;
    if (o == null) throw const ApiException('NOT_FOUND', statusCode: 404);
    return BrowseOfferDetail.fromJson({'offer': o['offer'], 'donor': o['donor'], 'approx_distance_km': o['km'], 'my_match_id': _myMatch(offerId, me.id)});
  }

  // ------------------------------------------------------------------------------------ administrators

  MatchingSettings settings() {
    _admin();
    return MatchingSettings.fromJson(_settings);
  }

  MatchingSettings updateSettings(MatchingSettings input, {required int expectedVersion}) {
    final admin = _admin();
    final fields = <FieldError>[];
    void range(String f, int v, int lo, int hi) {
      if (v < lo || v > hi) fields.add(FieldError(f, 'VALUE_OUT_OF_RANGE'));
    }
    const names = ['suitability', 'quantity', 'location', 'availability', 'urgency'];
    for (var i = 0; i < 5; i++) {
      range('weights.${names[i]}', input.weights.list[i], 0, 100);
    }
    if (fields.isEmpty && input.weights.total != 100) fields.add(const FieldError('weights', 'WEIGHTS_TOTAL_INVALID'));
    range('near_distance_km', input.nearKm, 1, 100);
    range('max_distance_km', input.maxKm, 2, 200);
    if (input.nearKm >= input.maxKm && !fields.any((f) => f.field.endsWith('distance_km'))) {
      fields.add(const FieldError('near_distance_km', 'DISTANCE_ORDER_INVALID'));
    }
    range('min_handoff_minutes', input.minHandoffMinutes, 5, 240);
    range('min_score', input.minScore, 1, 100);
    range('response_window_hours', input.responseHours, 1, 168);
    if (fields.isNotEmpty) throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: fields);
    final version = _settings['version'] as int;
    if (expectedVersion != version) throw ApiException('SETTINGS_CHANGED', statusCode: 409, currentVersion: version);
    final old = MatchingSettings.fromJson(_settings);
    final changes = <Map<String, dynamic>>[];
    void diff(String f, Object a, Object b) {
      if (a != b) changes.add({'field': f, 'old_value': '$a', 'new_value': '$b'});
    }
    for (var i = 0; i < 5; i++) {
      diff('weights.${names[i]}', old.weights.list[i], input.weights.list[i]);
    }
    diff('near_distance_km', old.nearKm, input.nearKm);
    diff('max_distance_km', old.maxKm, input.maxKm);
    diff('min_handoff_minutes', old.minHandoffMinutes, input.minHandoffMinutes);
    diff('min_score', old.minScore, input.minScore);
    diff('response_window_hours', old.responseHours, input.responseHours);
    if (changes.isEmpty) return old;
    _settings = {...input.toJson(), 'version': version + 1, 'updated_at': _now.toIso8601String()};
    _settingLog.add({'change_id': 'mock-change-${_ids++}', 'at': _now.toIso8601String(), 'actor_name': admin.name,
                     'version_after': version + 1, 'changes': changes});
    return MatchingSettings.fromJson(_settings);
  }

  PageResult<SettingChange> settingsHistory({int page = 1}) {
    _admin();
    return _page([for (final c in _settingLog.reversed) SettingChange.fromJson(c)], page);
  }

  PageResult<MatchSummary> adminList({MatchStatus? status, String? accountId, String? offerId, String? requestId, int page = 1}) {
    _admin();
    final all = _matches.values.where((m) =>
        (status == null || _effective(m) == status) &&
        (accountId == null || m.donorId == accountId || m.receiverId == accountId) &&
        (offerId == null || m.offer['id'] == offerId) &&
        (requestId == null || m.request['id'] == requestId)).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return _page([for (final m in all) MatchSummary.fromJson(_summary(m, MatchSide.donor))], page);
  }

  AdminMatchDetail adminGet(String id) {
    _admin();
    final m = _matches[id];
    if (m == null) throw const ApiException('NOT_FOUND', statusCode: 404);
    return AdminMatchDetail.fromJson({
      'match': _detail(m, MatchSide.donor, admin: true),
      'donor': {'id': m.donorId, 'name': m.donorName}, 'receiver': {'id': m.receiverId, 'name': m.receiverName},
      'offer_pickup': m.offerPickup, 'request_address': m.requestAddress,
      'ai_reason': m.source == SuitabilitySource.ai ? 'Both items are the same kind of food.' : null,
      'suitability_source': m.source.api, 'explanation_source': m.aiEn == null ? 'TEMPLATE' : 'AI',
      'min_score_used': 50, 'distance_km': (m.approxKm ?? 0) + 0.37,
      'best_overlap': {'date': (m.offer['collection_windows'] as List).first['date'], 'start_time': '10:00', 'end_time': '12:00', 'minutes': 120},
    });
  }

  // ------------------------------------------------------------------------------------ test hooks

  bool exists(String id) => _matches.containsKey(id);
  MatchStatus statusOf(String id) => _effective(_matches[id]!);

  PageResult<T> _page<T>(List<T> all, int page) {
    final from = (page - 1) * 20;
    return PageResult(items: all.skip(from).take(20).toList(), page: page, total: all.length);
  }

  // ------------------------------------------------------------------------------------ seed

  Map<String, dynamic> _offer(String id, String name, String cat, String qty, String unit, DateTime day, {String? expiry}) => {
    'id': id, 'item_name': name, 'category': cat, 'quantity': qty, 'unit': unit, 'status': 'AVAILABLE',
    'expiry_date': expiry, 'availability_start': formatApiDate(day), 'availability_end': formatApiDate(day.add(const Duration(days: 6))),
    'notes': null, 'handling': {'refrigerated': cat == 'PACKAGED_FOOD' ? null : true, 'sealed_packaging': true, 'fits_passenger_car': true},
    'collection_windows': [{'id': '$id-w1', 'date': formatApiDate(day.add(const Duration(days: 1))), 'start_time': '10:00', 'end_time': '13:00'}],
    'photos': [],
  };

  Map<String, dynamic> _request(String id, String? name, String cat, String qty, String remaining, String unit, String urgency, DateTime day) => {
    'id': id, 'item_name': name, 'category': cat, 'quantity': qty, 'remaining_quantity': remaining, 'unit': unit,
    'urgency': urgency, 'needed_by': urgency == 'HIGH' ? formatApiDate(day.add(const Duration(days: 5))) : null,
    'open_until': formatApiDate(day.add(const Duration(days: 4))), 'notes': null, 'status': 'OPEN',
    'handling_required': {'refrigerated': false, 'sealed_packaging': true, 'fits_passenger_car': false},
    'collection_windows': [{'id': '$id-w1', 'date': formatApiDate(day.add(const Duration(days: 1))), 'start_time': '09:00', 'end_time': '12:00'}],
  };

  void _seed() {
    final now = _now;
    final today = DateTime(now.year, now.month, now.day);
    const donor = 'mock-2', donorName = 'مطعم الياسمين';
    const receiver = 'mock-3', receiverName = 'جمعية الخير الخيرية';
    const pickup = {'address_text': 'شارع الرينبو 12، عمّان', 'latitude': 31.9497, 'longitude': 35.9238};
    const charityAddress = {'address_text': 'شارع الجامعة 45، عمّان', 'latitude': 31.9896, 'longitude': 35.8723};

    void add(String id, {required Map<String, dynamic> offer, required Map<String, dynamic> request, required MatchStatus status,
             required List<double> c, QuantityFit fit = QuantityFit.partial, SuitabilitySource source = SuitabilitySource.ai,
             int km = 5, Duration age = const Duration(hours: 2), Duration? windowsLeft, String otherDonor = donor,
             String otherDonorName = donorName, String otherReceiver = receiver, String otherReceiverName = receiverName,
             String? cancel, String? reject, String? counted, String? aiEn, String? aiAr}) {
      final created = now.subtract(age);
      final m = _Match(
        id: id, donorId: otherDonor, donorName: otherDonorName, receiverId: otherReceiver, receiverName: otherReceiverName,
        offer: offer, request: request, status: status, components: c, weights: MatchWeights.defaults, fit: fit, source: source,
        approxKm: km, createdAt: created, expiresAt: created.add(const Duration(hours: 24)),
        viableUntil: windowsLeft == null ? created.add(const Duration(days: 3)) : now.add(windowsLeft),
        offerPickup: pickup, requestAddress: charityAddress, aiEn: aiEn, aiAr: aiAr,
      )
        ..cancelReason = cancel
        ..rejectReason = reject
        ..counted = counted
        ..donorAccepted = status == MatchStatus.donorAccepted || status == MatchStatus.confirmed
        ..receiverAccepted = status == MatchStatus.receiverAccepted || status == MatchStatus.confirmed
        ..confirmedAt = status == MatchStatus.confirmed ? now.subtract(const Duration(hours: 1)) : null;
      m.history.add({'event': 'PROPOSED', 'from_status': null, 'to_status': 'PENDING', 'actor_type': 'SYSTEM', 'actor_name': 'System',
                     'reason': null, 'cancel_reason': null, 'at': created.toIso8601String()});
      if (status != MatchStatus.pending) {
        m.history.add({'event': status.api, 'from_status': 'PENDING', 'to_status': status.api,
                       'actor_type': cancel == null ? 'ORGANIZATION' : 'SYSTEM', 'actor_name': cancel == null ? receiverName : 'System',
                       'reason': reject, 'cancel_reason': cancel, 'at': now.subtract(const Duration(minutes: 30)).toIso8601String()});
      }
      _matches[id] = m;
    }

    final rice = _offer('mock-offer-1', 'أرز بسمتي', 'PACKAGED_FOOD', '20.00', 'KG', today, expiry: formatApiDate(today.add(const Duration(days: 90))));
    final riceReq = _request('mock-request-1', 'أرز', 'PACKAGED_FOOD', '30.00', '30.00', 'KG', 'HIGH', today);
    add('mock-match-1', offer: rice, request: riceReq, status: MatchStatus.pending, c: [1, 0.6667, 0.75, 1, 1],
        aiEn: 'Same item, about two thirds of what is needed, close by and urgent.', aiAr: 'نفس الصنف، نحو ثلثي الكمية المطلوبة، قريب وعاجل.');
    add('mock-match-2', offer: rice, request: _request('mock-request-7', 'Rice', 'PACKAGED_FOOD', '10.00', '10.00', 'KG', 'MEDIUM', today),
        status: MatchStatus.receiverAccepted, c: [1, 1, 0.5, 1, 0.5], fit: QuantityFit.oversized, km: 30,
        otherReceiver: 'mock-12', otherReceiverName: 'Sanabel Orphans Care', windowsLeft: const Duration(hours: 3));
    add('mock-match-3', offer: _offer('mock-offer-2', 'Fresh bread', 'COOKED_FOOD', '40', 'PIECES', today),
        request: _request('mock-request-2', null, 'COOKED_FOOD', '50.00', '50.00', 'KG', 'LOW', today),
        status: MatchStatus.donorAccepted, c: [0.5, 0, 1, 1, 0], fit: QuantityFit.differentUnit, source: SuitabilitySource.categoryOnly, km: 0);
    add('mock-match-4', offer: _offer('mock-offer-3', 'وجبات مطبوخة', 'COOKED_FOOD', '25', 'PIECES', today),
        request: _request('mock-request-3', 'وجبات', 'COOKED_FOOD', '25.00', '0.00', 'PIECES', 'HIGH', today),
        status: MatchStatus.confirmed, c: [1, 1, 1, 1, 1], fit: QuantityFit.full, counted: '25.00', age: const Duration(days: 1));
    add('mock-match-5', offer: _offer('mock-offer-4', 'Milk', 'PACKAGED_FOOD', '3', 'BOXES', today),
        request: _request('mock-request-4', 'Milk', 'PACKAGED_FOOD', '5.00', '5.00', 'BOXES', 'LOW', today),
        status: MatchStatus.rejected, c: [0.5, 0.6, 0.2, 1, 0], source: SuitabilitySource.fallback, km: 42, reject: 'بعيد جدًا عن مستودعنا',
        age: const Duration(days: 2));
    add('mock-match-6', offer: _offer('mock-offer-5', 'Blankets', 'OTHER', '15', 'PIECES', today),
        request: _request('mock-request-5', 'Blankets', 'OTHER', '20.00', '20.00', 'PIECES', 'MEDIUM', today),
        status: MatchStatus.cancelled, c: [1, 0.75, 1, 1, 0.5], cancel: 'COMPETING_OFFER_MATCHED', age: const Duration(days: 3));

    _browse.addAll([
      for (final (i, name, cat, qty, unit, km, donorId, donorN) in [
        (1, 'أرز بسمتي', 'PACKAGED_FOOD', '20.00', 'KG', 5, donor, donorName),
        (6, 'Tomatoes', 'FRESH_PRODUCE', '35.50', 'KG', 12, 'mock-13', 'Green Valley Market'),
        (7, 'School bags', 'SCHOOL_SUPPLIES', '60', 'PIECES', 0, 'mock-14', 'مكتبة المعرفة'),
        (8, 'Hand soap', 'HYGIENE_PRODUCTS', '24', 'BOXES', 27, 'mock-15', 'Clean Home Supplies'),
      ])
        {
          'offer': _offer('mock-offer-$i', name, cat, qty, unit, today),
          'km': km,
          'created_at': now.subtract(Duration(hours: i)).toIso8601String(),
          'donor': _pubOrg(donorId, donorN, 'DONATOR'),
        },
    ]);
    _settingLog.add({'change_id': 'mock-change-1', 'at': now.subtract(const Duration(days: 5)).toIso8601String(), 'actor_name': 'Ne3meh Admin',
                     'version_after': 1, 'changes': [{'field': 'min_score', 'old_value': '50', 'new_value': '50'}]});
    _settingLog.clear(); // seeded settings have no history yet; kept for shape reference
  }
}

class _Match {
  _Match({
    required this.id,
    required this.donorId,
    required this.donorName,
    required this.receiverId,
    required this.receiverName,
    required this.offer,
    required this.request,
    required this.status,
    required this.components,
    required this.weights,
    required this.fit,
    required this.source,
    required this.approxKm,
    required this.createdAt,
    required this.expiresAt,
    required this.viableUntil,
    required this.offerPickup,
    required this.requestAddress,
    this.aiEn,
    this.aiAr,
  });

  final String id;
  final String donorId, donorName, receiverId, receiverName;
  Map<String, dynamic> offer;
  Map<String, dynamic> request;
  MatchStatus status;
  final List<double> components;
  final MatchWeights weights;
  final QuantityFit fit;
  final SuitabilitySource source;
  final int? approxKm;
  final DateTime createdAt, expiresAt, viableUntil;
  final Map<String, dynamic> offerPickup, requestAddress;
  final String? aiEn, aiAr;
  bool donorAccepted = false, receiverAccepted = false;
  String? cancelReason, rejectReason, counted;
  DateTime? confirmedAt;
  final List<Map<String, dynamic>> history = [];
}
