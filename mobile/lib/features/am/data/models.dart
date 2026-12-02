import '../../dcc/data/models.dart' show DonationSummary;
import '../../dcm/data/models.dart' show formatApiDate;

/// Module 2.11 (docs/contracts/am.md).
class AdminActionEntry {
  const AdminActionEntry({required this.id, required this.adminName, required this.action, required this.targetType, required this.createdAt,
      this.targetId, this.reason});

  final String id;
  final String adminName;
  final String action;
  final String targetType;
  final String? targetId;
  final String? reason;
  final DateTime createdAt;

  factory AdminActionEntry.fromJson(Map<String, dynamic> j) => AdminActionEntry(
    id: j['id'] as String,
    adminName: j['admin_name'] as String,
    action: j['action'] as String,
    targetType: j['target_type'] as String,
    targetId: j['target_id'] as String?,
    reason: j['reason'] as String?,
    createdAt: DateTime.parse(j['created_at'] as String),
  );
}

class AdminDashboard {
  const AdminDashboard({
    required this.pendingRegistrations,
    required this.pendingChangeRequests,
    required this.unresolvedReports,
    required this.pendingTagRecommendations,
    required this.activeDonations,
    required this.underReview,
    required this.recentActions,
  });

  final int pendingRegistrations;
  final int pendingChangeRequests;
  final int unresolvedReports;
  final int pendingTagRecommendations;
  final int activeDonations;
  final List<DonationSummary> underReview;
  final List<AdminActionEntry> recentActions;

  factory AdminDashboard.fromJson(Map<String, dynamic> j) => AdminDashboard(
    pendingRegistrations: j['pending_registrations'] as int,
    pendingChangeRequests: j['pending_change_requests'] as int,
    unresolvedReports: j['unresolved_reports'] as int,
    pendingTagRecommendations: j['pending_tag_recommendations'] as int? ?? 0,
    activeDonations: j['active_donations'] as int,
    underReview: [for (final d in j['under_review_donations'] as List) DonationSummary.fromJson(d as Map<String, dynamic>)],
    recentActions: [for (final a in j['recent_actions'] as List) AdminActionEntry.fromJson(a as Map<String, dynamic>)],
  );
}

class Monitoring {
  const Monitoring({
    required this.from,
    required this.to,
    required this.accountsActive,
    required this.newRegistrations,
    required this.offersCreated,
    required this.requestsCreated,
    required this.donationsConfirmed,
    required this.donationsCompleted,
    required this.completionRate,
  });

  final DateTime from;
  final DateTime to;
  final int accountsActive;
  final Map<String, int> newRegistrations; // category → count
  final int offersCreated;
  final int requestsCreated;
  final int donationsConfirmed;
  final int donationsCompleted;
  final double? completionRate;

  factory Monitoring.fromJson(Map<String, dynamic> j) => Monitoring(
    from: DateTime.parse(j['from'] as String),
    to: DateTime.parse(j['to'] as String),
    accountsActive: j['accounts_active'] as int,
    newRegistrations: {for (final r in j['new_registrations'] as List) r['category'] as String: r['count'] as int},
    offersCreated: j['offers_created'] as int,
    requestsCreated: j['requests_created'] as int,
    donationsConfirmed: j['donations_confirmed'] as int,
    donationsCompleted: j['donations_completed'] as int,
    completionRate: (j['completion_rate'] as num?)?.toDouble(),
  );
}

/// Part I §6 settings edited here, keyed by the API field names (ranking weights flattened as weight_*).
class AdminSettings {
  const AdminSettings({required this.values, required this.schedule, required this.version});

  static const numberFields = [
    'lockout_minutes', 'reset_link_minutes', 'collection_reminder_first_hours', 'collection_reminder_second_hours',
    'confirmation_reminder_hours', 'under_review_limit_hours', 'no_confirmation_after_agreed_hours', 'no_arrangement_limit_hours',
    'under_review_highlight_days', 'top_contributors_n', 'weight_completed', 'weight_estimated_kg', 'weight_consistency', 'weight_rating',
    'max_active_placements',
  ];

  final Map<String, int> values;
  final String schedule; // DAILY | WEEKLY | MONTHLY
  final int version;

  factory AdminSettings.fromJson(Map<String, dynamic> j) {
    final w = j['ranking_weights'] as Map<String, dynamic>;
    return AdminSettings(
      values: {
        for (final f in numberFields)
          if (!f.startsWith('weight_')) f: j[f] as int,
        'weight_completed': w['completed'] as int,
        'weight_estimated_kg': w['estimated_kg'] as int,
        'weight_consistency': w['consistency'] as int,
        'weight_rating': w['rating'] as int,
      },
      schedule: j['tag_reassessment_schedule'] as String,
      version: j['version'] as int,
    );
  }

  static Map<String, Object?> toJson(Map<String, int?> values, String schedule, int expectedVersion) => {
    for (final f in numberFields)
      if (!f.startsWith('weight_')) f: values[f],
    'ranking_weights': {
      'completed': values['weight_completed'],
      'estimated_kg': values['weight_estimated_kg'],
      'consistency': values['weight_consistency'],
      'rating': values['weight_rating'],
    },
    'tag_reassessment_schedule': schedule,
    'expected_version': expectedVersion,
  };
}

class SettingChange {
  const SettingChange({required this.at, required this.actorName, required this.version, required this.changes});

  final DateTime at;
  final String actorName;
  final int version;
  final List<(String, String?, String?)> changes;

  factory SettingChange.fromJson(Map<String, dynamic> j) => SettingChange(
    at: DateTime.parse(j['at'] as String),
    actorName: j['actor_name'] as String,
    version: j['version_after'] as int,
    changes: [
      for (final c in j['changes'] as List) (c['field'] as String, c['old_value'] as String?, c['new_value'] as String?),
    ],
  );
}

class ActionLogFilters {
  const ActionLogFilters({this.action, this.from, this.to});

  final String? action;
  final DateTime? from;
  final DateTime? to;

  Map<String, Object?> toQuery() => {
    'action': (action ?? '').trim().isEmpty ? null : action!.trim().toUpperCase(),
    'from': from == null ? null : formatApiDate(from!),
    'to': to == null ? null : formatApiDate(to!),
  };
}
