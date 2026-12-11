import 'dart:typed_data';

import '../../../core/l10n/language.dart';
import '../../auth/data/models.dart';

/// A file chosen by the user (document or logo), held in memory until upload.
class PickedFile {
  const PickedFile({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;

  int get size => bytes.length;
}

/// A file downloaded for viewing (document viewer, S9/S11).
class DownloadedFile {
  const DownloadedFile({required this.bytes, required this.contentType});

  final Uint8List bytes;
  final String contentType;

  bool get isPdf => contentType == 'application/pdf';
}

/// Endpoint 1 input (module §3). Fields that don't apply to the category are not sent.
class RegistrationInput {
  const RegistrationInput({
    required this.category,
    required this.name,
    required this.addressText,
    required this.contactPersonName,
    required this.email,
    required this.phone,
    required this.password,
    required this.language,
    this.registrationNumber,
    this.latitude,
    this.longitude,
    this.participantCount,
    this.document,
  });

  final Category category;
  final String name;
  final String addressText;
  final String contactPersonName;
  final String email;
  final String phone;
  final String password;
  final AppLanguage language;
  final String? registrationNumber;
  final double? latitude;
  final double? longitude;
  final int? participantCount;
  final PickedFile? document;
}

/// Endpoint 7 partial update. Only keys present are sent; a null value clears the field.
class ProfilePatch {
  ProfilePatch([Map<String, Object?>? fields]) : fields = {...?fields};

  final Map<String, Object?> fields;

  bool get isEmpty => fields.isEmpty;
}

enum ChangeRequestStatus {
  pending('PENDING'),
  approved('APPROVED'),
  rejected('REJECTED'),
  cancelled('CANCELLED');

  const ChangeRequestStatus(this.api);
  final String api;

  static ChangeRequestStatus parse(Object? v) =>
      ChangeRequestStatus.values.firstWhere((s) => s.api == v, orElse: () => ChangeRequestStatus.pending);
}

class ChangeRequest {
  const ChangeRequest({
    required this.id,
    required this.status,
    required this.accountId,
    required this.createdAt,
    this.accountName,
    this.currentName,
    this.requestedName,
    this.currentRegistrationNumber,
    this.requestedRegistrationNumber,
    this.documentAvailable = false,
    this.decidedAt,
    this.decidedByType,
    this.reason,
  });

  final String id;
  final ChangeRequestStatus status;
  final String accountId;
  final String? accountName;
  final String? currentName;
  final String? requestedName;
  final String? currentRegistrationNumber;
  final String? requestedRegistrationNumber;
  final bool documentAvailable;
  final DateTime createdAt;
  final DateTime? decidedAt;
  final String? decidedByType;
  final String? reason;

  factory ChangeRequest.fromJson(Map<String, dynamic> j) => ChangeRequest(
    id: j['id'] as String,
    status: ChangeRequestStatus.parse(j['status']),
    accountId: j['account_id'] as String,
    accountName: j['account_name'] as String?,
    currentName: j['current_name'] as String?,
    requestedName: j['requested_name'] as String?,
    currentRegistrationNumber: j['current_registration_number'] as String?,
    requestedRegistrationNumber: j['requested_registration_number'] as String?,
    documentAvailable: j['document_available'] as bool? ?? false,
    createdAt: DateTime.parse(j['created_at'] as String),
    decidedAt: j['decided_at'] == null ? null : DateTime.parse(j['decided_at'] as String),
    decidedByType: j['decided_by_type'] as String?,
    reason: j['reason'] as String?,
  );
}

class Rating {
  const Rating({required this.average, required this.count});

  final double average;
  final int count;
}

/// A tag as shown on an organization (module 2.15 TagRef): name and icon, by group (FR-OQST-04/07).
class TagRef {
  const TagRef({required this.code, this.group = 'QUALITY', this.nameEn = '', this.nameAr = '', this.icon = 'label'});

  final String code;
  final String group; // QUALITY | CONTRIBUTION
  final String nameEn;
  final String nameAr;
  final String icon;

  bool get isContribution => group == 'CONTRIBUTION';
  String name(String languageCode) => (languageCode == 'ar' ? nameAr : nameEn).isNotEmpty ? (languageCode == 'ar' ? nameAr : nameEn) : code;

  factory TagRef.fromJson(Object? j) => j is Map
      ? TagRef(code: j['code'] as String, group: j['group'] as String? ?? 'QUALITY', nameEn: j['name_en'] as String? ?? '',
          nameAr: j['name_ar'] as String? ?? '', icon: j['icon'] as String? ?? 'label')
      : TagRef(code: '$j');
}

/// Public profile (BR-OVAM-06): never contact data, address, pin or registration number.
class PublicOrganization {
  const PublicOrganization({
    required this.id,
    required this.name,
    required this.orgType,
    this.kind,
    this.description,
    this.logoUrl,
    this.tags = const [],
    this.rating,
  });

  final String id;
  final String name;
  final OrgType orgType;
  final ProviderKind? kind;
  final String? description;
  final String? logoUrl;
  final List<TagRef> tags;
  final Rating? rating; // null = "No ratings yet"

  factory PublicOrganization.fromJson(Map<String, dynamic> j) {
    final r = j['rating'];
    return PublicOrganization(
      id: j['id'] as String,
      name: j['name'] as String,
      orgType: OrgType.parse(j['org_type']) ?? OrgType.donator,
      kind: ProviderKind.parse(j['kind']),
      description: j['description'] as String?,
      logoUrl: j['logo_url'] as String?,
      tags: [for (final t in (j['tags'] as List? ?? const [])) TagRef.fromJson(t)],
      rating: r is Map ? Rating(average: (r['average'] as num).toDouble(), count: r['count'] as int) : null,
    );
  }
}

class AdminAccountItem {
  const AdminAccountItem({
    required this.id,
    required this.name,
    required this.category,
    required this.status,
    required this.submittedAt,
  });

  final String id;
  final String name;
  final Category? category;
  final AccountStatus status;
  final DateTime submittedAt;

  factory AdminAccountItem.fromJson(Map<String, dynamic> j) => AdminAccountItem(
    id: j['id'] as String,
    name: j['name'] as String,
    category: Category.parse(j['category']),
    status: AccountStatus.parse(j['status']),
    submittedAt: DateTime.parse(j['submitted_at'] as String),
  );
}

class StatusHistoryEntry {
  const StatusHistoryEntry({
    required this.event,
    required this.toStatus,
    required this.actorType,
    required this.actorName,
    required this.at,
    this.fromStatus,
    this.reason,
  });

  final String event;
  final String? fromStatus;
  final String toStatus;
  final String actorType;
  final String actorName;
  final String? reason;
  final DateTime at;

  factory StatusHistoryEntry.fromJson(Map<String, dynamic> j) => StatusHistoryEntry(
    event: j['event'] as String,
    fromStatus: j['from_status'] as String?,
    toStatus: j['to_status'] as String,
    actorType: j['actor_type'] as String,
    actorName: j['actor_name'] as String,
    reason: j['reason'] as String?,
    at: DateTime.parse(j['at'] as String),
  );
}

class AdminAccountDetail {
  const AdminAccountDetail({required this.account, required this.history, required this.documentAvailable, this.activeTags = const []});

  final Account account;
  final List<StatusHistoryEntry> history; // newest first
  final bool documentAvailable;
  final List<TagRef> activeTags; // module 2.15
}

class PageResult<T> {
  const PageResult({required this.items, required this.page, required this.total, this.pageSize = 20});

  final List<T> items;
  final int page;
  final int total;
  final int pageSize;

  bool get hasMore => page * pageSize < total;
}

/// Admin status actions (endpoints 15–19).
enum AdminAction { approve, reject, suspend, deactivate, reactivate }
