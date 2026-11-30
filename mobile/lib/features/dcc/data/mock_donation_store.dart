import '../../../core/api/api_exception.dart';
import '../../aidm/data/models.dart' show MatchSide;
import '../../auth/data/models.dart';
import '../../dcm/data/models.dart' show OfferStatus, formatApiDate;
import '../../dcm/data/offer_rules.dart' show ammanNow;
import '../../ovam/data/mock_backend.dart';
import '../../ovam/data/models.dart' show PageResult;
import 'models.dart';

/// In-memory stand-in for the module 2.6 backend (docs/contracts/dcc.md), answering in the contract's JSON.
class MockDonationStore {
  MockDonationStore(this.backend, {bool seed = true}) {
    if (seed) _seed();
  }

  final MockBackend backend;

  /// Module 2.13: whether [side] already reviewed the donation (set by the review store).
  bool Function(String donationId, String side)? reviewed;
  final Map<String, _Donation> _items = {};
  int _ids = 1;

  DateTime get _now => backend.now;

  // ---------------------------------------------------------------------------------------- access

  _Donation _readable(String id) {
    final me = backend.me();
    final d = _items[id];
    if (d == null) throw const ApiException('NOT_FOUND', statusCode: 404);
    if (me.isAdmin) return d;
    if (me.status != AccountStatus.approved) throw const ApiException('ACCOUNT_NOT_APPROVED', statusCode: 403);
    if (d.donorId != me.id && d.receiverId != me.id) throw const ApiException('NOT_FOUND', statusCode: 404);
    return d;
  }

  MatchSide _side(_Donation d) => backend.me().id == d.donorId ? MatchSide.donor : MatchSide.receiver;

  bool _active(_Donation d) => const {OfferStatus.matched, OfferStatus.collected, OfferStatus.underReview}.contains(d.offerStatus);

  bool _mayConfirm(_Donation d, MatchSide side) {
    if (d.confirmations.containsKey(side.api)) return false;
    if (d.offerStatus == OfferStatus.underReview) return true;
    final agreedOnce = d.arrangement?['agreed'] != null;
    return agreedOnce && (d.offerStatus == OfferStatus.matched || d.offerStatus == OfferStatus.collected);
  }

  bool _adminMayRead(_Donation d) => d.offerStatus == OfferStatus.underReview || d.reports.any((r) => r['status'] != 'RESOLVED');

  _Donation _party(String id) {
    final me = backend.me();
    if (me.isAdmin) throw const ApiException('FORBIDDEN', statusCode: 403);
    return _readable(id);
  }

  void _log(_Donation d, String event, {String? actor}) =>
      d.timeline.insert(0, {'at': _now.toIso8601String(), 'source': 'ARRANGEMENT', 'event': event, 'actor_name': actor ?? backend.me().name, 'detail': null});

  // ---------------------------------------------------------------------------------------- views

  DonationView _view(_Donation d) => d.offerStatus == OfferStatus.completed
      ? DonationView.completed
      : (d.offerStatus == OfferStatus.cancelled ? DonationView.cancelled : DonationView.active);

  Map<String, dynamic>? _arrangement(_Donation d, MatchSide? me) {
    final a = d.arrangement;
    if (a == null) return null;
    final otherProposed = me != null && a['proposed_by_side'] != me.api;
    final can = a['status'] == 'PROPOSED' && otherProposed && d.offerStatus == OfferStatus.matched;
    return {...a, 'can_accept': can, 'can_reject': can};
  }

  Map<String, dynamic> _json(_Donation d) {
    final me = backend.me();
    final side = me.isAdmin ? null : _side(d);
    final mine = side == null ? null : d.reports.where((r) => r['reporter'] == me.id && r['status'] != 'RESOLVED').firstOrNull;
    final a = d.arrangement;
    final pending = a != null && a['status'] == 'PROPOSED';
    return {
      'id': d.id, 'view': _view(d).api, 'my_side': side?.api, 'offer_status': d.offerStatus.api, 'match_status': d.matchStatus,
      'offer': d.offer, 'request': d.request, 'offer_quantity': d.offer['quantity'], 'counted_quantity': d.counted,
      'donor': {'id': d.donorId, 'name': d.donorName}, 'receiver': {'id': d.receiverId, 'name': d.receiverName},
      'pickup_location': d.pickup, 'request_location': d.requestAddress,
      'arrangement': _arrangement(d, side),
      'arrangement_prefill': {'date': d.prefillDate, 'start_time': '10:00',
                              'locations': {'CHARITY_COLLECTS': d.pickup['address_text'], 'DONOR_DELIVERS': d.requestAddress['address_text'], 'OTHER': ''}},
      'handoff_contacts': [for (final e in d.contacts.entries) {'side': e.key, ...e.value}],
      'confirmations': [for (final e in d.confirmations.entries) {'side': e.key, ...e.value}],
      'outcome': d.outcome,
      'under_review': d.offerStatus == OfferStatus.underReview && d.underReview != null
          ? {...d.underReview!, 'age_hours': _now.difference(DateTime.parse(d.underReview!['since'] as String)).inHours}
          : null,
      'received_quantity': d.confirmations['RECEIVER']?['received_quantity'],
      'conversation': {'can_read': side != null || _adminMayRead(d), 'can_post': (side != null || _adminMayRead(d)) && _active(d)},
      'my_open_report': mine == null ? null : {'id': mine['id'], 'status': mine['status'], 'created_at': mine['created_at']},
      'allowed_actions': [
        if (side != null && d.offerStatus == OfferStatus.matched) 'PROPOSE_ARRANGEMENT',
        if (side != null && pending && a['proposed_by_side'] != side.api && d.offerStatus == OfferStatus.matched) ...['ACCEPT_ARRANGEMENT', 'REJECT_ARRANGEMENT'],
        if (side != null && _active(d)) 'EDIT_CONTACT',
        if (side != null && mine == null) 'REPORT_PROBLEM',
        if (side == MatchSide.donor && d.offerStatus == OfferStatus.matched) 'CANCEL_OFFER',
        if (side != null && _mayConfirm(d, side)) ...[side == MatchSide.donor ? 'CONFIRM_HANDED_OVER' : 'CONFIRM_RECEIVED', 'CONFIRM_DID_NOT_HAPPEN'],
        if (side == null && (d.offerStatus == OfferStatus.matched || d.offerStatus == OfferStatus.collected) && d.reports.any((r) => r['status'] != 'RESOLVED'))
          'ADMIN_MOVE_UNDER_REVIEW',
        if (side == null && d.offerStatus == OfferStatus.underReview) ...['ADMIN_EXTEND', 'ADMIN_COMPLETE', 'ADMIN_CANCEL'],
        if (side != null && d.offerStatus == OfferStatus.completed && !(reviewed?.call(d.id, side.api) ?? false)) 'REVIEW',
      ],
      'timeline': d.timeline, 'confirmed_at': d.confirmedAt.toIso8601String(),
    };
  }

  // ---------------------------------------------------------------------------------------- endpoints

  PageResult<DonationSummary> list({DonationView view = DonationView.active, HistoryFilters? filters, int page = 1}) {
    final me = backend.me();
    final f = filters ?? HistoryFilters(view: view);
    if (f.from != null && f.to != null && f.from!.isAfter(f.to!)) {
      throw const ApiException('VALIDATION_ERROR', statusCode: 400, fields: [FieldError('to', 'VALUE_OUT_OF_RANGE')]);
    }
    DateTime day(DateTime utc) => ammanNow(utc).today;
    final all = _items.values
        .where((d) => me.isAdmin || d.donorId == me.id || d.receiverId == me.id)
        .where((d) => _view(d) == f.view)
        .where((d) => f.category == null || d.offer['category'] == f.category!.api)
        .where((d) => f.from == null || !day(d.confirmedAt).isBefore(f.from!))
        .where((d) => f.to == null || !day(d.confirmedAt).isAfter(f.to!))
        .toList()
      ..sort((a, b) => f.ascending ? a.confirmedAt.compareTo(b.confirmedAt) : b.confirmedAt.compareTo(a.confirmedAt));
    return _page([
      for (final d in all)
        DonationSummary.fromJson({
          'id': d.id, 'view': _view(d).api, 'offer_status': d.offerStatus.api, 'match_status': d.matchStatus,
          'item_name': d.offer['item_name'], 'category': d.offer['category'], 'offer_quantity': d.offer['quantity'], 'unit': d.offer['unit'],
          'counterparty': me.id == d.receiverId ? {'id': d.donorId, 'name': d.donorName} : {'id': d.receiverId, 'name': d.receiverName},
          'confirmed_at': d.confirmedAt.toIso8601String(),
        }),
    ], page);
  }

  Donation get(String id) => Donation.fromJson(_json(_readable(id)));

  void _conversationAccess(_Donation d) {
    if (backend.me().isAdmin && !_adminMayRead(d)) throw const ApiException('FORBIDDEN', statusCode: 403);
  }

  PageResult<Message> messages(String id, {int page = 1}) {
    final d = _readable(id);
    _conversationAccess(d);
    final me = backend.me();
    return _page([
      for (final m in d.messages)
        Message.fromJson({...m, 'mine': m['sender_id'] == me.id}),
    ], page);
  }

  Message post(String id, String body, {required String clientRequestId}) {
    final d = _readable(id);
    _conversationAccess(d);
    final text = body.trim();
    if (text.isEmpty || text.length > 1000) {
      throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: [FieldError('body', text.isEmpty ? 'FIELD_REQUIRED' : 'LENGTH_INVALID')]);
    }
    if (!_active(d)) throw ApiException('INVALID_STATUS', statusCode: 409, currentStatus: d.offerStatus.api);
    final me = backend.me();
    final existing = d.messages.where((m) => m['sender_id'] == me.id && m['crid'] == clientRequestId).firstOrNull;
    if (existing != null) return Message.fromJson({...existing, 'mine': true});
    final m = {
      'id': 'mock-msg-${_ids++}', 'sender_type': me.isAdmin ? 'ADMIN' : 'ORGANIZATION', 'sender_name': me.isAdmin ? 'Administrator' : me.name,
      'sender_id': me.id, 'crid': clientRequestId, 'body': text, 'created_at': _now.toIso8601String(),
    };
    d.messages.add(m);
    for (final to in [d.donorId, d.receiverId].where((x) => x != me.id)) {
      backend.notify(to, 'NEW_MESSAGE', {'sender_name': m['sender_name']}, targetType: 'MATCH', targetId: d.id);
    }
    return Message.fromJson({...m, 'mine': true});
  }

  Map<String, dynamic> _checkValues(_Donation d, ArrangementValues v) {
    final fields = <FieldError>[];
    final nowAmman = ammanNow(_now);
    final day = DateTime(v.date.year, v.date.month, v.date.day);
    final minute = int.parse(v.startTime.split(':')[0]) * 60 + int.parse(v.startTime.split(':')[1]);
    if (day.isBefore(nowAmman.today) || (day == nowAmman.today && minute < nowAmman.minute)) {
      fields.add(const FieldError('date', 'START_IN_PAST'));
    }
    final expiry = d.offer['expiry_date'] as String?;
    if (expiry != null && formatApiDate(v.date).compareTo(expiry) > 0) fields.add(const FieldError('date', 'VALUE_OUT_OF_RANGE'));
    final loc = v.location.trim();
    if (loc.isEmpty) fields.add(const FieldError('location_text', 'FIELD_REQUIRED'));
    if (loc.length > 200) fields.add(const FieldError('location_text', 'LENGTH_INVALID'));
    if ((v.notes ?? '').trim().length > 500) fields.add(const FieldError('notes', 'LENGTH_INVALID'));
    if (fields.isNotEmpty) throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: fields);
    return v.toJson();
  }

  void _checkVersion(_Donation d, int? expected) {
    final a = d.arrangement;
    if (a != null && expected != a['version']) throw ApiException('ARRANGEMENT_CHANGED', statusCode: 409, currentVersion: a['version'] as int);
  }

  Arrangement propose(String id, ArrangementValues values, {int? expectedVersion}) {
    final d = _party(id);
    if (d.offerStatus != OfferStatus.matched) throw ApiException('INVALID_STATUS', statusCode: 409, currentStatus: d.offerStatus.api);
    final v = _checkValues(d, values);
    _checkVersion(d, expectedVersion);
    final side = _side(d);
    final before = d.arrangement;
    final hadAgreement = before?['agreed'] != null;
    d.arrangement = {
      'status': 'PROPOSED', 'version': (before?['version'] as int? ?? 0) + 1, 'proposed_by_side': side.api, 'proposal': v,
      'agreed': before?['agreed'], 'agreed_at': before?['agreed_at'],
    };
    _log(d, hadAgreement ? 'CHANGED' : 'PROPOSED');
    final other = side == MatchSide.donor ? d.receiverId : d.donorId;
    backend.notify(other, hadAgreement ? 'ARRANGEMENT_CHANGED' : 'ARRANGEMENT_PROPOSED', {'date': v['date'], 'start_time': v['start_time']},
        targetType: 'MATCH', targetId: d.id);
    return Arrangement.fromJson(_arrangement(d, side)!);
  }

  _Donation _respondable(String id, int expected) {
    final d = _party(id);
    final a = d.arrangement;
    if (a == null || a['status'] != 'PROPOSED' || a['proposed_by_side'] == _side(d).api || d.offerStatus != OfferStatus.matched) {
      throw ApiException('INVALID_STATUS', statusCode: 409, currentStatus: a?['status'] as String? ?? d.offerStatus.api);
    }
    _checkVersion(d, expected);
    return d;
  }

  Arrangement accept(String id, {required int expectedVersion}) {
    final d = _respondable(id, expectedVersion);
    final side = _side(d);
    if (!d.contacts.containsKey(side.api)) throw const ApiException('HANDOFF_CONTACT_REQUIRED', statusCode: 409);
    final a = d.arrangement!;
    d.arrangement = {...a, 'status': 'AGREED', 'version': (a['version'] as int) + 1, 'agreed': a['proposal'], 'agreed_at': _now.toIso8601String()};
    _log(d, 'AGREED');
    backend.notify(side == MatchSide.donor ? d.receiverId : d.donorId, 'ARRANGEMENT_AGREED', {}, targetType: 'MATCH', targetId: d.id);
    return Arrangement.fromJson(_arrangement(d, side)!);
  }

  Arrangement reject(String id, {required int expectedVersion, String? reason}) {
    final d = _respondable(id, expectedVersion);
    final side = _side(d);
    final a = d.arrangement!;
    d.arrangement = {...a, 'status': 'REJECTED', 'version': (a['version'] as int) + 1};
    _log(d, 'REJECTED');
    backend.notify(side == MatchSide.donor ? d.receiverId : d.donorId, 'ARRANGEMENT_REJECTED', {'reason': reason}, targetType: 'MATCH', targetId: d.id);
    return Arrangement.fromJson(_arrangement(d, side)!);
  }

  HandoffContact setContact(String id, {required String name, required String phone}) {
    final d = _party(id);
    final n = name.trim();
    final p = phone.replaceAll(RegExp(r'[\s-]'), '');
    final fields = <FieldError>[
      if (n.length < 2 || n.length > 100) const FieldError('name', 'LENGTH_INVALID'),
      if (!RegExp(r'^\+?[0-9]{8,15}$').hasMatch(p)) const FieldError('phone', 'PHONE_INVALID'),
    ];
    if (fields.isNotEmpty) throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: fields);
    if (!_active(d)) throw ApiException('INVALID_STATUS', statusCode: 409, currentStatus: d.offerStatus.api);
    final side = _side(d);
    d.contacts[side.api] = {'name': n, 'phone': p, 'updated_at': _now.toIso8601String()};
    _log(d, 'CONTACT_SET');
    return HandoffContact(side: side, name: n, phone: p);
  }

  ReportRef report(String id, ProblemType type, String description, {required String clientRequestId}) {
    final d = _party(id);
    final me = backend.me();
    final again = d.reports.where((r) => r['reporter'] == me.id && r['crid'] == clientRequestId).firstOrNull;
    if (again != null) return ReportRef.fromJson(again);
    final text = description.trim();
    if (text.length < 10 || text.length > 1000) {
      throw const ApiException('VALIDATION_ERROR', statusCode: 400, fields: [FieldError('description', 'LENGTH_INVALID')]);
    }
    if (d.reports.any((r) => r['reporter'] == me.id && r['status'] != 'RESOLVED')) throw const ApiException('ALREADY_EXISTS', statusCode: 409);
    final r = {'id': 'mock-report-${_ids++}', 'status': 'OPEN', 'created_at': _now.toIso8601String(), 'reporter': me.id, 'crid': clientRequestId,
               'type': type.api, 'description': text};
    d.reports.add(r);
    backend.notify(me.id, 'REPORT_RECEIVED', {'report_id': r['id']}, targetType: 'MATCH', targetId: d.id);
    return ReportRef.fromJson(r);
  }


  // ---------------------------------------------------------------------------------------- 2.7 (docs/contracts/thc.md)

  void _underReview(_Donation d, String route) {
    d.offerStatus = OfferStatus.underReview;
    d.underReview = {'since': _now.toIso8601String(), 'route': route, 'review_deadline_at': d.reviewDeadline?.toIso8601String()};
    d.timeline.insert(0, {'at': _now.toIso8601String(), 'source': 'OFFER', 'event': 'UNDER_REVIEW', 'actor_name': 'System', 'detail': route});
    backend.notify(d.donorId, 'DONATION_UNDER_REVIEW', {'route': route}, targetType: 'MATCH', targetId: d.id);
    backend.notify(d.receiverId, 'DONATION_UNDER_REVIEW', {'route': route}, targetType: 'MATCH', targetId: d.id);
  }

  void _complete(_Donation d, String actorType, {String? reason}) {
    d.offerStatus = OfferStatus.completed;
    d.matchStatus = 'COMPLETED';
    d.outcome = {'outcome': 'COMPLETED', 'reason': reason, 'actor_type': actorType, 'at': _now.toIso8601String()};
    d.timeline.insert(0, {'at': _now.toIso8601String(), 'source': 'OUTCOME', 'event': 'COMPLETED', 'actor_name': backend.me().name, 'detail': reason});
  }

  Donation confirm(String id, ConfirmationAnswer answer, {String? receivedQuantity, String? note, String? reason}) {
    final d = _party(id);
    final side = _side(d);
    final allowed = side == MatchSide.donor ? {ConfirmationAnswer.handedOver, ConfirmationAnswer.didNotHappen}
                                            : {ConfirmationAnswer.received, ConfirmationAnswer.didNotHappen};
    if (!allowed.contains(answer)) throw const ApiException('VALIDATION_ERROR', statusCode: 400, fields: [FieldError('answer', 'INVALID_FORMAT')]);
    final offerQty = double.parse(d.offer['quantity'] as String);
    final fields = <FieldError>[];
    double? qty;
    if (answer == ConfirmationAnswer.received) {
      qty = double.tryParse((receivedQuantity ?? '').trim());
      final whole = d.offer['unit'] == 'PIECES' || d.offer['unit'] == 'BOXES';
      if (qty == null) {
        fields.add(const FieldError('received_quantity', 'FIELD_REQUIRED'));
      } else if (qty <= 0 || qty > offerQty) {
        fields.add(const FieldError('received_quantity', 'VALUE_OUT_OF_RANGE'));
      } else if (whole && qty != qty.roundToDouble()) {
        fields.add(const FieldError('received_quantity', 'INVALID_FORMAT'));
      } else if (qty != offerQty && (note ?? '').trim().isEmpty) {
        fields.add(const FieldError('note', 'FIELD_REQUIRED'));
      }
    }
    if (answer == ConfirmationAnswer.didNotHappen && (reason ?? '').trim().isEmpty) fields.add(const FieldError('reason', 'REASON_REQUIRED'));
    if (fields.isNotEmpty) throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: fields);
    if (d.confirmations.containsKey(side.api)) throw const ApiException('ALREADY_RESPONDED', statusCode: 409);
    if (!_mayConfirm(d, side)) throw ApiException('INVALID_STATUS', statusCode: 409, currentStatus: d.offerStatus.api);
    final first = d.confirmations.isEmpty;
    d.confirmations[side.api] = {
      'answer': answer.api, 'received_quantity': qty?.toStringAsFixed(2), 'note': (note ?? '').trim().isEmpty ? null : note!.trim(),
      'reason': (reason ?? '').trim().isEmpty ? null : reason!.trim(), 'at': _now.toIso8601String(),
    };
    if (first) d.reviewDeadline = _now.add(const Duration(hours: 48));
    d.timeline.insert(0, {'at': _now.toIso8601String(), 'source': 'CONFIRMATION', 'event': answer.api, 'actor_name': backend.me().name, 'detail': null});
    final negative = d.confirmations.values.any((c) => c['answer'] == 'DID_NOT_HAPPEN');
    final positive = d.confirmations.values.any((c) => c['answer'] != 'DID_NOT_HAPPEN');
    if (d.offerStatus == OfferStatus.underReview) {
      if (!negative && d.confirmations.length == 2) _complete(d, 'SYSTEM');
    } else if (negative) {
      _underReview(d, positive ? 'CONFLICT' : 'DID_NOT_HAPPEN');
    } else {
      if (answer == ConfirmationAnswer.handedOver) d.offerStatus = OfferStatus.collected;
      if (d.confirmations.length == 2) {
        d.offerStatus = OfferStatus.collected;
        _complete(d, 'ORGANIZATION');
      }
    }
    if (d.offerStatus == OfferStatus.completed) {
      backend.notify(d.donorId, 'DONATION_COMPLETED', {}, targetType: 'MATCH', targetId: d.id);
      backend.notify(d.receiverId, 'DONATION_COMPLETED', {}, targetType: 'MATCH', targetId: d.id);
    }
    return get(id);
  }

  _Donation _adminTarget(String id, String reason, Set<OfferStatus> from) {
    final me = backend.me();
    if (!me.isAdmin) throw const ApiException('FORBIDDEN', statusCode: 403);
    final d = _readable(id);
    if (reason.trim().isEmpty) throw const ApiException('VALIDATION_ERROR', statusCode: 400, fields: [FieldError('reason', 'REASON_REQUIRED')]);
    if (!from.contains(d.offerStatus)) throw ApiException('INVALID_STATUS', statusCode: 409, currentStatus: d.offerStatus.api);
    return d;
  }

  void _resolved(_Donation d, String event) {
    backend.notify(d.donorId, event, {}, targetType: 'MATCH', targetId: d.id);
    backend.notify(d.receiverId, event, {}, targetType: 'MATCH', targetId: d.id);
  }

  Donation moveUnderReview(String id, String reason) {
    final d = _adminTarget(id, reason, {OfferStatus.matched, OfferStatus.collected});
    if (!d.reports.any((r) => r['status'] != 'RESOLVED')) throw const ApiException('NO_OPEN_REPORT', statusCode: 409);
    _underReview(d, 'ADMIN_REPORT');
    return get(id);
  }

  Donation extend(String id, String reason) {
    final d = _adminTarget(id, reason, {OfferStatus.underReview});
    d.reviewDeadline = _now.add(const Duration(hours: 48));
    d.underReview = {...?d.underReview, 'review_deadline_at': d.reviewDeadline!.toIso8601String()};
    _resolved(d, 'DONATION_EXTENDED');
    return get(id);
  }

  Donation complete(String id, String reason) {
    final d = _adminTarget(id, reason, {OfferStatus.underReview});
    _complete(d, 'ADMIN', reason: reason.trim());
    _resolved(d, 'DONATION_RESOLVED');
    return get(id);
  }

  Donation cancel(String id, String reason) {
    final d = _adminTarget(id, reason, {OfferStatus.underReview});
    d.offerStatus = OfferStatus.cancelled;
    d.matchStatus = 'CANCELLED';
    d.outcome = {'outcome': 'FAILED_COLLECTION', 'reason': reason.trim(), 'actor_type': 'ADMIN', 'at': _now.toIso8601String()};
    d.timeline.insert(0, {'at': _now.toIso8601String(), 'source': 'OUTCOME', 'event': 'FAILED_COLLECTION', 'actor_name': 'Administrator', 'detail': reason});
    _resolved(d, 'DONATION_RESOLVED');
    return get(id);
  }

  PageResult<DonationSummary> underReviewList({int page = 1}) {
    if (!backend.me().isAdmin) throw const ApiException('FORBIDDEN', statusCode: 403);
    final all = _items.values.where((d) => d.offerStatus == OfferStatus.underReview).toList()
      ..sort((a, b) => (a.underReview?['since'] as String? ?? '').compareTo(b.underReview?['since'] as String? ?? ''));
    return _page([
      for (final d in all)
        DonationSummary.fromJson({
          'id': d.id, 'view': 'ACTIVE', 'offer_status': d.offerStatus.api, 'match_status': d.matchStatus, 'item_name': d.offer['item_name'],
          'category': d.offer['category'], 'offer_quantity': d.offer['quantity'], 'unit': d.offer['unit'],
          'counterparty': {'id': d.receiverId, 'name': d.receiverName}, 'confirmed_at': d.confirmedAt.toIso8601String(),
          'under_review_age_hours': _now.difference(DateTime.parse(d.underReview!['since'] as String)).inHours,
          'highlight': _now.difference(DateTime.parse(d.underReview!['since'] as String)) > const Duration(days: 5),
        }),
    ], page);
  }

  // ---------------------------------------------------------------------------------------- test hooks

  bool exists(String id) => _items.containsKey(id);
  void setOfferStatus(String id, OfferStatus s) => _items[id]!.offerStatus = s;
  int reportCount(String id) => _items[id]!.reports.length;
  void clearContact(String id, MatchSide side) => _items[id]!.contacts.remove(side.api);

  PageResult<T> _page<T>(List<T> all, int page) =>
      PageResult(items: all.skip((page - 1) * 20).take(20).toList(), page: page, total: all.length);

  // ---------------------------------------------------------------------------------------- seed

  void _seed() {
    final now = _now;
    final today = ammanNow(now).today;
    String day(int n) => formatApiDate(today.add(Duration(days: n)));
    const pickup = {'address_text': 'شارع الرينبو 12، عمّان', 'latitude': 31.9497, 'longitude': 35.9238};
    const charity = {'address_text': 'شارع الجامعة 45، عمّان', 'latitude': 31.9896, 'longitude': 35.8723};
    Map<String, dynamic> offer(String id, String name, String cat, String qty, String unit, {String? expiry}) => {
      'id': id, 'item_name': name, 'category': cat, 'quantity': qty, 'unit': unit, 'status': 'MATCHED', 'expiry_date': expiry,
      'availability_start': day(0), 'availability_end': day(5), 'notes': null,
      'handling': {'refrigerated': null, 'sealed_packaging': true, 'fits_passenger_car': true},
      'collection_windows': [{'id': '$id-w', 'date': day(1), 'start_time': '10:00', 'end_time': '13:00'}], 'photos': [],
    };
    Map<String, dynamic> request(String id, String? name, String cat, String qty, String unit) => {
      'id': id, 'item_name': name, 'category': cat, 'quantity': qty, 'remaining_quantity': '0.00', 'unit': unit, 'urgency': 'HIGH',
      'needed_by': day(4), 'open_until': day(3), 'notes': null, 'status': 'MATCHED',
      'handling_required': {'refrigerated': false, 'sealed_packaging': true, 'fits_passenger_car': false},
      'collection_windows': [{'id': '$id-w', 'date': day(1), 'start_time': '09:00', 'end_time': '12:00'}],
    };
    _Donation add(String id, OfferStatus status, Map<String, dynamic> o, Map<String, dynamic> r, Duration age) {
      final d = _Donation(id: id, donorId: 'mock-2', donorName: 'مطعم الياسمين', receiverId: 'mock-3', receiverName: 'جمعية الخير الخيرية',
          offer: o, request: r, offerStatus: status, confirmedAt: now.subtract(age), pickup: pickup, requestAddress: charity, prefillDate: day(1))
        ..counted = o['quantity'] as String
        ..contacts.addAll({
          'DONOR': {'name': 'علي صالح', 'phone': '+962791234567', 'updated_at': now.subtract(age).toIso8601String()},
          'RECEIVER': {'name': 'هدى كمال', 'phone': '+962781112233', 'updated_at': now.subtract(age).toIso8601String()},
        });
      d.timeline.add({'at': d.confirmedAt.toIso8601String(), 'source': 'MATCH', 'event': 'CONFIRMED', 'actor_name': 'جمعية الخير الخيرية', 'detail': null});
      _items[id] = d;
      return d;
    }

    final meals = add('mock-match-4', OfferStatus.matched, offer('mock-offer-3', 'وجبات مطبوخة', 'COOKED_FOOD', '25', 'PIECES', expiry: day(2)),
        request('mock-request-3', 'وجبات', 'COOKED_FOOD', '25.00', 'PIECES'), const Duration(hours: 1));
    meals.messages.addAll([
      {'id': 'mock-msg-a', 'sender_type': 'ORGANIZATION', 'sender_name': 'جمعية الخير الخيرية', 'sender_id': 'mock-3', 'crid': 'x1',
       'body': 'شكراً لكم! متى يناسبكم الاستلام؟', 'created_at': now.subtract(const Duration(minutes: 40)).toIso8601String()},
      {'id': 'mock-msg-b', 'sender_type': 'ORGANIZATION', 'sender_name': 'مطعم الياسمين', 'sender_id': 'mock-2', 'crid': 'x2',
       'body': 'غداً صباحاً إن أمكن.', 'created_at': now.subtract(const Duration(minutes: 30)).toIso8601String()},
    ]);

    final bread = add('mock-donation-2', OfferStatus.matched, offer('mock-offer-7', 'Bread', 'COOKED_FOOD', '60', 'PIECES', expiry: day(1)),
        request('mock-request-8', 'Bread', 'COOKED_FOOD', '60.00', 'PIECES'), const Duration(hours: 5));
    bread.arrangement = {
      'status': 'PROPOSED', 'version': 1, 'proposed_by_side': 'RECEIVER',
      'proposal': {'transport_method': 'CHARITY_COLLECTS', 'date': day(1), 'start_time': '10:30', 'location_text': pickup['address_text'], 'notes': 'سيارة فان بيضاء'},
      'agreed': null, 'agreed_at': null,
    };
    bread.reports.add({'id': 'mock-report-0', 'status': 'OPEN', 'created_at': now.subtract(const Duration(hours: 1)).toIso8601String(),
                       'reporter': 'mock-3', 'crid': 'r0', 'type': 'OTHER', 'description': 'Need the bread sliced, please confirm.'});

    final milk = add('mock-donation-5', OfferStatus.matched, offer('mock-offer-9', 'Milk', 'PACKAGED_FOOD', '10', 'BOXES', expiry: day(20)),
        request('mock-request-10', 'Milk', 'PACKAGED_FOOD', '10.00', 'BOXES'), const Duration(days: 2));
    final agreedValues = {'transport_method': 'CHARITY_COLLECTS', 'date': day(0), 'start_time': '08:00', 'location_text': pickup['address_text'], 'notes': null};
    milk.arrangement = {'status': 'AGREED', 'version': 2, 'proposed_by_side': 'DONOR', 'proposal': agreedValues, 'agreed': agreedValues,
                        'agreed_at': now.subtract(const Duration(days: 1)).toIso8601String()};

    final blankets = add('mock-donation-4', OfferStatus.underReview, offer('mock-offer-10', 'Blankets', 'OTHER', '15', 'PIECES'),
        request('mock-request-11', 'Blankets', 'OTHER', '15.00', 'PIECES'), const Duration(days: 9));
    blankets.arrangement = {'status': 'AGREED', 'version': 2, 'proposed_by_side': 'RECEIVER', 'proposal': agreedValues, 'agreed': agreedValues,
                            'agreed_at': now.subtract(const Duration(days: 8)).toIso8601String()};
    blankets.confirmations['RECEIVER'] = {'answer': 'DID_NOT_HAPPEN', 'received_quantity': null, 'note': null, 'reason': 'Nobody came.',
                                          'at': now.subtract(const Duration(days: 6)).toIso8601String()};
    blankets.underReview = {'since': now.subtract(const Duration(days: 6)).toIso8601String(), 'route': 'DID_NOT_HAPPEN',
                            'review_deadline_at': now.subtract(const Duration(days: 4)).toIso8601String()};

    add('mock-donation-3', OfferStatus.completed, offer('mock-offer-8', 'Rice', 'PACKAGED_FOOD', '15.00', 'KG'),
        request('mock-request-9', 'Rice', 'PACKAGED_FOOD', '15.00', 'KG'), const Duration(days: 6));
  }
}

class _Donation {
  _Donation({
    required this.id,
    required this.donorId,
    required this.donorName,
    required this.receiverId,
    required this.receiverName,
    required this.offer,
    required this.request,
    required this.offerStatus,
    required this.confirmedAt,
    required this.pickup,
    required this.requestAddress,
    required this.prefillDate,
  });

  final String id, donorId, donorName, receiverId, receiverName;
  final Map<String, dynamic> offer, request, pickup, requestAddress;
  OfferStatus offerStatus;
  final DateTime confirmedAt;
  final String prefillDate;
  String matchStatus = 'CONFIRMED';
  String? counted;
  Map<String, dynamic>? arrangement;
  final Map<String, Map<String, dynamic>> contacts = {};
  final List<Map<String, dynamic>> messages = [];
  final List<Map<String, dynamic>> reports = [];
  final List<Map<String, dynamic>> timeline = [];
  final Map<String, Map<String, dynamic>> confirmations = {};
  Map<String, dynamic>? outcome;
  Map<String, dynamic>? underReview;
  DateTime? reviewDeadline;
}
