import '../../../core/l10n/language.dart';

/// Account model shared by auth (foundation) and OVAM (module 2.1).
/// Shapes follow docs/contracts/ovam.md ("Account object").

enum Role {
  org,
  admin;

  static Role parse(Object? v) => v == 'ADMIN' ? Role.admin : Role.org;
}

enum AccountStatus {
  pending('PENDING'),
  approved('APPROVED'),
  rejected('REJECTED'),
  suspended('SUSPENDED'),
  deactivated('DEACTIVATED');

  const AccountStatus(this.api);
  final String api;

  static AccountStatus parse(Object? v) =>
      AccountStatus.values.firstWhere((s) => s.api == v, orElse: () => AccountStatus.pending);
}

enum OrgType {
  donator('DONATOR'),
  receiver('RECEIVER'),
  volunteerProvider('VOLUNTEER_PROVIDER');

  const OrgType(this.api);
  final String api;

  static OrgType? parse(Object? v) => OrgType.values.where((t) => t.api == v).firstOrNull;
}

enum ProviderKind {
  institutional('INSTITUTIONAL'),
  independent('INDEPENDENT');

  const ProviderKind(this.api);
  final String api;

  static ProviderKind? parse(Object? v) => ProviderKind.values.where((k) => k.api == v).firstOrNull;
}

/// BR-OVAM-01: the five registration categories and what each requires.
enum Category {
  business('BUSINESS', OrgType.donator, null),
  charity('CHARITY', OrgType.receiver, null),
  school('SCHOOL', OrgType.volunteerProvider, ProviderKind.institutional),
  university('UNIVERSITY', OrgType.volunteerProvider, ProviderKind.institutional),
  independentVolunteer('INDEPENDENT_VOLUNTEER', OrgType.volunteerProvider, ProviderKind.independent);

  const Category(this.api, this.orgType, this.kind);
  final String api;
  final OrgType orgType;
  final ProviderKind? kind;

  bool get isIndependent => this == Category.independentVolunteer;

  /// Registration number + supporting document (BR-OVAM-01).
  bool get needsRegistration => !isIndependent;

  /// Map location required (BR-OVAM-01); optional for the others.
  bool get needsLocation => this == Category.business || this == Category.charity;

  /// Name / registration number change only through a change request (BR-OVAM-12).
  bool get usesChangeRequest => !isIndependent;

  static Category? parse(Object? v) => Category.values.where((c) => c.api == v).firstOrNull;
}

class LastDecision {
  const LastDecision({required this.event, this.reason, required this.at});

  final String event;
  final String? reason;
  final DateTime at;

  factory LastDecision.fromJson(Map<String, dynamic> j) => LastDecision(
    event: j['event'] as String,
    reason: j['reason'] as String?,
    at: DateTime.parse(j['at'] as String),
  );
}

class PendingChangeSummary {
  const PendingChangeSummary({
    required this.id,
    this.requestedName,
    this.requestedRegistrationNumber,
    required this.createdAt,
  });

  final String id;
  final String? requestedName;
  final String? requestedRegistrationNumber;
  final DateTime createdAt;

  factory PendingChangeSummary.fromJson(Map<String, dynamic> j) => PendingChangeSummary(
    id: j['id'] as String,
    requestedName: j['requested_name'] as String?,
    requestedRegistrationNumber: j['requested_registration_number'] as String?,
    createdAt: DateTime.parse(j['created_at'] as String),
  );
}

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
    this.registrationNumber,
    this.description,
    this.addressText,
    this.latitude,
    this.longitude,
    this.contactPersonName,
    this.phone,
    this.logoUrl,
    this.hasDocument = false,
    this.participantCount,
    this.lastDecision,
    this.pendingChangeRequest,
    this.createdAt,
  });

  final String id;
  final String email;
  final Role role;
  final AccountStatus status;
  final String name;
  final AppLanguage language;
  final Category? category;
  final OrgType? orgType;
  final ProviderKind? kind;
  final String? registrationNumber;
  final String? description;
  final String? addressText;
  final double? latitude;
  final double? longitude;
  final String? contactPersonName;
  final String? phone;
  final String? logoUrl;
  final bool hasDocument;
  final int? participantCount;
  final LastDecision? lastDecision;
  final PendingChangeSummary? pendingChangeRequest;
  final DateTime? createdAt;

  bool get isAdmin => role == Role.admin;
  bool get isApproved => status == AccountStatus.approved;
  bool get hasLocation => latitude != null && longitude != null;

  /// Pending/Rejected organizations only see the status screen (GR-01, BR-OVAM-03).
  bool get needsStatusScreen => status == AccountStatus.pending || status == AccountStatus.rejected;

  Account copyWith({
    AppLanguage? language,
    AccountStatus? status,
    String? name,
    Category? category,
    String? registrationNumber,
    String? description,
    bool clearDescription = false,
    String? addressText,
    double? latitude,
    double? longitude,
    bool clearLocation = false,
    String? contactPersonName,
    String? phone,
    String? logoUrl,
    bool? hasDocument,
    int? participantCount,
    bool clearParticipantCount = false,
    bool clearRegistration = false,
    LastDecision? lastDecision,
    bool clearLastDecision = false,
    PendingChangeSummary? pendingChangeRequest,
    bool clearPendingChange = false,
  }) {
    final cat = category ?? this.category;
    return Account(
      id: id,
      email: email,
      role: role,
      status: status ?? this.status,
      name: name ?? this.name,
      language: language ?? this.language,
      category: cat,
      orgType: cat?.orgType ?? orgType,
      kind: cat != null ? cat.kind : kind,
      registrationNumber: clearRegistration ? null : (registrationNumber ?? this.registrationNumber),
      description: clearDescription ? null : (description ?? this.description),
      addressText: addressText ?? this.addressText,
      latitude: clearLocation ? null : (latitude ?? this.latitude),
      longitude: clearLocation ? null : (longitude ?? this.longitude),
      contactPersonName: contactPersonName ?? this.contactPersonName,
      phone: phone ?? this.phone,
      logoUrl: logoUrl ?? this.logoUrl,
      hasDocument: clearRegistration ? false : (hasDocument ?? this.hasDocument),
      participantCount: clearParticipantCount ? null : (participantCount ?? this.participantCount),
      lastDecision: clearLastDecision ? null : (lastDecision ?? this.lastDecision),
      pendingChangeRequest: clearPendingChange ? null : (pendingChangeRequest ?? this.pendingChangeRequest),
      createdAt: createdAt,
    );
  }

  factory Account.fromJson(Map<String, dynamic> j) => Account(
    id: j['id'] as String,
    email: j['email'] as String,
    role: Role.parse(j['role']),
    status: AccountStatus.parse(j['status']),
    name: j['name'] as String,
    language: AppLanguage.tryParse((j['preferred_language'] ?? j['language']) as String?) ?? AppLanguage.ar,
    category: Category.parse(j['category']),
    orgType: OrgType.parse(j['org_type']),
    kind: ProviderKind.parse(j['kind']),
    registrationNumber: j['registration_number'] as String?,
    description: j['description'] as String?,
    addressText: j['address_text'] as String?,
    latitude: (j['latitude'] as num?)?.toDouble(),
    longitude: (j['longitude'] as num?)?.toDouble(),
    contactPersonName: j['contact_person_name'] as String?,
    phone: j['phone'] as String?,
    logoUrl: j['logo_url'] as String?,
    hasDocument: j['has_document'] as bool? ?? false,
    participantCount: j['participant_count'] as int?,
    lastDecision: j['last_decision'] is Map<String, dynamic>
        ? LastDecision.fromJson(j['last_decision'] as Map<String, dynamic>)
        : null,
    pendingChangeRequest: j['pending_change_request'] is Map<String, dynamic>
        ? PendingChangeSummary.fromJson(j['pending_change_request'] as Map<String, dynamic>)
        : null,
    createdAt: j['created_at'] == null ? null : DateTime.parse(j['created_at'] as String),
  );
}
