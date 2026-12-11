import 'package:flutter/material.dart';

import '../../core/backend.dart';
import '../../core/pickers.dart';
import '../../core/theme.dart';

/// Module 2.1 Organization Verification and Account Management (OVAM)
/// and 2.12 Bilingual Interface (language).
enum LoginResult { success, invalidCredentials, locked, notApproved, suspended, failed }

const categoryCodes = ['BUSINESS', 'CHARITY', 'SCHOOL', 'INDEPENDENT_VOLUNTEER'];

class AccountsApi {
  /// The last error of [login] or [register] (live mode), for the message.
  static ApiError? lastError;

  /// POST /auth/login · FR-OVAM-04
  static Future<LoginResult> login(String email, String password) async {
    if (!Backend.live) {
      return Backend.request('POST', '/auth/login', body: {'email': email}, sample: LoginResult.invalidCredentials);
    }
    try {
      final r = await Backend.call('POST', '/auth/login', body: {'email': email.trim(), 'password': password}) as Map;
      await _signedIn(r);
      return LoginResult.success;
    } on ApiError catch (e) {
      lastError = e;
      return switch (e.code) {
        'INVALID_CREDENTIALS' || 'VALIDATION_ERROR' => LoginResult.invalidCredentials,
        'ACCOUNT_LOCKED' => LoginResult.locked,
        'ACCOUNT_SUSPENDED' || 'ACCOUNT_DEACTIVATED' => LoginResult.suspended,
        _ => LoginResult.failed,
      };
    }
  }

  static Future<void> _signedIn(Map r) async {
    final token = (r['session'] as Map?)?['token'] ?? r['token'];
    await Backend.setSession('$token', (r['account'] as Map).cast<String, dynamic>());
    // The saved language is applied at log in (FR-BIA-03).
    final lang = '${Backend.me?['preferred_language'] ?? Backend.me?['language'] ?? ''}'.toLowerCase();
    if (lang == 'ar' || lang == 'en') appLocale.value = Locale(lang);
  }

  /// POST /auth/logout · FR-OVAM-04
  static Future<void> logout() async {
    if (!Backend.live) return Backend.request<void>('POST', '/auth/logout', sample: null);
    try {
      await Backend.call('POST', '/auth/logout');
    } on ApiError {/* the session is gone either way */}
    await Backend.setSession(null, null);
  }

  /// POST /auth/password-reset/request · FR-OVAM-04
  static Future<void> requestPasswordReset(String email) =>
      Backend.request<void>('POST', '/auth/password-reset/request', body: {'email': email.trim()}, sample: null);

  /// The token inside a reset link (`ne3meh://reset?token=…`), or the text itself
  /// when only the code was pasted.
  static String resetToken(String linkOrCode) {
    final t = linkOrCode.trim();
    final m = RegExp(r'[?&]token=([^&\s#]+)').firstMatch(t);
    return m == null ? t : Uri.decodeQueryComponent(m.group(1)!);
  }

  /// POST /auth/password-reset/confirm · FR-OVAM-04 (single-use link, valid 1 hour)
  static Future<void> confirmPasswordReset(String linkOrCode, String newPassword) =>
      Backend.request<void>('POST', '/auth/password-reset/confirm',
          body: {'token': resetToken(linkOrCode), 'new_password': newPassword}, sample: null);

  /// POST /auth/register · FR-OVAM-01 (multipart, with the registration document)
  static Future<void> register(Map<String, Object?> form, {Picked? document}) async {
    if (!Backend.live) return Backend.request<void>('POST', '/auth/register', body: form, sample: null);
    final r = await Backend.upload('POST', '/auth/register',
        fields: {
          for (final e in form.entries)
            if (e.value != null) e.key: '${e.value}',
        },
        fileField: document == null ? null : 'document',
        bytes: document?.bytes,
        filename: document?.name) as Map;
    await _signedIn(r);
  }

  /// PUT /me/document · FR-OVAM-01 (registration document, PDF/JPG/PNG ≤ 5 MB)
  static Future<void> uploadDocument([Picked? file]) async {
    if (!Backend.live || file == null) return Backend.request<void>('PUT', '/me/document', sample: null);
    await Backend.upload('PUT', '/me/document', fileField: 'file', bytes: file.bytes, filename: file.name);
  }

  /// POST /me/resubmit · FR-OVAM-02 (rejected account sends again)
  static Future<void> resubmit() async {
    await Backend.request<void>('POST', '/me/resubmit', sample: null);
    if (Backend.live) await Backend.refreshMe();
  }

  /// PATCH /me · FR-OVAM-05 (description, address, pin, phone, contact person)
  static Future<void> updateProfile(Map<String, Object?> changes) async {
    await Backend.request<void>('PATCH', '/me', body: changes, sample: null);
    if (Backend.live) await Backend.refreshMe();
  }

  /// PUT /me/logo · FR-OVAM-05
  static Future<void> uploadLogo([Picked? file]) async {
    if (!Backend.live || file == null) return Backend.request<void>('PUT', '/me/logo', sample: null);
    await Backend.upload('PUT', '/me/logo', fileField: 'file', bytes: file.bytes, filename: file.name);
    await Backend.refreshMe();
  }

  /// POST /me/change-requests · FR-OVAM-05 (name / registration number; multipart)
  static Future<void> createChangeRequest(Map<String, Object?> form, {Picked? document}) async {
    if (!Backend.live) return Backend.request<void>('POST', '/me/change-requests', body: form, sample: null);
    await Backend.upload('POST', '/me/change-requests',
        fields: {
          for (final e in form.entries)
            if (e.value != null && '${e.value}'.trim().isNotEmpty) e.key: '${e.value}'.trim(),
        },
        fileField: document == null ? null : 'document',
        bytes: document?.bytes,
        filename: document?.name);
    await Backend.refreshMe();
  }

  /// DELETE /me/change-requests/current · FR-OVAM-05
  static Future<void> cancelChangeRequest() async {
    await Backend.request<void>('DELETE', '/me/change-requests/current', sample: null);
    if (Backend.live) await Backend.refreshMe();
  }

  /// PUT /me/language · FR-BIA-03
  static Future<void> setLanguage(String code) async {
    if (Backend.live && Backend.token == null) return;
    try {
      await Backend.request<void>('PUT', '/me/language', body: {'preferred_language': code.toUpperCase()}, sample: null);
    } on ApiError {/* the app language already changed; it is saved next time */}
  }

  /// GET /organizations/{id} · FR-OVAM-05 (public profile: tags, rating)
  static Future<Map<String, dynamic>> organization(String id) async =>
      ((await Backend.call('GET', '/organizations/$id')) as Map)['organization'] as Map<String, dynamic>;
}

/// BR-OVAM-04: at least 8 characters with a letter and a digit, in any alphabet (the server's rule).
bool passwordMeetsRule(String pw) =>
    pw.length >= 8 && RegExp(r'\p{L}', unicode: true).hasMatch(pw) && RegExp(r'\p{Nd}', unicode: true).hasMatch(pw);
