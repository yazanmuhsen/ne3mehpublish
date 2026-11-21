import '../../../core/api/api_exception.dart';
import '../../../core/l10n/language.dart';
import 'auth_repository.dart';
import 'models.dart';

/// In-memory accounts mirroring the backend seed (`python -m app.seed`), same password.
class MockAuthRepository implements AuthRepository {
  MockAuthRepository({List<MockAccount>? accounts, this.delay = Duration.zero})
    : _accounts = {for (final a in accounts ?? defaultAccounts) a.account.email: a};

  static const password = 'Ne3meh-dev-2026';

  /// A fresh copy each time, so one repository's changes never leak into another.
  static List<MockAccount> get defaultAccounts => <MockAccount>[
    MockAccount(_account('1', 'admin@ne3meh.test', 'Ne3meh Admin', Role.admin, AccountStatus.approved, null, AppLanguage.en)),
    MockAccount(_account('2', 'donator@ne3meh.test', 'مطعم الياسمين', Role.org, AccountStatus.approved, OrgType.donator, AppLanguage.ar, 'BUSINESS')),
    MockAccount(_account('3', 'receiver@ne3meh.test', 'جمعية الخير الخيرية', Role.org, AccountStatus.approved, OrgType.receiver, AppLanguage.ar, 'CHARITY')),
    MockAccount(_account('4', 'school@ne3meh.test', 'Amman Model School', Role.org, AccountStatus.approved, OrgType.volunteerProvider, AppLanguage.en, 'SCHOOL_UNIVERSITY', 'INSTITUTIONAL')),
    MockAccount(_account('5', 'volunteer@ne3meh.test', 'Helping Hands Volunteers', Role.org, AccountStatus.approved, OrgType.volunteerProvider, AppLanguage.en, 'INDEPENDENT_VOLUNTEER', 'INDEPENDENT')),
    MockAccount(_account('6', 'pending@ne3meh.test', 'سوبرماركت النور', Role.org, AccountStatus.pendingApproval, OrgType.donator, AppLanguage.ar, 'BUSINESS')),
    MockAccount(_account('7', 'rejected@ne3meh.test', 'Fresh Mart', Role.org, AccountStatus.rejected, OrgType.donator, AppLanguage.en, 'BUSINESS')),
    MockAccount(_account('8', 'suspended@ne3meh.test', 'Old Bakery', Role.org, AccountStatus.suspended, OrgType.donator, AppLanguage.en, 'BUSINESS')),
  ];

  static Account _account(String id, String email, String name, Role role, AccountStatus status, OrgType? type,
          AppLanguage language, [String? category, String? kind]) =>
      Account(id: 'mock-$id', email: email, name: name, role: role, status: status, orgType: type,
          language: language, category: category, kind: kind);

  final Map<String, MockAccount> _accounts;
  final Duration delay;
  String? _currentEmail;

  /// Lets tests change an account while "logged in" (e.g. an admin suspends it).
  void setStatus(String email, AccountStatus status) {
    final entry = _accounts[email]!;
    entry.account = entry.account.copyWith(status: status);
  }

  @override
  Future<Account> login(String email, String password) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final entry = _accounts[email.trim().toLowerCase()];
    if (entry == null || password != MockAuthRepository.password) {
      throw const ApiException('INVALID_CREDENTIALS', statusCode: 401);
    }
    _refuseIfBlocked(entry.account);
    _currentEmail = entry.account.email;
    return entry.account;
  }

  @override
  Future<Account?> restore() async => _currentEmail == null ? null : _accounts[_currentEmail]!.account;

  @override
  Future<Account> me() async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final email = _currentEmail;
    if (email == null) throw const ApiException('UNAUTHENTICATED', statusCode: 401);
    final account = _accounts[email]!.account;
    try {
      _refuseIfBlocked(account);
    } on ApiException {
      _currentEmail = null;
      rethrow;
    }
    return account;
  }

  @override
  Future<void> logout() async => _currentEmail = null;

  @override
  Future<void> forget() async => _currentEmail = null;

  @override
  Future<Account> setLanguage(AppLanguage language) async {
    final entry = _accounts[_currentEmail]!;
    entry.account = entry.account.copyWith(language: language);
    return entry.account;
  }

  static void _refuseIfBlocked(Account account) {
    switch (account.status) {
      case AccountStatus.suspended:
        throw const ApiException('ACCOUNT_SUSPENDED', statusCode: 403);
      case AccountStatus.deactivated:
        throw const ApiException('ACCOUNT_DEACTIVATED', statusCode: 403);
      default:
        return;
    }
  }
}

class MockAccount {
  MockAccount(this.account);

  Account account;
}
