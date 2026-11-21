import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ne3meh/core/api/api_exception.dart';
import 'package:ne3meh/core/l10n/digits.dart';
import 'package:ne3meh/core/l10n/formatters.dart';
import 'package:ne3meh/core/router.dart';
import 'package:ne3meh/core/l10n/language.dart';
import 'package:ne3meh/features/auth/data/models.dart';
import 'package:ne3meh/features/auth/providers/auth_controller.dart';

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

  group('GR-01 routing rules', () {
    const admin = Account(id: '1', email: 'a@x', role: Role.admin, status: AccountStatus.approved, name: 'A', language: AppLanguage.en);
    const pending = Account(id: '2', email: 'p@x', role: Role.org, status: AccountStatus.pendingApproval, name: 'P', language: AppLanguage.ar, orgType: OrgType.donator);
    const rejected = Account(id: '3', email: 'r@x', role: Role.org, status: AccountStatus.rejected, name: 'R', language: AppLanguage.ar, orgType: OrgType.receiver);

    test('checking -> splash', () => expect(authRedirect(const AuthChecking(), '/home'), '/splash'));
    test('signed out -> welcome from splash, login otherwise', () {
      expect(authRedirect(const SignedOut(), '/splash'), '/welcome');
      expect(authRedirect(const SignedOut(), '/home'), '/login');
      expect(authRedirect(const SignedOut(), '/login'), isNull);
    });
    test('approved -> home; pending and rejected -> status', () {
      expect(authRedirect(const SignedIn(admin), '/login'), '/home');
      expect(authRedirect(const SignedIn(pending), '/home'), '/status');
      expect(authRedirect(const SignedIn(rejected), '/home'), '/status');
      expect(authRedirect(const SignedIn(pending), '/status'), isNull);
    });
  });

  test('account JSON from GET /me', () {
    final a = Account.fromJson({
      'id': 'x', 'email': 'e@x', 'role': 'ORG', 'status': 'APPROVED', 'category': 'SCHOOL_UNIVERSITY',
      'org_type': 'VOLUNTEER_PROVIDER', 'kind': 'INSTITUTIONAL', 'name': 'School', 'language': 'en',
    });
    expect(a.orgType, OrgType.volunteerProvider);
    expect(a.isApproved, isTrue);
    expect(a.language, AppLanguage.en);
  });
}
