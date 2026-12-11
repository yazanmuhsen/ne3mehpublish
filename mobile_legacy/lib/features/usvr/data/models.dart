import '../../auth/data/models.dart' show ProviderKind;
import '../../dcm/data/models.dart' show formatApiDate;
import '../../ovam/data/models.dart' show PublicOrganization;

/// Module 2.16 (docs/contracts/usvr.md).
enum OpportunityStatus {
  open('OPEN'),
  filled('FILLED'),
  completed('COMPLETED'),
  cancelled('CANCELLED');

  const OpportunityStatus(this.api);
  final String api;

  static OpportunityStatus parse(Object? v) => values.firstWhere((x) => x.api == v, orElse: () => open);
  bool get isActive => this == open || this == filled;
}

enum ApplicationStatus {
  pending('PENDING'),
  accepted('ACCEPTED'),
  rejected('REJECTED'),
  withdrawn('WITHDRAWN'),
  cancelled('CANCELLED'),
  closed('CLOSED');

  const ApplicationStatus(this.api);
  final String api;

  static ApplicationStatus parse(Object? v) => values.firstWhere((x) => x.api == v, orElse: () => pending);
}

class Opportunity {
  const Opportunity({
    required this.id,
    required this.charity,
    required this.status,
    required this.version,
    required this.acceptedParticipants,
    required this.title,
    required this.activity,
    required this.responsibilities,
    required this.volunteersNeeded,
    required this.addressText,
    required this.latitude,
    required this.longitude,
    required this.date,
    required this.startTime,
    required this.endTime,
    this.requiredSkills,
    this.minimumAge,
    this.approxKm,
    this.myApplicationId,
    this.cancelReason,
  });

  final String id;
  final PublicOrganization charity;
  final OpportunityStatus status;
  final int version;
  final int acceptedParticipants;
  final String title;
  final String activity;
  final String responsibilities;
  final int volunteersNeeded;
  final String addressText;
  final double latitude;
  final double longitude;
  final DateTime date;
  final String startTime;
  final String endTime;
  final String? requiredSkills;
  final int? minimumAge;
  final int? approxKm;
  final String? myApplicationId;
  final String? cancelReason;

  /// Asia/Amman wall time of the start / end (the app compares them with the Amman clock).
  DateTime get start => _at(startTime);
  DateTime get end => _at(endTime);
  DateTime _at(String hhmm) => DateTime(date.year, date.month, date.day, int.parse(hhmm.substring(0, 2)), int.parse(hhmm.substring(3, 5)));

  factory Opportunity.fromJson(Map<String, dynamic> j) => Opportunity(
    id: j['id'] as String,
    charity: PublicOrganization.fromJson(j['charity'] as Map<String, dynamic>),
    status: OpportunityStatus.parse(j['status']),
    version: j['version'] as int,
    acceptedParticipants: j['accepted_participants'] as int? ?? 0,
    title: j['title'] as String,
    activity: j['activity_description'] as String? ?? '',
    responsibilities: j['responsibilities'] as String? ?? '',
    volunteersNeeded: j['volunteers_needed'] as int,
    addressText: j['address_text'] as String? ?? '',
    latitude: (j['latitude'] as num? ?? 0).toDouble(),
    longitude: (j['longitude'] as num? ?? 0).toDouble(),
    date: DateTime.parse(j['date'] as String),
    startTime: j['start_time'] as String,
    endTime: j['end_time'] as String,
    requiredSkills: j['required_skills'] as String?,
    minimumAge: j['minimum_age'] as int?,
    approxKm: j['approx_distance_km'] as int?,
    myApplicationId: j['my_application_id'] as String?,
    cancelReason: j['cancel_reason'] as String?,
  );
}

class OpportunityInput {
  const OpportunityInput({
    required this.title,
    required this.activity,
    required this.responsibilities,
    required this.volunteersNeeded,
    required this.addressText,
    required this.latitude,
    required this.longitude,
    required this.date,
    required this.startTime,
    required this.endTime,
    this.requiredSkills,
    this.minimumAge,
  });

  final String title;
  final String activity;
  final String responsibilities;
  final int? volunteersNeeded;
  final String addressText;
  final double? latitude;
  final double? longitude;
  final DateTime date;
  final String startTime;
  final String endTime;
  final String? requiredSkills;
  final int? minimumAge;

  Map<String, Object?> toJson() => {
    'title': title.trim(),
    'activity_description': activity.trim(),
    'responsibilities': responsibilities.trim(),
    'volunteers_needed': volunteersNeeded,
    'address_text': addressText.trim(),
    'latitude': latitude,
    'longitude': longitude,
    'date': formatApiDate(date),
    'start_time': startTime,
    'end_time': endTime,
    'required_skills': (requiredSkills ?? '').trim().isEmpty ? null : requiredSkills!.trim(),
    'minimum_age': minimumAge,
  };
}

class Contact {
  const Contact({required this.name, required this.phone});

  final String name;
  final String phone;
}

class Application {
  const Application({
    required this.id,
    required this.opportunityId,
    required this.opportunityTitle,
    required this.providerId,
    required this.providerName,
    required this.providerKind,
    required this.participantCount,
    required this.status,
    required this.createdAt,
    this.note,
    this.decisionReason,
    this.attendedCount,
    this.contact,
  });

  final String id;
  final String opportunityId;
  final String? opportunityTitle;
  final String providerId;
  final String providerName;
  final ProviderKind? providerKind;
  final int participantCount;
  final ApplicationStatus status;
  final DateTime createdAt;
  final String? note;
  final String? decisionReason;
  final int? attendedCount;
  final Contact? contact; // only after acceptance (FR-USVR-07/12)

  factory Application.fromJson(Map<String, dynamic> j) {
    final p = j['provider'] as Map<String, dynamic>;
    final c = j['counterpart_contact'];
    return Application(
      id: j['id'] as String,
      opportunityId: j['opportunity_id'] as String,
      opportunityTitle: j['opportunity_title'] as String?,
      providerId: p['id'] as String,
      providerName: p['name'] as String,
      providerKind: ProviderKind.parse(p['kind']),
      participantCount: j['participant_count'] as int,
      status: ApplicationStatus.parse(j['status']),
      createdAt: DateTime.parse(j['created_at'] as String),
      note: j['note'] as String?,
      decisionReason: j['decision_reason'] as String?,
      attendedCount: j['attended_count'] as int?,
      contact: c is Map ? Contact(name: c['name'] as String, phone: c['phone'] as String) : null,
    );
  }
}

class ApplicationInput {
  const ApplicationInput({required this.participantCount, required this.contactName, required this.contactPhone, required this.declaration, this.note});

  final int? participantCount;
  final String contactName;
  final String contactPhone;
  final bool declaration;
  final String? note;

  Map<String, Object?> toJson(String clientRequestId) => {
    'client_request_id': clientRequestId,
    'participant_count': participantCount,
    'note': (note ?? '').trim().isEmpty ? null : note!.trim(),
    'contact_name': contactName.trim(),
    'contact_phone': contactPhone.trim(),
    'declaration_accepted': declaration,
  };
}

class BrowseFilters {
  const BrowseFilters({this.q, this.from, this.to, this.maxKm});

  final String? q;
  final DateTime? from;
  final DateTime? to;
  final int? maxKm;

  Map<String, Object?> toQuery() => {
    'q': (q ?? '').trim().isEmpty ? null : q!.trim(),
    'from': from == null ? null : formatApiDate(from!),
    'to': to == null ? null : formatApiDate(to!),
    'max_distance_km': maxKm,
  };
}
