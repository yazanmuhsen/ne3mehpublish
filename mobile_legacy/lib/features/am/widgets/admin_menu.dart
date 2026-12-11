import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';

/// FR-AM-01: the menu that links every administrator screen of §2.1–2.16.
class AdminMenuButton extends StatelessWidget {
  const AdminMenuButton({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    PopupMenuItem<String> item(String key, String route, IconData icon, String title) =>
        PopupMenuItem(key: Key(key), value: route, child: ListTile(leading: Icon(icon), title: Text(title), contentPadding: EdgeInsets.zero));
    return PopupMenuButton<String>(
      key: const Key('admin-menu'),
      icon: const Icon(Icons.apps),
      onSelected: (route) => route == '/admin' ? context.go(route) : context.push(route),
      itemBuilder: (_) => [
        item('admin-home', '/admin/home', Icons.dashboard_outlined, l.amHomeTitle),
        item('admin-queue', '/admin', Icons.how_to_reg_outlined, l.adminQueueTitle),
        item('admin-reports', '/admin/reports', Icons.report_outlined, l.amReportsTitle),
        item('admin-action-log', '/admin/action-log', Icons.history, l.amActionLogTitle),
        item('admin-monitoring', '/admin/monitoring', Icons.query_stats, l.amMonitoringTitle),
        item('admin-settings', '/admin/settings', Icons.settings_outlined, l.amSettingsTitle),
        item('admin-impact', '/admin/impact', Icons.insights_outlined, l.overviewTitle),
        item('admin-factors', '/admin/impact-factors', Icons.functions, l.factorsTitle),
        item('admin-opportunities', '/admin/opportunities', Icons.groups_outlined, l.homeOpportunities),
        item('admin-tag-recommendations', '/admin/tag-recommendations', Icons.fact_check_outlined, l.tagRecommendationsTitle),
        item('admin-tags', '/admin/tags', Icons.sell_outlined, l.tagsTitle),
        item('admin-placements', '/admin/placements', Icons.workspace_premium_outlined, l.placementsTitle),
        item('admin-top-donors', '/admin/recognition', Icons.emoji_events_outlined, l.topDonorsTitle),
        item('admin-review-reports', '/admin/review-reports', Icons.rate_review_outlined, l.reviewReportsTitle),
        item('admin-under-review-list', '/admin/under-review', Icons.gavel_outlined, l.underReviewListTitle),
        item('admin-donations', '/admin/donations', Icons.local_shipping_outlined, l.donationsTitle),
        item('admin-matches', '/admin/matches', Icons.handshake_outlined, l.adminMatches),
        item('admin-matching-settings', '/admin/matching-settings', Icons.tune, l.adminMatchingSettings),
      ],
    );
  }
}
