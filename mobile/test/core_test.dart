import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/core/l10n/digits.dart';
import 'package:ne3meh/core/l10n/formatters.dart';
import 'package:ne3meh/core/router.dart';
import 'package:ne3meh/core/l10n/language.dart';
import 'package:ne3meh/features/auth/data/models.dart';
import 'package:ne3meh/features/auth/providers/auth_controller.dart';
import 'package:ne3meh/core/validation.dart';
import 'package:ne3meh/features/ovam/data/mock_backend.dart';

import 'helpers.dart';

void main() {
  setUpAll(initDates);

  group('BR-BIA-01 digits', () {
    test('Eastern Arabic digits are normalized to Western', () {
      expect(normalizeDigits('٠١٢٣٤٥٦٧٨٩'), '0123456789');
      expect(normalizeDigits('۰۱۲۳۴۵۶۷۸۹'), '0123456789');
      expect(normalizeDigits('الكمية ١٢٫٥ كغ'), 'الكمية 12٫5 كغ');
      expect(normalizeDigits('abc 123'), 'abc 123');
    });

    test('the input formatter keeps the cursor position', () {
      const formatter = DigitNormalizingFormatter();
      final out = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: '٤٢', selection: TextSelection.collapsed(offset: 2)),
      );
      expect(out.text, '42');
      expect(out.selection.baseOffset, 2);
    });

    test('dates use localized month names and Western digits', () {
      final date = DateTime(2026, 11, 21);
      final ar = formatLongDate(date, 'ar');
      final en = formatLongDate(date, 'en');
      expect(ar, contains('نوفمبر'));
      expect(ar, contains('21'));
      expect(ar, contains('2026'));
      expect(en, 'November 21, 2026');
      expect(formatTime(DateTime(2026, 1, 1, 9, 5)), '09:05');
      expect(formatNumber(1234567, 'ar'), isNot(matches(RegExp('[٠-٩]'))));
    });
  });

  group('GR-04 error parsing', () {
    test('code, fields and current_status are read', () {
      final e = ApiException.fromBody({
        'error': {
          'code': 'INVALID_STATUS',
          'message': 'ignored by the app',
          'current_status': 'EXPIRED',
          'fields': [
            {'field': 'name', 'code': 'TOO_LONG'},
          ],
        },
      }, statusCode: 409);
      expect(e.code, 'INVALID_STATUS');
      expect(e.currentStatus, 'EXPIRED');
      expect(e.fields.single.field, 'name');
      expect(e.statusCode, 409);
    });

    test('a body without the error shape is UNKNOWN_ERROR', () {
      expect(ApiException.fromBody('<html>', statusCode: 502).code, ApiException.unknownError);
    });

    test('session-ending codes', () {
      for (final code in ['UNAUTHENTICATED', 'SESSION_EXPIRED', 'ACCOUNT_SUSPENDED', 'ACCOUNT_DEACTIVATED']) {
        expect(ApiException(code).endsSession, isTrue, reason: code);
      }
      expect(const ApiException('ACCOUNT_NOT_APPROVED').endsSession, isFalse);
    });
  });

  group('GR-01 routing rules (FR-OVAM-04.6)', () {
    const admin = Account(id: '1', email: 'a@x', role: Role.admin, status: AccountStatus.approved, name: 'A', language: AppLanguage.en);
    const approved = Account(id: '4', email: 'd@x', role: Role.org, status: AccountStatus.approved, name: 'D', language: AppLanguage.ar, orgType: OrgType.donator);
    const pending = Account(id: '2', email: 'p@x', role: Role.org, status: AccountStatus.pending, name: 'P', language: AppLanguage.ar, orgType: OrgType.donator);
    const rejected = Account(id: '3', email: 'r@x', role: Role.org, status: AccountStatus.rejected, name: 'R', language: AppLanguage.ar, orgType: OrgType.receiver);

    test('checking -> splash', () => expect(authRedirect(const AuthChecking(), '/home'), '/splash'));
    test('signed out -> welcome, or login with the reason the session ended (G5, G6)', () {
      expect(authRedirect(const SignedOut(), '/splash'), '/welcome');
      expect(authRedirect(const SignedOut(), '/home'), '/welcome');
      expect(authRedirect(const SignedOut(reasonCode: 'ACCOUNT_SUSPENDED'), '/home'), '/login');
      for (final page in ['/login', '/register', '/welcome', '/reset', '/reset/confirm']) {
        expect(authRedirect(const SignedOut(), page), isNull, reason: page);
      }
    });
    test('administrator -> review queue (A-OVAM-18)', () {
      expect(authRedirect(const SignedIn(admin), '/login'), '/admin');
      expect(authRedirect(const SignedIn(admin), '/admin/accounts/x'), isNull);
      expect(authRedirect(const SignedIn(admin), '/home'), '/admin');
    });
    test('approved -> home; pending and rejected -> status; only rejected may edit and resubmit', () {
      expect(authRedirect(const SignedIn(approved), '/login'), '/home');
      expect(authRedirect(const SignedIn(approved), '/profile/edit'), isNull);
      expect(authRedirect(const SignedIn(pending), '/home'), '/status');
      expect(authRedirect(const SignedIn(pending), '/status/edit'), '/status');
      expect(authRedirect(const SignedIn(rejected), '/status/edit'), isNull);
      expect(authRedirect(const SignedIn(rejected), '/profile'), '/status');
    });
    test('the reset link opens S4b with its token (A-OVAM-16)', () {
      expect(resetDeepLink(Uri.parse('ne3meh://reset?token=abc')), '/reset/confirm?token=abc');
      expect(resetDeepLink(Uri.parse('/home')), isNull);
    });
  });

  test('account JSON from GET /me (contract shape)', () {
    final a = Account.fromJson({
      'id': 'x', 'email': 'e@x', 'role': 'ORG', 'status': 'APPROVED', 'category': 'UNIVERSITY',
      'org_type': 'VOLUNTEER_PROVIDER', 'kind': 'INSTITUTIONAL', 'name': 'Uni', 'preferred_language': 'EN',
      'has_document': true, 'last_decision': null,
      'pending_change_request': {'id': 'c', 'requested_name': 'New', 'requested_registration_number': null, 'created_at': '2026-11-07T10:00:00Z'},
    });
    expect(a.category, Category.university);
    expect(a.orgType, OrgType.volunteerProvider);
    expect(a.isApproved, isTrue);
    expect(a.language, AppLanguage.en);
    expect(a.pendingChangeRequest?.requestedName, 'New');
  });

  group('BR-OVAM-04 field rules', () {
    test('phone accepts "+" and 8-15 digits, Eastern Arabic digits too', () {
      expect(Validators.phone('+962791234567'), isNull);
      expect(Validators.phone('٠٧٩١٢٣٤٥٦٧'), isNull);
      expect(Validators.phone('1234567'), 'PHONE_INVALID');
      expect(Validators.phone(''), 'FIELD_REQUIRED');
    });
    test('password needs 8 characters, a letter and a digit', () {
      expect(Validators.password('Secret123'), isNull);
      expect(Validators.password('Secretabc'), 'PASSWORD_WEAK');
      expect(Validators.password('12345678'), 'PASSWORD_WEAK');
    });
    test('lengths, participants, location, reasons', () {
      expect(Validators.name('A'), 'LENGTH_INVALID');
      expect(Validators.registrationNumber('12'), 'LENGTH_INVALID');
      expect(Validators.participants('0'), 'PARTICIPANTS_INVALID');
      expect(Validators.participants('٣'), isNull);
      expect(Validators.location(null, null, required: true), 'LOCATION_REQUIRED');
      expect(Validators.location(91, 0, required: false), 'LOCATION_INVALID');
      expect(Validators.reason('   '), 'REASON_REQUIRED');
      expect(Validators.reason('x' * 501), 'LENGTH_INVALID');
    });
    test('files: type from content, 5 MB (BR-OVAM-09)', () {
      expect(FileRules.check(MockBackend.samplePdf, allowPdf: true), isNull);
      expect(FileRules.check(MockBackend.samplePdf, allowPdf: false), 'FILE_TYPE_NOT_ALLOWED');
      expect(FileRules.check(MockBackend.samplePng, allowPdf: false), isNull);
      expect(FileRules.check(List.filled(10, 0x47), allowPdf: true), 'FILE_TYPE_NOT_ALLOWED'); // "GIF…"
      expect(FileRules.check([0xFF, 0xD8, 0xFF, ...List.filled(5 * 1024 * 1024, 0)], allowPdf: true), 'FILE_TOO_LARGE');
    });
  });
}
