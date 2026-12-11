/// Module 2.10 models (docs/contracts/itr.md). Figures travel as decimal strings.
library;

import '../../dcm/data/models.dart' show OfferCategory, OfferUnit, formatApiDate, parseDate;

class VerifiedTotal {
  const VerifiedTotal({required this.unit, required this.quantity, this.category});

  final OfferUnit unit;
  final OfferCategory? category;
  final String quantity;

  factory VerifiedTotal.fromJson(Map<String, dynamic> j) => VerifiedTotal(
    unit: OfferUnit.parse(j['unit']),
    category: j['category'] == null ? null : OfferCategory.parse(j['category']),
    quantity: '${j['quantity']}',
  );
}

class FactorRef {
  const FactorRef({required this.kind, required this.value, required this.unit, required this.source, required this.effectiveDate});

  final String kind;
  final String value;
  final String unit;
  final String source;
  final DateTime effectiveDate;

  factory FactorRef.fromJson(Map<String, dynamic> j) => FactorRef(
    kind: j['kind'] as String, value: '${j['value']}', unit: j['unit'] as String, source: j['source'] as String,
    effectiveDate: parseDate(j['effective_date'] as String),
  );
}

/// D-15: an Estimated figure with its formula and the factors used.
class EstimatedFigure {
  const EstimatedFigure({required this.metric, required this.value, required this.unit, required this.formula, required this.factors, this.category});

  final String metric; // MEALS / FOOD_WASTE_AVOIDED / CO2_AVOIDED / ESTIMATED_KG
  final OfferCategory? category;
  final String value;
  final String unit;
  final String formula;
  final List<FactorRef> factors;

  factory EstimatedFigure.fromJson(Map<String, dynamic> j) => EstimatedFigure(
    metric: j['metric'] as String,
    category: j['category'] == null ? null : OfferCategory.parse(j['category']),
    value: '${j['value']}',
    unit: j['unit'] as String,
    formula: j['formula'] as String,
    factors: [for (final f in j['factors'] as List) FactorRef.fromJson(f as Map<String, dynamic>)],
  );
}

/// FR-ITR-02: an organization's figures for a period.
class ImpactSummary {
  const ImpactSummary({required this.confirmed, required this.completed, required this.cancelled, required this.verified, required this.estimates});

  final int confirmed;
  final int completed;
  final int cancelled;
  final List<VerifiedTotal> verified;
  final List<EstimatedFigure> estimates;

  factory ImpactSummary.fromJson(Map<String, dynamic> j) => ImpactSummary(
    confirmed: j['donations_confirmed'] as int,
    completed: j['donations_completed'] as int,
    cancelled: j['donations_cancelled'] as int? ?? 0,
    verified: [for (final v in j['verified_totals'] as List) VerifiedTotal.fromJson(v as Map<String, dynamic>)],
    estimates: [for (final e in j['estimates'] as List) EstimatedFigure.fromJson(e as Map<String, dynamic>)],
  );
}

class AccountCount {
  const AccountCount({required this.orgType, required this.status, required this.count});

  final String orgType;
  final String status;
  final int count;
}

/// FR-ITR-03: the administrators' overview.
class PlatformOverview {
  const PlatformOverview({
    required this.accounts,
    required this.availableOffers,
    required this.activeRequests,
    required this.confirmed,
    required this.completed,
    required this.verified,
    required this.estimates,
    this.completionRate,
  });

  final List<AccountCount> accounts;
  final int availableOffers;
  final int activeRequests;
  final int confirmed;
  final int completed;
  final double? completionRate;
  final List<VerifiedTotal> verified;
  final List<EstimatedFigure> estimates;

  factory PlatformOverview.fromJson(Map<String, dynamic> j) => PlatformOverview(
    accounts: [
      for (final a in j['accounts_by_type_and_status'] as List)
        AccountCount(orgType: '${(a as Map)['org_type']}', status: '${a['status']}', count: a['count'] as int),
    ],
    availableOffers: j['available_offers'] as int,
    activeRequests: j['active_requests'] as int,
    confirmed: j['donations_confirmed'] as int,
    completed: j['donations_completed'] as int,
    completionRate: (j['completion_rate'] as num?)?.toDouble(),
    verified: [for (final v in (j['verified_totals'] as List? ?? const [])) VerifiedTotal.fromJson(v as Map<String, dynamic>)],
    estimates: [for (final e in (j['estimates'] as List? ?? const [])) EstimatedFigure.fromJson(e as Map<String, dynamic>)],
  );
}

enum FactorKind {
  kgPerMeal('KG_PER_MEAL', false),
  wastePerKg('WASTE_AVOIDED_PER_KG', true),
  co2PerKg('CO2_AVOIDED_PER_KG', true),
  avgKgPerPiece('AVG_KG_PER_PIECE', true),
  avgKgPerBox('AVG_KG_PER_BOX', true);

  const FactorKind(this.api, this.perCategory);
  final String api;
  final bool perCategory;

  static FactorKind parse(Object? v) => values.firstWhere((k) => k.api == v, orElse: () => kgPerMeal);
}

class ImpactFactor {
  const ImpactFactor({required this.id, required this.kind, required this.name, required this.value, required this.unit,
      required this.source, required this.effectiveDate, this.category});

  final String id;
  final FactorKind kind;
  final String name;
  final String value;
  final String unit;
  final OfferCategory? category;
  final String source;
  final DateTime effectiveDate;

  factory ImpactFactor.fromJson(Map<String, dynamic> j) => ImpactFactor(
    id: j['id'] as String,
    kind: FactorKind.parse(j['kind']),
    name: j['name'] as String,
    value: '${j['value']}',
    unit: j['unit'] as String,
    category: j['category'] == null ? null : OfferCategory.parse(j['category']),
    source: j['source'] as String,
    effectiveDate: parseDate(j['effective_date'] as String),
  );
}

class FactorInput {
  const FactorInput({required this.kind, required this.name, required this.value, required this.unit, required this.source,
      required this.effectiveDate, this.category});

  final FactorKind kind;
  final String name;
  final String value;
  final String unit;
  final OfferCategory? category;
  final String source;
  final DateTime effectiveDate;

  Map<String, Object?> toJson() => {
    'kind': kind.api, 'name': name.trim(), 'value': value.trim(), 'unit': unit.trim(), 'category': category?.api,
    'source': source.trim(), 'effective_date': formatApiDate(effectiveDate),
  };
}

enum ReportFormat { pdf, csv }

enum ReportState { pending, ready, failed }

class GeneratedReport {
  const GeneratedReport({required this.id, required this.platform, required this.from, required this.to, required this.format,
      required this.state, required this.createdAt, this.figures});

  final String id;
  final bool platform;
  final DateTime from;
  final DateTime to;
  final ReportFormat format;
  final ReportState state;
  final Map<String, dynamic>? figures; // the stored snapshot (D-33)
  final DateTime createdAt;

  String get fileName => 'ne3meh-impact-${formatApiDate(from)}-${formatApiDate(to)}.${format.name}';

  factory GeneratedReport.fromJson(Map<String, dynamic> j) => GeneratedReport(
    id: j['id'] as String,
    platform: j['scope'] == 'PLATFORM',
    from: parseDate(j['from'] as String),
    to: parseDate(j['to'] as String),
    format: j['format'] == 'CSV' ? ReportFormat.csv : ReportFormat.pdf,
    state: switch (j['status']) { 'READY' => ReportState.ready, 'FAILED' => ReportState.failed, _ => ReportState.pending },
    figures: j['figures'] as Map<String, dynamic>?,
    createdAt: DateTime.parse(j['created_at'] as String),
  );
}
