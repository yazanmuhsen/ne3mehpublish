import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/itr/screens/impact_screens.dart';
import '../features/am/screens/am_screens.dart';
import '../features/oqst/screens/oqst_screens.dart';
import '../features/usvr/screens/usvr_screens.dart';
import '../features/ora/data/models.dart' show Placement;
import '../features/ora/screens/ora_screens.dart';
import '../features/orr/screens/review_form_screen.dart';
import '../features/orr/screens/review_moderation_screens.dart';
import '../features/thc/screens/under_review_screen.dart';
import '../features/dcc/screens/arrangement_form_screen.dart';
import '../features/dcc/screens/donation_screen.dart';
import '../features/dht/screens/history_screen.dart';
import '../features/dht/screens/timeline_screen.dart';
import '../features/aidm/screens/browse_screen.dart';
import '../features/aidm/screens/inbox_screen.dart';
import '../features/aidm/screens/match_detail_screen.dart';
import '../features/aidm/screens/matching_settings_screen.dart';
import '../features/auth/providers/auth_controller.dart';
import '../features/auth/screens/home_screen.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/auth/screens/splash_screen.dart';
import '../features/auth/screens/status_screen.dart';
import '../features/auth/screens/welcome_screen.dart';
import '../features/auth/data/models.dart';
import '../features/aidie/screens/attention_screen.dart';
import '../features/aidie/screens/describe_screen.dart';
import '../features/aidie/screens/draft_review_screen.dart';
import '../features/aidie/screens/extraction_screen.dart';
import '../features/aidie/screens/my_drafts_screen.dart';
import '../features/cnm/screens/my_requests_screen.dart';
import '../features/cnm/screens/request_detail_screen.dart';
import '../features/cnm/screens/request_form_screen.dart';
import '../features/cnm/screens/request_history_screen.dart';
import '../features/dcm/screens/my_offers_screen.dart';
import '../features/dcm/screens/offer_detail_screen.dart';
import '../features/dcm/screens/offer_form_screen.dart';
import '../features/dcm/screens/offer_history_screen.dart';
import '../features/na/screens/notification_center_screen.dart';
import '../features/ovam/screens/admin_account_screen.dart';
import '../features/ovam/screens/admin_change_request_screen.dart';
import '../features/ovam/screens/admin_queue_screen.dart';
import '../features/ovam/screens/change_request_screen.dart';
import '../features/ovam/screens/edit_profile_screen.dart';
import '../features/ovam/screens/organization_screen.dart';
import '../features/ovam/screens/profile_screen.dart';
import '../features/ovam/screens/register_screen.dart';
import '../features/ovam/screens/reset_screens.dart';

/// The deep link in the reset email (`ne3meh://reset?token=…`, A-OVAM-16) as an app route.
String? resetDeepLink(Uri uri) =>
    uri.scheme == 'ne3meh' && uri.host == 'reset' ? Uri(path: '/reset/confirm', queryParameters: uri.queryParameters).toString() : null;

/// Where the auth state allows the user to be (GR-01, FR-OVAM-04.6). The app only routes;
/// the backend decides.
String? authRedirect(AuthState auth, String location) {
  bool under(String prefix) => location == prefix || location.startsWith('$prefix/');
  // The reset screens work in any state: opening the link never logs anyone in (S4b).
  if (under('/reset')) return null;
  // The notification center is open to every signed-in account (FR-NA-05; openapi status gate).
  if (location == '/notifications' && auth is SignedIn) return null;
  return switch (auth) {
    AuthChecking() || AuthCheckFailed() => location == '/splash' ? null : '/splash',
    SignedOut(:final reasonCode) =>
      (location == '/welcome' || location == '/login' || location == '/register')
          ? null
          : (reasonCode != null ? '/login' : '/welcome'),
    // Administrators land on the review queue (A-OVAM-18).
    SignedIn(:final account) when account.isAdmin => (under('/admin') || location == '/profile') ? null : '/admin',
    SignedIn(:final account) when account.needsStatusScreen =>
      (location == '/status' || (location == '/status/edit' && account.status == AccountStatus.rejected)) ? null : '/status',
    // Offers (2.2) and requests (2.4): the app only routes; the backend refuses the wrong type (FORBIDDEN).
    SignedIn() => (location == '/home' || under('/profile') || under('/organizations') || under('/offers') || under('/requests') || under('/describe') || under('/extractions') || under('/drafts') || under('/matches') || under('/browse') || under('/donations') || under('/impact') || under('/recognition') || under('/opportunities') || under('/volunteer') || under('/applications')) ? null : '/home',
  };
}

/// Bridges Riverpod auth changes to go_router's refresh.
class _AuthListenable extends ChangeNotifier {
  void notify() => notifyListeners();
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthListenable();
  ref.listen(authControllerProvider, (_, _) => refresh.notify());
  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) => resetDeepLink(state.uri) ?? authRedirect(ref.read(authControllerProvider), state.matchedLocation),
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
      GoRoute(path: '/login', builder: (_, s) => LoginScreen(initialEmail: s.uri.queryParameters['email'])),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(path: '/reset', builder: (_, _) => const ResetRequestScreen()),
      GoRoute(path: '/reset/confirm', builder: (_, s) => ResetConfirmScreen(token: s.uri.queryParameters['token'])),
      GoRoute(path: '/status', builder: (_, s) => StatusScreen(notApproved: s.uri.queryParameters['notApproved'] == '1')),
      GoRoute(path: '/status/edit', builder: (_, _) => const EditProfileScreen(resubmitMode: true)),
      GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
      GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
      GoRoute(path: '/profile/edit', builder: (_, _) => const EditProfileScreen(resubmitMode: false)),
      GoRoute(path: '/profile/change', builder: (_, _) => const ChangeRequestScreen()),
      GoRoute(path: '/organizations/:id', builder: (_, s) => OrganizationScreen(key: ValueKey(s.pathParameters['id']), id: s.pathParameters['id']!)),
      GoRoute(path: '/notifications', builder: (_, _) => const NotificationCenterScreen()),
      GoRoute(path: '/offers', builder: (_, _) => const MyOffersScreen()),
      GoRoute(path: '/offers/new', builder: (_, _) => const OfferFormScreen()),
      GoRoute(path: '/offers/:id', builder: (_, s) => OfferDetailScreen(key: ValueKey(s.pathParameters['id']), id: s.pathParameters['id']!)),
      GoRoute(path: '/offers/:id/edit', builder: (_, s) => OfferFormScreen(key: ValueKey('edit-${s.pathParameters['id']}'), offerId: s.pathParameters['id'])),
      GoRoute(path: '/offers/:id/history', builder: (_, s) => OfferHistoryScreen(key: ValueKey('h-${s.pathParameters['id']}'), id: s.pathParameters['id']!)),
      GoRoute(path: '/admin/offers/:id', builder: (_, s) => OfferDetailScreen(key: ValueKey('a-${s.pathParameters['id']}'), id: s.pathParameters['id']!, admin: true)),
      GoRoute(path: '/admin/offers/:id/history', builder: (_, s) => OfferHistoryScreen(key: ValueKey('ah-${s.pathParameters['id']}'), id: s.pathParameters['id']!)),
      GoRoute(path: '/describe', builder: (_, _) => const DescribeScreen()),
      GoRoute(path: '/extractions', builder: (_, _) => const AttentionScreen()),
      GoRoute(path: '/extractions/:id', builder: (_, s) => ExtractionScreen(key: ValueKey('x-${s.pathParameters['id']}'), id: s.pathParameters['id']!)),
      GoRoute(path: '/drafts', builder: (_, _) => const MyDraftsScreen()),
      GoRoute(path: '/drafts/:id', builder: (_, s) => DraftReviewScreen(key: ValueKey('d-${s.pathParameters['id']}'), id: s.pathParameters['id']!)),
      GoRoute(path: '/requests', builder: (_, _) => const MyRequestsScreen()),
      GoRoute(path: '/requests/new', builder: (_, _) => const RequestFormScreen()),
      GoRoute(path: '/requests/:id', builder: (_, s) => RequestDetailScreen(key: ValueKey('r-${s.pathParameters['id']}'), id: s.pathParameters['id']!)),
      GoRoute(path: '/requests/:id/edit', builder: (_, s) => RequestFormScreen(key: ValueKey('redit-${s.pathParameters['id']}'), requestId: s.pathParameters['id'])),
      GoRoute(path: '/requests/:id/history', builder: (_, s) => RequestHistoryScreen(key: ValueKey('rh-${s.pathParameters['id']}'), id: s.pathParameters['id']!)),
      GoRoute(path: '/admin/requests/:id', builder: (_, s) => RequestDetailScreen(key: ValueKey('ar-${s.pathParameters['id']}'), id: s.pathParameters['id']!, admin: true)),
      GoRoute(path: '/admin/requests/:id/history', builder: (_, s) => RequestHistoryScreen(key: ValueKey('arh-${s.pathParameters['id']}'), id: s.pathParameters['id']!)),
      GoRoute(path: '/matches', builder: (_, _) => const InboxScreen()),
      GoRoute(path: '/matches/:id', builder: (_, s) => MatchDetailScreen(key: ValueKey('m-${s.pathParameters['id']}'), id: s.pathParameters['id']!)),
      GoRoute(path: '/offers/:id/matches', builder: (_, s) => RankedMatchesScreen(key: ValueKey('om-${s.pathParameters['id']}'), offerId: s.pathParameters['id'])),
      GoRoute(path: '/requests/:id/matches', builder: (_, s) => RankedMatchesScreen(key: ValueKey('rm-${s.pathParameters['id']}'), requestId: s.pathParameters['id'])),
      GoRoute(path: '/browse', builder: (_, _) => const BrowseScreen()),
      GoRoute(path: '/browse/:id', builder: (_, s) => BrowseOfferScreen(key: ValueKey('b-${s.pathParameters['id']}'), id: s.pathParameters['id']!)),
      GoRoute(path: '/admin/matching-settings', builder: (_, _) => const MatchingSettingsScreen()),
      GoRoute(path: '/admin/matches', builder: (_, s) => AdminMatchesScreen(offerId: s.uri.queryParameters['offer_id'], requestId: s.uri.queryParameters['request_id'])),
      GoRoute(path: '/admin/matches/:id', builder: (_, s) => MatchDetailScreen(key: ValueKey('am-${s.pathParameters['id']}'), id: s.pathParameters['id']!, admin: true)),
      GoRoute(path: '/donations', builder: (_, _) => const HistoryScreen()),
      GoRoute(path: '/donations/:id', builder: (_, s) => DonationScreen(key: ValueKey('dn-${s.pathParameters['id']}'), id: s.pathParameters['id']!)),
      GoRoute(path: '/donations/:id/arrangement', builder: (_, s) => ArrangementFormScreen(key: ValueKey('arr-${s.pathParameters['id']}'), id: s.pathParameters['id']!)),
      GoRoute(path: '/donations/:id/review', builder: (_, s) => ReviewFormScreen(key: ValueKey('rv-${s.pathParameters['id']}'), donationId: s.pathParameters['id']!)),
      GoRoute(path: '/recognition', builder: (_, _) => const TopDonorsScreen()),
      GoRoute(path: '/admin/recognition', builder: (_, _) => const TopDonorsScreen(key: ValueKey('admin-top'))),
      GoRoute(path: '/admin/placements', builder: (_, _) => const PlacementsScreen()),
      GoRoute(path: '/admin/placements/new', builder: (_, s) => PlacementFormScreen(organization: s.extra as (String, String)?)),
      GoRoute(path: '/admin/placements/:id/edit', builder: (_, s) => PlacementFormScreen(key: ValueKey('pl-${s.pathParameters['id']}'), placement: s.extra as Placement?)),
      GoRoute(path: '/opportunities/mine', builder: (_, _) => const MyOpportunitiesScreen()),
      GoRoute(path: '/opportunities/new', builder: (_, _) => const OpportunityFormScreen()),
      GoRoute(path: '/opportunities/:id', builder: (_, s) => OpportunityScreen(key: ValueKey('op-${s.pathParameters['id']}'), id: s.pathParameters['id']!)),
      GoRoute(path: '/opportunities/:id/edit', builder: (_, s) => OpportunityFormScreen(key: ValueKey('ope-${s.pathParameters['id']}'), opportunityId: s.pathParameters['id'])),
      GoRoute(path: '/opportunities/:id/apply', builder: (_, s) => ApplyScreen(key: ValueKey('opa-${s.pathParameters['id']}'), opportunityId: s.pathParameters['id']!)),
      GoRoute(path: '/volunteer', builder: (_, _) => const BrowseOpportunitiesScreen()),
      GoRoute(path: '/applications/mine', builder: (_, _) => const MyApplicationsScreen()),
      GoRoute(path: '/admin/opportunities', builder: (_, _) => const MyOpportunitiesScreen(admin: true)),
      GoRoute(path: '/admin/opportunities/:id', builder: (_, s) => OpportunityScreen(key: ValueKey('aop-${s.pathParameters['id']}'), id: s.pathParameters['id']!, admin: true)),
      GoRoute(path: '/admin/home', builder: (_, _) => const AdminHomeScreen()),
      GoRoute(path: '/admin/search', builder: (_, s) => OrgSearchScreen(key: ValueKey('srch-${s.uri.query}'), initialQuery: s.uri.queryParameters['q'] ?? '')),
      GoRoute(path: '/admin/reports', builder: (_, _) => const ReportsScreen()),
      GoRoute(path: '/admin/reports/:id', builder: (_, s) => ReportScreen(key: ValueKey('rep-${s.pathParameters['id']}'), id: s.pathParameters['id']!)),
      GoRoute(path: '/admin/action-log', builder: (_, _) => const ActionLogScreen()),
      GoRoute(path: '/admin/monitoring', builder: (_, _) => const MonitoringScreen()),
      GoRoute(path: '/admin/settings', builder: (_, _) => const AdminSettingsScreen()),
      GoRoute(path: '/admin/tags', builder: (_, _) => const TagsScreen()),
      GoRoute(path: '/admin/tag-recommendations', builder: (_, _) => const TagRecommendationsScreen()),
      GoRoute(path: '/admin/review-reports', builder: (_, _) => const ReviewReportsScreen()),
      GoRoute(path: '/admin/review-reports/:id', builder: (_, s) => ReviewReportScreen(key: ValueKey('rr-${s.pathParameters['id']}'), id: s.pathParameters['id']!)),
      GoRoute(path: '/admin/donations', builder: (_, _) => const HistoryScreen(admin: true)),
      GoRoute(path: '/donations/:id/timeline', builder: (_, s) => TimelineScreen(key: ValueKey('tl-${s.pathParameters['id']}'), id: s.pathParameters['id']!)),
      GoRoute(path: '/admin/donations/:id/timeline', builder: (_, s) => TimelineScreen(key: ValueKey('atl-${s.pathParameters['id']}'), id: s.pathParameters['id']!)),
      GoRoute(path: '/admin/donations/:id', builder: (_, s) => DonationScreen(key: ValueKey('adn-${s.pathParameters['id']}'), id: s.pathParameters['id']!, admin: true)),
      GoRoute(path: '/admin/under-review', builder: (_, _) => const UnderReviewScreen()),
      GoRoute(path: '/impact', builder: (_, _) => const ImpactScreen()),
      GoRoute(path: '/admin/impact', builder: (_, _) => const OverviewScreen()),
      GoRoute(path: '/admin/impact-factors', builder: (_, _) => const FactorsScreen()),
      GoRoute(path: '/admin', builder: (_, _) => const AdminQueueScreen()),
      GoRoute(path: '/admin/accounts/:id', builder: (_, s) => AdminAccountScreen(key: ValueKey(s.pathParameters['id']), id: s.pathParameters['id']!)),
      GoRoute(path: '/admin/change-requests/:id', builder: (_, s) => AdminChangeRequestScreen(key: ValueKey(s.pathParameters['id']), id: s.pathParameters['id']!)),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});
