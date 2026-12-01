import '../../aidm/data/models.dart' show OrgRef;
import '../../dcm/data/models.dart' show OfferCategory, OfferUnit, formatApiDate;
import '../../ovam/data/models.dart' show PublicOrganization;

/// Module 2.14 (docs/contracts/ora.md).
enum RankingPeriod {
  month('MONTH'),
  quarter('QUARTER'),
  year('YEAR'),
  custom('CUSTOM');

  const RankingPeriod(this.api);
  final String api;
}

enum PlacementLabel {
  featured('FEATURED'),
  sponsored('SPONSORED');

  const PlacementLabel(this.api);
  final String api;

  static PlacementLabel parse(Object? v) => values.firstWhere((x) => x.api == v, orElse: () => featured);
}

class UnitTotal {
  const UnitTotal({required this.unit, required this.category, required this.quantity});

  final OfferUnit unit;
  final OfferCategory? category;
  final double quantity;

  factory UnitTotal.fromJson(Map<String, dynamic> j) => UnitTotal(
    unit: OfferUnit.parse(j['unit']),
    category: j['category'] == null ? null : OfferCategory.parse(j['category']),
    quantity: (j['quantity'] as num).toDouble(),
  );
}

class RankingEntry {
  const RankingEntry({
    required this.rank,
    required this.organization,
    required this.score,
    required this.completed,
    required this.estimatedKg,
    required this.consistency,
    required this.averageRating,
    required this.totals,
    required this.distinctCharities,
  });

  final int rank;
  final PublicOrganization organization;
  final double score;
  final int completed;
  final double estimatedKg;
  final double consistency; // 0–1
  final double? averageRating;
  final List<UnitTotal> totals;
  final int distinctCharities;

  factory RankingEntry.fromJson(Map<String, dynamic> j) => RankingEntry(
    rank: j['rank'] as int,
    organization: PublicOrganization.fromJson(j['organization'] as Map<String, dynamic>),
    score: (j['score'] as num).toDouble(),
    completed: j['completed_donations'] as int,
    estimatedKg: (j['estimated_kg'] as num? ?? 0).toDouble(),
    consistency: (j['consistency'] as num? ?? 0).toDouble(),
    averageRating: (j['average_rating'] as num?)?.toDouble(),
    totals: [for (final t in j['totals_per_unit'] as List? ?? const []) UnitTotal.fromJson(t as Map<String, dynamic>)],
    distinctCharities: j['distinct_charities'] as int? ?? 0,
  );
}

class TopContributors {
  const TopContributors({required this.from, required this.to, required this.entries});

  final DateTime from;
  final DateTime to;
  final List<RankingEntry> entries;

  factory TopContributors.fromJson(Map<String, dynamic> j) => TopContributors(
    from: DateTime.parse(j['from'] as String),
    to: DateTime.parse(j['to'] as String),
    entries: [for (final e in j['entries'] as List) RankingEntry.fromJson(e as Map<String, dynamic>)],
  );
}

class Placement {
  const Placement({
    required this.id,
    required this.organization,
    required this.label,
    required this.startDate,
    required this.endDate,
    required this.activeToday,
    required this.version,
  });

  final String id;
  final OrgRef organization;
  final PlacementLabel label;
  final DateTime startDate;
  final DateTime endDate;
  final bool activeToday;
  final int version;

  factory Placement.fromJson(Map<String, dynamic> j) => Placement(
    id: j['id'] as String,
    organization: OrgRef.fromJson(j['organization'] as Map<String, dynamic>),
    label: PlacementLabel.parse(j['label']),
    startDate: DateTime.parse(j['start_date'] as String),
    endDate: DateTime.parse(j['end_date'] as String),
    activeToday: j['active_today'] as bool? ?? false,
    version: j['version'] as int? ?? 1,
  );
}

class PlacementInput {
  const PlacementInput({this.organizationId, required this.label, required this.startDate, required this.endDate, this.expectedVersion});

  final String? organizationId;
  final PlacementLabel label;
  final DateTime startDate;
  final DateTime endDate;
  final int? expectedVersion;

  Map<String, Object?> toJson() => {
    if (organizationId != null) 'organization_id': organizationId,
    'label': label.api,
    'start_date': formatApiDate(startDate),
    'end_date': formatApiDate(endDate),
    if (expectedVersion != null) 'expected_version': expectedVersion,
  };
}
