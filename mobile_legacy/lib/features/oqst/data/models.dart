import '../../aidm/data/models.dart' show OrgRef;
import '../../ovam/data/models.dart' show TagRef;

/// Module 2.15 (docs/contracts/oqst.md).
enum TagMode {
  automatic('AUTOMATIC'),
  recommended('RECOMMENDED'),
  derived('DERIVED');

  const TagMode(this.api);
  final String api;

  static TagMode parse(Object? v) => values.firstWhere((x) => x.api == v, orElse: () => automatic);
}

class TagDefinition {
  const TagDefinition({
    required this.ref,
    required this.appliesTo,
    required this.descriptionEn,
    required this.descriptionAr,
    required this.mode,
    required this.criteria,
    required this.version,
  });

  final TagRef ref;
  final List<String> appliesTo;
  final String descriptionEn;
  final String descriptionAr;
  final TagMode mode;
  final Map<String, num> criteria;
  final int version;

  String get code => ref.code;

  factory TagDefinition.fromJson(Map<String, dynamic> j) => TagDefinition(
    ref: TagRef.fromJson(j),
    appliesTo: [for (final t in j['applies_to'] as List? ?? const []) '$t'],
    descriptionEn: j['description_en'] as String? ?? '',
    descriptionAr: j['description_ar'] as String? ?? '',
    mode: TagMode.parse(j['mode']),
    criteria: {for (final e in (j['criteria'] as Map? ?? const {}).entries) '${e.key}': e.value as num},
    version: j['version'] as int? ?? 1,
  );
}

class TagRecommendation {
  const TagRecommendation({
    required this.id,
    required this.tag,
    required this.organization,
    required this.add,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final TagRef tag;
  final OrgRef organization;
  final bool add; // ADD or REMOVE
  final String status; // PENDING | APPROVED | DISMISSED | SUPERSEDED
  final DateTime createdAt;

  factory TagRecommendation.fromJson(Map<String, dynamic> j) => TagRecommendation(
    id: j['id'] as String,
    tag: TagRef.fromJson(j['tag']),
    organization: OrgRef.fromJson(j['organization'] as Map<String, dynamic>),
    add: j['action'] == 'ADD',
    status: j['status'] as String,
    createdAt: DateTime.parse(j['created_at'] as String),
  );
}
