import '../../../core/l10n/language.dart';

enum Role { org, admin }

enum AccountStatus { pendingApproval, approved, rejected, suspended, deactivated }

enum OrgType { donator, receiver, volunteerProvider }

/// What `GET /me` and login return: enough to route by role and status (GR-01).
class Account {
  const Account({
    required this.id,
    required this.email,
    required this.role,
    required this.status,
    required this.name,
    required this.language,
    this.category,
    this.orgType,
    this.kind,
  });

  final String id;
  final String email;
  final Role role;
  final AccountStatus status;
  final String? category;
  final OrgType? orgType;
  final String? kind;
  final String name;
  final AppLanguage language;

  bool get isAdmin => role == Role.admin;
  bool get isApproved => status == AccountStatus.approved;

  /// Pending/Rejected organizations only see the status screen (GR-01).
  bool get needsStatusScreen =>
      status == AccountStatus.pendingApproval || status == AccountStatus.rejected;

  Account copyWith({AppLanguage? language, AccountStatus? status}) => Account(
    id: id,
    email: email,
    role: role,
    status: status ?? this.status,
    name: name,
    language: language ?? this.language,
    category: category,
    orgType: orgType,
    kind: kind,
  );

  factory Account.fromJson(Map<String, dynamic> json) => Account(
    id: json['id'] as String,
    email: json['email'] as String,
    role: switch (json['role']) {
      'ADMIN' => Role.admin,
      _ => Role.org,
    },
    status: switch (json['status']) {
      'APPROVED' => AccountStatus.approved,
      'REJECTED' => AccountStatus.rejected,
      'SUSPENDED' => AccountStatus.suspended,
      'DEACTIVATED' => AccountStatus.deactivated,
      _ => AccountStatus.pendingApproval,
    },
    category: json['category'] as String?,
    orgType: switch (json['org_type']) {
      'DONATOR' => OrgType.donator,
      'RECEIVER' => OrgType.receiver,
      'VOLUNTEER_PROVIDER' => OrgType.volunteerProvider,
      _ => null,
    },
    kind: json['kind'] as String?,
    name: json['name'] as String,
    language: AppLanguage.tryParse(json['language'] as String?) ?? AppLanguage.ar,
  );
}
