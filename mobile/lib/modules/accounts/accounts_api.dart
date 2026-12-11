import '../../core/backend.dart';

/// Module 2.1 Organization Verification and Account Management (OVAM)
/// and 2.12 Bilingual Interface (language).
enum LoginResult { success, invalidCredentials, locked, notApproved, suspended }

class AccountsApi {
  /// POST /auth/login · FR-OVAM-04
  static Future<LoginResult> login(String email, String password) => Backend.request(
        'POST', '/auth/login',
        body: {'email': email},
        sample: LoginResult.invalidCredentials,
      );

  /// POST /auth/logout · FR-OVAM-04
  static Future<void> logout() => Backend.request<void>('POST', '/auth/logout', sample: null);

  /// POST /auth/password-reset/request · FR-OVAM-04
  static Future<void> requestPasswordReset(String email) =>
      Backend.request<void>('POST', '/auth/password-reset/request', body: {'email': email}, sample: null);

  /// POST /auth/register · FR-OVAM-01
  static Future<void> register(Map<String, Object?> form) =>
      Backend.request<void>('POST', '/auth/register', body: form, sample: null);

  /// PUT /me/document · FR-OVAM-01 (registration document, PDF/JPG/PNG ≤ 5 MB)
  static Future<void> uploadDocument() => Backend.request<void>('PUT', '/me/document', sample: null);

  /// POST /me/resubmit · FR-OVAM-02 (rejected account sends again)
  static Future<void> resubmit() => Backend.request<void>('POST', '/me/resubmit', sample: null);

  /// PATCH /me · FR-OVAM-05 (description, address, pin, phone, contact person)
  static Future<void> updateProfile(Map<String, Object?> changes) =>
      Backend.request<void>('PATCH', '/me', body: changes, sample: null);

  /// PUT /me/logo · FR-OVAM-05
  static Future<void> uploadLogo() => Backend.request<void>('PUT', '/me/logo', sample: null);

  /// POST /me/change-requests · FR-OVAM-05 (name / registration number)
  static Future<void> createChangeRequest(Map<String, Object?> form) =>
      Backend.request<void>('POST', '/me/change-requests', body: form, sample: null);

  /// DELETE /me/change-requests/current · FR-OVAM-05
  static Future<void> cancelChangeRequest() =>
      Backend.request<void>('DELETE', '/me/change-requests/current', sample: null);

  /// PUT /me/language · FR-BIA-03
  static Future<void> setLanguage(String code) =>
      Backend.request<void>('PUT', '/me/language', body: {'language': code}, sample: null);
}
