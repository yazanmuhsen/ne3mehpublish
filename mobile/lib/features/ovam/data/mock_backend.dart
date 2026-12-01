import 'dart:convert';
import 'dart:typed_data';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/language.dart';
import '../../../core/validation.dart';
import '../../auth/data/models.dart';
import '../../na/data/models.dart';
import 'models.dart';

/// In-memory stand-in for the module 2.1 backend (docs/contracts/ovam.md), shared by
/// MockAuthRepository and MockOvamRepository. It applies the same rules as the backend
/// (BR-OVAM-02/04/05/12, GR-02) so screens can be built and tested without a server.
class MockBackend {
  MockBackend({DateTime Function()? clock, this.delay = Duration.zero, bool seed = true})
    : _clock = clock ?? DateTime.now {
    if (seed) _seed();
  }

  static const password = 'Ne3meh-dev-2026';
  static const lockoutFailures = 5;
  static const lockoutDuration = Duration(minutes: 15);
  static const resetValidity = Duration(hours: 1);

  final DateTime Function() _clock;
  final Duration delay;

  final Map<String, _Record> _records = {};
  final List<_ChangeRequest> _changeRequests = [];
  final Map<String, _ResetToken> _resetTokens = {};
  int _ids = 100;
  int _noteIds = 1;

  /// Module 2.8: stored notifications (newest last) and push tokens (token → account id).
  final List<AppNotification> _notes = [];
  final Map<String, String> _noteRecipient = {};
  final Map<String, String> deviceTokens = {};

  /// The account of the one session this device holds (null = logged out).
  String? currentId;

  /// Last reset token created (shown in development instead of an email).
  String? lastResetToken;

  /// Test hook: the next call fails with this exception (e.g. a network error).
  ApiException? failNext;

  DateTime get now => _clock().toUtc();

  Future<void> tick() async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final f = failNext;
    if (f != null) {
      failNext = null;
      throw f;
    }
  }

  // ======================================================================== auth (foundation)

  Account login(String email, String pw) {
    final r = _byEmail(email);
    if (r == null) throw const ApiException('INVALID_CREDENTIALS', statusCode: 401);
    if (r.lockedUntil != null && r.lockedUntil!.isAfter(now)) {
      throw ApiException('ACCOUNT_LOCKED', statusCode: 423, lockedUntil: r.lockedUntil);
    }
    if (pw != r.password) {
      r.failed++;
      if (r.failed >= lockoutFailures) {
        r.failed = 0;
        r.lockedUntil = now.add(lockoutDuration);
        throw ApiException('ACCOUNT_LOCKED', statusCode: 423, lockedUntil: r.lockedUntil);
      }
      throw const ApiException('INVALID_CREDENTIALS', statusCode: 401);
    }
    _refuseRestricted(r.account);
    r.failed = 0;
    r.lockedUntil = null;
    currentId = r.account.id;
    return view(r.account.id);
  }

  Account me() => view(_current().account.id);

  void logout() {
    // The device token registered by this session is removed at logout (Q-15).
    deviceTokens.removeWhere((_, owner) => owner == currentId);
    currentId = null;
  }

  void setLanguage(AppLanguage language) {
    final r = _current();
    r.account = r.account.copyWith(language: language);
  }

  // ======================================================================== visitor

  Account register(RegistrationInput input) {
    final email = input.email.trim().toLowerCase();
    final errors = <FieldError>[
      ..._check('name', Validators.name(input.name)),
      ..._check('address_text', Validators.address(input.addressText)),
      ..._check('contact_person_name', Validators.contactPerson(input.contactPersonName)),
      ..._check('email', Validators.email(email)),
      ..._check('phone', Validators.phone(input.phone)),
      ..._check('password', Validators.password(input.password)),
      ..._check('latitude', Validators.location(input.latitude, input.longitude, required: input.category.needsLocation)),
      if (input.category.needsRegistration) ...[
        ..._check('registration_number', Validators.registrationNumber(input.registrationNumber)),
        if (input.document == null) const FieldError('document', 'DOCUMENT_REQUIRED'),
      ],
      if (input.category.isIndependent && (input.participantCount ?? 0) < 1)
        FieldError('participant_count', input.participantCount == null ? 'FIELD_REQUIRED' : 'PARTICIPANTS_INVALID'),
    ];
    if (errors.isNotEmpty) throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: errors);
    if (input.document != null) _checkFile(input.document!, allowPdf: true);
    if (_byEmail(email) != null) throw const ApiException('EMAIL_TAKEN', statusCode: 409);

    final id = _newId();
    final account = Account(
      id: id,
      email: email,
      role: Role.org,
      status: AccountStatus.pending,
      name: input.name.trim(),
      language: input.language,
      category: input.category,
      orgType: input.category.orgType,
      kind: input.category.kind,
      registrationNumber: input.category.needsRegistration ? input.registrationNumber?.trim() : null,
      addressText: input.addressText.trim(),
      latitude: input.latitude,
      longitude: input.longitude,
      contactPersonName: input.contactPersonName.trim(),
      phone: Validators.normalizePhone(input.phone),
      hasDocument: input.document != null,
      participantCount: input.category.isIndependent ? input.participantCount : null,
      createdAt: now,
    );
    final r = _Record(account, input.password)
      ..document = input.document == null ? null : _download(input.document!.bytes);
    _records[id] = r;
    _log(r, 'REGISTERED', null, AccountStatus.pending, 'ORGANIZATION', r.account.name);
    currentId = id;
    return view(id);
  }

  void requestPasswordReset(String email) {
    final code = Validators.email(email);
    if (code != null) {
      throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: [FieldError('email', code)]);
    }
    final r = _byEmail(email);
    if (r == null) return; // same answer either way (BR-OVAM-05.5)
    for (final t in _resetTokens.values.where((t) => t.accountId == r.account.id)) {
      t.invalidated = true;
    }
    final token = 'reset-${_newId()}';
    _resetTokens[token] = _ResetToken(r.account.id, now.add(resetValidity));
    lastResetToken = token;
  }

  void confirmPasswordReset(String token, String newPassword) {
    final code = Validators.password(newPassword);
    if (code != null) {
      throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: [FieldError('new_password', code)]);
    }
    final t = _resetTokens[token];
    if (t == null || t.used || t.invalidated || !t.expiresAt.isAfter(now)) {
      throw const ApiException('INVALID_OR_EXPIRED_TOKEN', statusCode: 400);
    }
    t.used = true;
    final r = _records[t.accountId]!
      ..password = newPassword
      ..failed = 0
      ..lockedUntil = null;
    r.account = r.account; // other sessions stay open (A-OVAM-17)
  }

  // ======================================================================== own account

  Account updateProfile(ProfilePatch patch) {
    final r = _currentOrg();
    final a = r.account;
    if (a.status == AccountStatus.pending) throw const ApiException('NOT_EDITABLE_IN_STATUS', statusCode: 403);
    _requireStatus(a, {AccountStatus.approved, AccountStatus.rejected});
    final rejected = a.status == AccountStatus.rejected;
    final independent = a.category?.isIndependent ?? false;
    const always = {'description', 'address_text', 'latitude', 'longitude', 'phone', 'contact_person_name'};

    for (final key in patch.fields.keys) {
      if (always.contains(key)) continue;
      if (key == 'participant_count' && independent) continue;
      if (key == 'name' && (rejected || independent)) continue;
      if (key == 'registration_number') {
        if (rejected && !independent) continue;
        if (!rejected && !independent) _fail('USE_CHANGE_REQUEST', 400, key);
      }
      if (key == 'name' && !rejected && !independent) _fail('USE_CHANGE_REQUEST', 400, key);
      if (key == 'category' && rejected) continue;
      _fail('FIELD_NOT_EDITABLE', 400, key);
    }

    final f = patch.fields;
    final category = f.containsKey('category') ? Category.parse(f['category']) : a.category;
    final errors = <FieldError>[
      if (f.containsKey('category') && category == null) const FieldError('category', 'CATEGORY_INVALID'),
      if (f.containsKey('name')) ..._check('name', Validators.name(f['name'] as String?)),
      if (f.containsKey('description')) ..._check('description', Validators.description(f['description'] as String?)),
      if (f.containsKey('address_text')) ..._check('address_text', Validators.address(f['address_text'] as String?)),
      if (f.containsKey('contact_person_name'))
        ..._check('contact_person_name', Validators.contactPerson(f['contact_person_name'] as String?)),
      if (f.containsKey('phone')) ..._check('phone', Validators.phone(f['phone'] as String?)),
      if (f.containsKey('registration_number'))
        ..._check('registration_number', Validators.registrationNumber(f['registration_number'] as String?)),
      if (f.containsKey('participant_count'))
        ..._check('participant_count', Validators.participants('${f['participant_count'] ?? ''}')),
      if (f.containsKey('latitude') || f.containsKey('longitude'))
        ..._check(
          'latitude',
          Validators.location(
            (f.containsKey('latitude') ? f['latitude'] : a.latitude) as double?,
            (f.containsKey('longitude') ? f['longitude'] : a.longitude) as double?,
            required: (category ?? a.category)?.needsLocation ?? false,
          ),
        ),
    ];
    if (errors.isNotEmpty) throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: errors);

    var next = a.copyWith(
      category: category,
      name: (f['name'] as String?)?.trim(),
      description: (f['description'] as String?)?.trim(),
      clearDescription: f.containsKey('description') && f['description'] == null,
      addressText: (f['address_text'] as String?)?.trim(),
      contactPersonName: (f['contact_person_name'] as String?)?.trim(),
      phone: f['phone'] == null ? null : Validators.normalizePhone(f['phone'] as String),
      registrationNumber: (f['registration_number'] as String?)?.trim(),
      latitude: f['latitude'] as double?,
      longitude: f['longitude'] as double?,
      clearLocation: f.containsKey('latitude') && f['latitude'] == null,
      participantCount: f['participant_count'] == null ? null : int.parse('${f['participant_count']}'),
    );
    if (category != null && category != a.category) {
      // Fields the new category does not use are cleared (BR-OVAM-01).
      if (!category.needsRegistration) {
        next = next.copyWith(clearRegistration: true);
        r.document = null;
      }
      if (!category.isIndependent) next = next.copyWith(clearParticipantCount: true);
    }
    r.account = next;
    return view(a.id);
  }

  String uploadLogo(PickedFile file) {
    final r = _currentOrg();
    if (r.account.status == AccountStatus.pending) throw const ApiException('NOT_EDITABLE_IN_STATUS', statusCode: 403);
    _requireStatus(r.account, {AccountStatus.approved, AccountStatus.rejected});
    _checkFile(file, allowPdf: false);
    r.logo = _download(file.bytes);
    final url = 'mock://logo/${r.account.id}/${_newId()}';
    r.account = r.account.copyWith(logoUrl: url);
    return url;
  }

  DownloadedFile logo(String url) {
    final r = _records.values.where((r) => r.account.logoUrl == url).firstOrNull;
    return r?.logo ?? (throw const ApiException('NOT_FOUND', statusCode: 404));
  }

  void uploadDocument(PickedFile file) {
    final r = _currentOrg();
    if (r.account.status != AccountStatus.rejected) {
      throw const ApiException('NOT_EDITABLE_IN_STATUS', statusCode: 403);
    }
    _checkFile(file, allowPdf: true);
    r.document = _download(file.bytes);
    r.account = r.account.copyWith(hasDocument: true);
  }

  Account resubmit() {
    final r = _currentOrg();
    final a = r.account;
    if (a.status != AccountStatus.rejected) {
      throw ApiException('INVALID_STATUS', statusCode: 409, currentStatus: a.status.api);
    }
    final c = a.category!;
    final errors = <FieldError>[
      if (c.needsRegistration && (a.registrationNumber ?? '').isEmpty) const FieldError('registration_number', 'FIELD_REQUIRED'),
      if (c.needsRegistration && r.document == null) const FieldError('document', 'DOCUMENT_REQUIRED'),
      if (c.needsLocation && !a.hasLocation) const FieldError('latitude', 'LOCATION_REQUIRED'),
      if (c.isIndependent && a.participantCount == null) const FieldError('participant_count', 'FIELD_REQUIRED'),
    ];
    if (errors.isNotEmpty) throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: errors);
    r.account = a.copyWith(status: AccountStatus.pending, clearLastDecision: true);
    _log(r, 'RESUBMITTED', AccountStatus.rejected, AccountStatus.pending, 'ORGANIZATION', a.name);
    return view(a.id);
  }

  ChangeRequest submitChangeRequest({String? requestedName, String? requestedRegistrationNumber, PickedFile? document}) {
    final r = _currentOrg();
    final a = r.account;
    if (a.status != AccountStatus.approved) throw const ApiException('ACCOUNT_NOT_APPROVED', statusCode: 403);
    if (a.category?.isIndependent ?? true) throw const ApiException('FORBIDDEN', statusCode: 403);
    if (_pendingFor(a.id) != null) throw const ApiException('CHANGE_REQUEST_PENDING', statusCode: 409);
    final name = requestedName?.trim();
    final number = requestedRegistrationNumber?.trim();
    final errors = <FieldError>[
      if ((name ?? '').isNotEmpty) ..._check('requested_name', Validators.name(name)),
      if ((number ?? '').isNotEmpty) ..._check('requested_registration_number', Validators.registrationNumber(number)),
    ];
    final changesName = (name ?? '').isNotEmpty && name != a.name;
    final changesNumber = (number ?? '').isNotEmpty && number != a.registrationNumber;
    if (errors.isEmpty && !changesName && !changesNumber) errors.add(const FieldError('requested_name', 'CHANGE_NOTHING_CHANGED'));
    if (changesNumber && document == null) errors.add(const FieldError('document', 'DOCUMENT_REQUIRED'));
    if (errors.isNotEmpty) throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: errors);
    if (document != null) _checkFile(document, allowPdf: true);
    final cr = _ChangeRequest(
      ChangeRequest(
        id: _newId(),
        status: ChangeRequestStatus.pending,
        accountId: a.id,
        accountName: a.name,
        currentName: a.name,
        requestedName: changesName ? name : null,
        currentRegistrationNumber: a.registrationNumber,
        requestedRegistrationNumber: changesNumber ? number : null,
        documentAvailable: document != null,
        createdAt: now,
      ),
      document == null ? null : _download(document.bytes),
    );
    _changeRequests.add(cr);
    return cr.request;
  }

  void cancelChangeRequest() {
    final r = _currentOrg();
    if (r.account.status != AccountStatus.approved) throw const ApiException('ACCOUNT_NOT_APPROVED', statusCode: 403);
    final cr = _pendingFor(r.account.id);
    if (cr == null) throw const ApiException('NOT_FOUND', statusCode: 404);
    _decide(cr, ChangeRequestStatus.cancelled, 'ORGANIZATION', null);
  }

  PublicOrganization organization(String id) {
    final me = _currentOrg();
    if (me.account.status != AccountStatus.approved) throw const ApiException('ACCOUNT_NOT_APPROVED', statusCode: 403);
    final r = _records[id];
    if (r == null || r.account.isAdmin || r.account.status != AccountStatus.approved) {
      throw const ApiException('NOT_FOUND', statusCode: 404);
    }
    final a = r.account;
    return PublicOrganization(
      id: a.id,
      name: a.name,
      orgType: a.orgType!,
      kind: a.kind,
      description: a.description,
      logoUrl: a.logoUrl,
      tags: [for (final t in tagsFor?.call(a.id) ?? const <Map<String, dynamic>>[]) TagRef.fromJson(t)],
      rating: r.rating,
    );
  }

  // ======================================================================== administrator

  PageResult<AdminAccountItem> adminAccounts({AccountStatus? status, int page = 1}) {
    _requireAdmin();
    final rows = _records.values.where((r) => !r.account.isAdmin && (status == null || r.account.status == status)).toList()
      ..sort((x, y) => status == AccountStatus.pending
          ? _submittedAt(x).compareTo(_submittedAt(y))
          : _submittedAt(y).compareTo(_submittedAt(x)));
    return _page(
      [
        for (final r in rows)
          AdminAccountItem(id: r.account.id, name: r.account.name, category: r.account.category, status: r.account.status, submittedAt: _submittedAt(r)),
      ],
      page,
    );
  }

  AdminAccountDetail adminAccount(String id) {
    _requireAdmin();
    final r = _orgTarget(id);
    return AdminAccountDetail(account: view(id), history: r.history.reversed.toList(), documentAvailable: r.document != null,
        activeTags: [for (final t in tagsFor?.call(id) ?? const <Map<String, dynamic>>[]) TagRef.fromJson(t)]);
  }

  DownloadedFile adminAccountDocument(String id) {
    _requireAdmin();
    return _orgTarget(id).document ?? (throw const ApiException('NOT_FOUND', statusCode: 404));
  }

  Account adminAccountAction(String id, AdminAction action, {String? reason}) {
    final admin = _requireAdmin();
    final r = _orgTarget(id);
    final needsReason = action == AdminAction.reject || action == AdminAction.suspend || action == AdminAction.deactivate;
    final reasonCode = needsReason ? Validators.reason(reason) : Validators.optionalReason(reason);
    if (reasonCode != null) {
      throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: [FieldError('reason', reasonCode)]);
    }
    final from = r.account.status;
    final (allowed, to, event) = switch (action) {
      AdminAction.approve => ({AccountStatus.pending}, AccountStatus.approved, 'APPROVED'),
      AdminAction.reject => ({AccountStatus.pending}, AccountStatus.rejected, 'REJECTED'),
      AdminAction.suspend => ({AccountStatus.approved}, AccountStatus.suspended, 'SUSPENDED'),
      AdminAction.deactivate => ({AccountStatus.approved, AccountStatus.suspended}, AccountStatus.deactivated, 'DEACTIVATED'),
      AdminAction.reactivate => ({AccountStatus.suspended}, AccountStatus.approved, 'REACTIVATED'),
    };
    if (!allowed.contains(from)) throw ApiException('INVALID_STATUS', statusCode: 409, currentStatus: from.api);
    final trimmed = (reason ?? '').trim().isEmpty ? null : reason!.trim();
    r.account = r.account.copyWith(
      status: to,
      lastDecision: to == AccountStatus.rejected ? LastDecision(event: event, reason: trimmed, at: now) : null,
      clearLastDecision: to != AccountStatus.rejected,
    );
    _log(r, event, from, to, 'ADMIN', admin.account.name, reason: trimmed);
    if (to == AccountStatus.suspended || to == AccountStatus.deactivated) {
      deviceTokens.removeWhere((_, owner) => owner == id); // nothing may be pushed to it (FR-NA-02)
    } else {
      notify(id, 'ACCOUNT_$event', {'reason': ?trimmed}, targetType: 'ACCOUNT', targetId: id);
    }
    if (to == AccountStatus.suspended || to == AccountStatus.deactivated) {
      final cr = _pendingFor(id);
      if (cr != null) _decide(cr, ChangeRequestStatus.cancelled, 'SYSTEM', null); // AC-OVAM-37
    }
    return view(id);
  }

  PageResult<ChangeRequest> adminChangeRequests({ChangeRequestStatus? status, int page = 1}) {
    _requireAdmin();
    final rows = _changeRequests.where((c) => status == null || c.request.status == status).toList()
      ..sort((x, y) => status == ChangeRequestStatus.pending
          ? x.request.createdAt.compareTo(y.request.createdAt)
          : y.request.createdAt.compareTo(x.request.createdAt));
    return _page([for (final c in rows) _withCurrent(c)], page);
  }

  ChangeRequest adminChangeRequest(String id) {
    _requireAdmin();
    return _withCurrent(_cr(id));
  }

  DownloadedFile adminChangeRequestDocument(String id) {
    _requireAdmin();
    return _cr(id).document ?? (throw const ApiException('NOT_FOUND', statusCode: 404));
  }

  ChangeRequest adminDecideChangeRequest(String id, {required bool approve, String? reason}) {
    final admin = _requireAdmin();
    final cr = _cr(id);
    if (!approve) {
      final code = Validators.reason(reason);
      if (code != null) throw ApiException('VALIDATION_ERROR', statusCode: 400, fields: [FieldError('reason', code)]);
    }
    if (cr.request.status != ChangeRequestStatus.pending) {
      throw ApiException('INVALID_STATUS', statusCode: 409, currentStatus: cr.request.status.api);
    }
    final r = _records[cr.request.accountId]!;
    final before = r.account;
    if (approve) {
      r.account = r.account.copyWith(name: cr.request.requestedName, registrationNumber: cr.request.requestedRegistrationNumber);
      if (cr.document != null) r.document = cr.document; // the old file is kept, no longer referenced (GR-11)
    }
    _decide(cr, approve ? ChangeRequestStatus.approved : ChangeRequestStatus.rejected, 'ADMIN', reason?.trim(), adminId: admin.account.id);
    final q = cr.request;
    final requested = {
      if (q.requestedName != null) 'name': q.requestedName,
      if (q.requestedRegistrationNumber != null) 'registration_number': q.requestedRegistrationNumber,
    };
    notify(
      q.accountId,
      approve ? 'CHANGE_REQUEST_APPROVED' : 'CHANGE_REQUEST_REJECTED',
      approve
          ? {
              'previous': {
                if (q.requestedName != null) 'name': before.name,
                if (q.requestedRegistrationNumber != null) 'registration_number': before.registrationNumber,
              },
              'new': requested,
            }
          : {'reason': reason?.trim(), 'requested': requested},
      targetType: 'PROFILE_CHANGE_REQUEST',
      targetId: q.id,
    );
    return _withCurrent(cr);
  }

  // ======================================================================== notifications (2.8)

  /// N2: the caller's notifications, newest first, 20 per page, with the unread count.
  NotificationPage notifications({int page = 1, bool unreadOnly = false}) {
    final me = _current().account.id;
    final mine = _notes.where((n) => _noteRecipient[n.id] == me).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final shown = unreadOnly ? mine.where((n) => !n.read).toList() : mine;
    final start = (page - 1) * 20;
    return NotificationPage(
      items: shown.skip(start).take(20).toList(),
      page: page,
      total: shown.length,
      unreadCount: mine.where((n) => !n.read).length,
    );
  }

  /// N3: another account's id → NOT_FOUND (GR-02); already read → no change.
  void markNotificationRead(String id) {
    final me = _current().account.id;
    final i = _notes.indexWhere((n) => n.id == id && _noteRecipient[n.id] == me);
    if (i < 0) throw const ApiException('NOT_FOUND', statusCode: 404);
    _notes[i] = _notes[i].copyWith(read: true);
  }

  /// N4.
  void markAllNotificationsRead() {
    final me = _current().account.id;
    for (var i = 0; i < _notes.length; i++) {
      if (_noteRecipient[_notes[i].id] == me && !_notes[i].read) _notes[i] = _notes[i].copyWith(read: true);
    }
  }

  /// N1: idempotent; a token held by another account moves to the caller.
  void registerDevice(String token, DevicePlatform platform) {
    deviceTokens[token] = _current().account.id;
  }

  /// What `notify()` does on the server: one in-app row, none for a Suspended/Deactivated recipient (FR-NA-02).
  void notify(String recipientId, String eventCode, Map<String, dynamic> params, {String? targetType, String? targetId, DateTime? at}) {
    final r = _records[recipientId];
    if (r == null || r.account.status == AccountStatus.suspended || r.account.status == AccountStatus.deactivated) return;
    final n = AppNotification(
      id: 'mock-n-${_noteIds++}',
      eventCode: eventCode,
      params: params,
      targetType: targetType,
      targetId: targetId,
      read: false,
      createdAt: at ?? now,
    );
    _notes.add(n);
    _noteRecipient[n.id] = recipientId;
  }

  /// Test hook: unread notifications of an account.
  int unreadFor(String email) {
    final id = _byEmail(email)!.account.id;
    return _notes.where((n) => _noteRecipient[n.id] == id && !n.read).length;
  }

  // ======================================================================== test / demo hooks

  /// Simulates an administrator changing an account from another device (e.g. AC-OVAM-38).
  void setStatus(String email, AccountStatus status) {
    final r = _byEmail(email)!;
    r.account = r.account.copyWith(status: status);
  }

  /// Module 2.16 test hook: an independent account updates its declared participant count (AC-USVR-01).
  void setParticipants(String accountId, int count) {
    final r = _records[accountId]!;
    r.account = r.account.copyWith(participantCount: count);
  }

  /// Module 2.16: every Approved Volunteer Provider (OPPORTUNITY_PUBLISHED recipients).
  List<String> approvedProviders() => [
    for (final r in _records.values)
      if (r.account.status == AccountStatus.approved && r.account.orgType == OrgType.volunteerProvider) r.account.id,
  ];

  /// Module 2.15: the tags an organization shows (set by the tag store); null = none yet.
  List<Map<String, dynamic>> Function(String accountId)? tagsFor;

  /// Module 2.13: the review store keeps each profile's rating (FR-ORR-05).
  void setRating(String accountId, Rating? rating) => _records[accountId]?.rating = rating;

  Account accountByEmail(String email) => view(_byEmail(email)!.account.id);

  int get accountCount => _records.length;

  // ======================================================================== helpers

  Account view(String id) {
    final r = _records[id]!;
    final cr = _pendingFor(id);
    return r.account.copyWith(
      pendingChangeRequest: cr == null
          ? null
          : PendingChangeSummary(
              id: cr.request.id,
              requestedName: cr.request.requestedName,
              requestedRegistrationNumber: cr.request.requestedRegistrationNumber,
              createdAt: cr.request.createdAt,
            ),
      clearPendingChange: cr == null,
    );
  }

  _Record _current() {
    final id = currentId;
    final r = id == null ? null : _records[id];
    if (r == null) throw const ApiException('UNAUTHENTICATED', statusCode: 401);
    final s = r.account.status;
    if (s == AccountStatus.suspended || s == AccountStatus.deactivated) {
      currentId = null; // the session ends (FR-OVAM-04.7)
      _refuseRestricted(r.account);
    }
    return r;
  }

  _Record _currentOrg() {
    final r = _current();
    if (r.account.isAdmin) throw const ApiException('FORBIDDEN', statusCode: 403);
    return r;
  }

  _Record _requireAdmin() {
    final r = _current();
    if (!r.account.isAdmin) throw const ApiException('FORBIDDEN', statusCode: 403);
    return r;
  }

  _Record _orgTarget(String id) {
    final r = _records[id];
    if (r == null || r.account.isAdmin) throw const ApiException('NOT_FOUND', statusCode: 404);
    return r;
  }

  _ChangeRequest _cr(String id) =>
      _changeRequests.where((c) => c.request.id == id).firstOrNull ?? (throw const ApiException('NOT_FOUND', statusCode: 404));

  _ChangeRequest? _pendingFor(String accountId) =>
      _changeRequests.where((c) => c.request.accountId == accountId && c.request.status == ChangeRequestStatus.pending).firstOrNull;

  ChangeRequest _withCurrent(_ChangeRequest c) {
    final a = _records[c.request.accountId]!.account;
    final q = c.request;
    final decided = q.status != ChangeRequestStatus.pending;
    return ChangeRequest(
      id: q.id,
      status: q.status,
      accountId: q.accountId,
      accountName: a.name,
      currentName: decided ? q.currentName : a.name,
      requestedName: q.requestedName,
      currentRegistrationNumber: decided ? q.currentRegistrationNumber : a.registrationNumber,
      requestedRegistrationNumber: q.requestedRegistrationNumber,
      documentAvailable: c.document != null,
      createdAt: q.createdAt,
      decidedAt: q.decidedAt,
      decidedByType: q.decidedByType,
      reason: q.reason,
    );
  }

  void _decide(_ChangeRequest c, ChangeRequestStatus to, String byType, String? reason, {String? adminId}) {
    final q = c.request;
    c.request = ChangeRequest(
      id: q.id,
      status: to,
      accountId: q.accountId,
      accountName: q.accountName,
      currentName: q.currentName,
      requestedName: q.requestedName,
      currentRegistrationNumber: q.currentRegistrationNumber,
      requestedRegistrationNumber: q.requestedRegistrationNumber,
      documentAvailable: c.document != null,
      createdAt: q.createdAt,
      decidedAt: now,
      decidedByType: byType,
      reason: reason,
    );
  }

  _Record? _byEmail(String email) {
    final e = email.trim().toLowerCase();
    return _records.values.where((r) => r.account.email == e).firstOrNull;
  }

  void _refuseRestricted(Account a) {
    if (a.status == AccountStatus.suspended) throw const ApiException('ACCOUNT_SUSPENDED', statusCode: 403);
    if (a.status == AccountStatus.deactivated) throw const ApiException('ACCOUNT_DEACTIVATED', statusCode: 403);
  }

  void _requireStatus(Account a, Set<AccountStatus> allowed) {
    if (!allowed.contains(a.status)) throw const ApiException('ACCOUNT_NOT_APPROVED', statusCode: 403);
  }

  Never _fail(String code, int status, String field) =>
      throw ApiException(code, statusCode: status, fields: [FieldError(field, code)]);

  List<FieldError> _check(String field, String? code) => code == null ? const [] : [FieldError(field, code)];

  void _checkFile(PickedFile f, {required bool allowPdf}) {
    final code = FileRules.check(f.bytes, allowPdf: allowPdf);
    if (code != null) throw ApiException(code, statusCode: code == 'FILE_TOO_LARGE' ? 413 : 415);
  }

  DownloadedFile _download(Uint8List bytes) =>
      DownloadedFile(bytes: bytes, contentType: FileRules.sniff(bytes.take(8).toList()) ?? 'application/octet-stream');

  DateTime _submittedAt(_Record r) =>
      r.history.lastWhere((h) => h.event == 'REGISTERED' || h.event == 'RESUBMITTED', orElse: () => r.history.first).at;

  void _log(_Record r, String event, AccountStatus? from, AccountStatus to, String actorType, String actorName, {String? reason}) {
    r.history.add(
      StatusHistoryEntry(event: event, fromStatus: from?.api, toStatus: to.api, actorType: actorType, actorName: actorName, reason: reason, at: now),
    );
  }

  PageResult<T> _page<T>(List<T> all, int page) {
    final start = (page - 1) * 20;
    return PageResult(items: all.skip(start).take(20).toList(), page: page, total: all.length);
  }

  String _newId() => 'mock-${_ids++}';

  // ======================================================================== seed (mirrors `python -m app.seed`)

  static final samplePdf = Uint8List.fromList(utf8.encode(_minimalPdf));
  static final samplePng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
  );

  void _seed() {
    final t0 = now.subtract(const Duration(days: 20));
    _Record add(
      String id,
      String email,
      String name,
      Category? category,
      AccountStatus status,
      AppLanguage lang, {
      Role role = Role.org,
      String? reg,
      String? address,
      double? lat,
      double? lng,
      String? contact,
      String? phone,
      String? description,
      int? participants,
      int daysAgo = 0,
      String? rejectReason,
      Rating? rating,
    }) {
      final created = t0.add(Duration(days: 20 - daysAgo));
      final hasDoc = category?.needsRegistration ?? false;
      final a = Account(
        id: id,
        email: email,
        role: role,
        status: status,
        name: name,
        language: lang,
        category: category,
        orgType: category?.orgType,
        kind: category?.kind,
        registrationNumber: reg,
        description: description,
        addressText: address,
        latitude: lat,
        longitude: lng,
        contactPersonName: contact,
        phone: phone,
        hasDocument: hasDoc,
        participantCount: participants,
        lastDecision: rejectReason == null ? null : LastDecision(event: 'REJECTED', reason: rejectReason, at: created.add(const Duration(days: 1))),
        createdAt: created,
      );
      final r = _Record(a, password)
        ..document = hasDoc ? DownloadedFile(bytes: samplePdf, contentType: 'application/pdf') : null
        ..rating = rating;
      if (role == Role.org) {
        r.history.add(StatusHistoryEntry(event: 'REGISTERED', toStatus: 'PENDING', actorType: 'ORGANIZATION', actorName: name, at: created));
        if (status != AccountStatus.pending) {
          final decided = status == AccountStatus.rejected ? 'REJECTED' : 'APPROVED';
          r.history.add(StatusHistoryEntry(
            event: decided,
            fromStatus: 'PENDING',
            toStatus: decided == 'REJECTED' ? 'REJECTED' : 'APPROVED',
            actorType: 'ADMIN',
            actorName: 'Ne3meh Admin',
            reason: rejectReason,
            at: created.add(const Duration(days: 1)),
          ));
        }
        if (status == AccountStatus.suspended) {
          r.history.add(StatusHistoryEntry(
            event: 'SUSPENDED', fromStatus: 'APPROVED', toStatus: 'SUSPENDED', actorType: 'ADMIN',
            actorName: 'Ne3meh Admin', reason: 'Repeated no-shows at handoff', at: created.add(const Duration(days: 3)),
          ));
        }
      }
      _records[id] = r;
      return r;
    }

    add('mock-1', 'admin@ne3meh.test', 'Ne3meh Admin', null, AccountStatus.approved, AppLanguage.en, role: Role.admin);
    add('mock-2', 'donator@ne3meh.test', 'مطعم الياسمين', Category.business, AccountStatus.approved, AppLanguage.ar,
        reg: '200145', address: 'شارع الرينبو 12، جبل عمّان', lat: 31.9515, lng: 35.9239, contact: 'سارة خالد',
        phone: '+962791234567', description: 'مطعم عائلي منذ 1998، نتبرع بالوجبات الفائضة يومياً.', daysAgo: 18,
        rating: const Rating(average: 4.6, count: 12));
    add('mock-3', 'receiver@ne3meh.test', 'جمعية الخير الخيرية', Category.charity, AccountStatus.approved, AppLanguage.ar,
        reg: 'CH-7781', address: 'شارع الجامعة 45، عمّان', lat: 32.0136, lng: 35.8711, contact: 'أحمد يوسف',
        phone: '+962795551234', description: 'نخدم 300 أسرة في شرق عمّان.', daysAgo: 17);
    add('mock-4', 'school@ne3meh.test', 'Amman Model School', Category.school, AccountStatus.approved, AppLanguage.en,
        reg: 'EDU-3321', address: 'Abdoun, Amman', contact: 'Rana Haddad', phone: '+962776661234', daysAgo: 16);
    add('mock-5', 'university@ne3meh.test', 'Al-Balqa Applied University — Volunteers Club', Category.university,
        AccountStatus.approved, AppLanguage.en, reg: 'UNI-0910', address: 'Salt', contact: 'Omar Saleh',
        phone: '+962788881234', daysAgo: 15);
    add('mock-6', 'volunteer@ne3meh.test', 'Helping Hands Volunteers', Category.independentVolunteer, AccountStatus.approved,
        AppLanguage.en, address: 'Irbid', contact: 'Lina Nasser', phone: '+962799991234', participants: 8, daysAgo: 14);
    add('mock-7', 'pending@ne3meh.test', 'سوبرماركت النور', Category.business, AccountStatus.pending, AppLanguage.ar,
        reg: '301777', address: 'الزرقاء، شارع السعادة', lat: 32.0728, lng: 36.0880, contact: 'خالد منصور',
        phone: '+962797771234', daysAgo: 6);
    add('mock-8', 'bakery@ne3meh.test', 'مخبز السنابل', Category.business, AccountStatus.pending, AppLanguage.ar,
        reg: '301900', address: 'ماركا، عمّان', lat: 31.9850, lng: 35.9890, contact: 'محمود عيسى',
        phone: '+962786661234', daysAgo: 9);
    add('mock-9', 'hope@ne3meh.test', 'Hope Charity Society', Category.charity, AccountStatus.pending, AppLanguage.en,
        reg: 'CH-9001', address: 'Jabal Al-Hussein, Amman', lat: 31.9700, lng: 35.9100, contact: 'Maha Odeh',
        phone: '+962775551111', daysAgo: 2);
    add('mock-10', 'rejected@ne3meh.test', 'Fresh Mart', Category.business, AccountStatus.rejected, AppLanguage.en,
        reg: '12', address: 'Sweileh, Amman', lat: 32.0200, lng: 35.8400, contact: 'Ali Kareem',
        phone: '+962791110000', daysAgo: 8, rejectReason: 'The licence image is unreadable. Please upload a clear copy.');
    add('mock-11', 'suspended@ne3meh.test', 'Old Bakery', Category.business, AccountStatus.suspended, AppLanguage.en,
        reg: '400100', address: 'Madaba', lat: 31.7160, lng: 35.7940, contact: 'Sami Fares', phone: '+962790001111', daysAgo: 12);

    _changeRequests.add(_ChangeRequest(
      ChangeRequest(
        id: 'mock-cr-1',
        status: ChangeRequestStatus.pending,
        accountId: 'mock-3',
        accountName: 'جمعية الخير الخيرية',
        currentName: 'جمعية الخير الخيرية',
        requestedName: 'جمعية الخير للتنمية المجتمعية',
        currentRegistrationNumber: 'CH-7781',
        documentAvailable: true,
        createdAt: now.subtract(const Duration(days: 1)),
      ),
      DownloadedFile(bytes: samplePdf, contentType: 'application/pdf'),
    ));

    // Module 2.8: a realistic notification center (events of later modules use their catalogue codes).
    void seedNote(String to, String code, Map<String, dynamic> params, Duration ago, {String? type, String? target, bool read = false}) {
      notify(to, code, params, targetType: type, targetId: target, at: now.subtract(ago));
      if (read) _notes[_notes.length - 1] = _notes.last.copyWith(read: true);
    }

    seedNote('mock-2', 'ACCOUNT_APPROVED', {}, const Duration(days: 17), type: 'ACCOUNT', target: 'mock-2', read: true);
    seedNote('mock-2', 'MATCH_PROPOSED', {'count': 2}, const Duration(hours: 1), type: 'OFFER', target: 'mock-offer-1');
    seedNote('mock-2', 'NEW_MESSAGE', {'sender_name': 'جمعية الخير الخيرية'}, const Duration(minutes: 10), type: 'MATCH', target: 'mock-match-1');
    seedNote('mock-3', 'ACCOUNT_APPROVED', {}, const Duration(days: 16), type: 'ACCOUNT', target: 'mock-3', read: true);
    seedNote('mock-4', 'OPPORTUNITY_PUBLISHED', {'title': 'Food parcel packing day'}, const Duration(hours: 3), type: 'OPPORTUNITY', target: 'mock-opp-1');
    seedNote('mock-10', 'ACCOUNT_REJECTED', {'reason': 'The licence image is unreadable. Please upload a clear copy.'},
        const Duration(days: 11), type: 'ACCOUNT', target: 'mock-10');
  }
}

class _Record {
  _Record(this.account, this.password);

  Account account;
  String password;
  int failed = 0;
  DateTime? lockedUntil;
  DownloadedFile? document;
  DownloadedFile? logo;
  Rating? rating;
  final List<StatusHistoryEntry> history = [];
}

class _ChangeRequest {
  _ChangeRequest(this.request, this.document);

  ChangeRequest request;
  final DownloadedFile? document;
}

class _ResetToken {
  _ResetToken(this.accountId, this.expiresAt);

  final String accountId;
  final DateTime expiresAt;
  bool used = false;
  bool invalidated = false;
}

const _minimalPdf = '%PDF-1.4\n'
    '1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj\n'
    '2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj\n'
    '3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 200 120]/Contents 4 0 R/Resources<</Font<</F1 5 0 R>>>>>>endobj\n'
    '4 0 obj<</Length 44>>stream\nBT /F1 14 Tf 20 60 Td (Sample licence) Tj ET\nendstream endobj\n'
    '5 0 obj<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>endobj\n'
    'trailer<</Root 1 0 R>>\n%%EOF\n';
