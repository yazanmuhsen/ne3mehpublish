// Demo mode: every screen opens on the sample data in English and Arabic,
// scrolls to its end, and still fits the narrowest phone (360 dp) and
// 200% text (NFR-USAB-04) without layout or runtime errors.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ne3meh/core/widgets.dart';
import 'package:ne3meh/modules/accounts/profile_screens.dart';
import 'package:ne3meh/modules/accounts/start_screens.dart';
import 'package:ne3meh/modules/admin/admin_tools.dart';
import 'package:ne3meh/modules/donations/donations_screens.dart';
import 'package:ne3meh/modules/home/home_screens.dart';
import 'package:ne3meh/modules/impact/impact_screen.dart';
import 'package:ne3meh/modules/notifications/notifications_screen.dart';
import 'package:ne3meh/modules/offers/offers_screens.dart';
import 'package:ne3meh/modules/requests/requests_screens.dart';
import 'package:ne3meh/modules/volunteering/volunteering_screens.dart';

import 'support.dart';

final screens = <String, Widget Function()>{
  'welcome': () => const WelcomeScreen(),
  'log in': () => const LoginScreen(),
  'register': () => const RegisterScreen(),
  'register again after rejection': () => const RegisterScreen(resubmit: true),
  'new password with the emailed link': () => const ResetPasswordScreen(),
  'account pending': () => const AccountStatusScreen(status: AccountState.pending),
  'account rejected': () => const AccountStatusScreen(status: AccountState.rejected),
  'account suspended': () => const AccountStatusScreen(status: AccountState.suspended),
  'profile (charity)': () => const ProfileScreen(role: Role.charity),
  'profile (business)': () => const ProfileScreen(role: Role.donor),
  'profile (volunteer provider)': () => const ProfileScreen(role: Role.provider),
  'public profile (business)': () => const PublicProfileScreen(role: Role.donor),
  'public profile (charity)': () => const PublicProfileScreen(role: Role.charity),
  'edit profile': () => const EditProfileScreen(role: Role.donor),
  'top donors': () => const TopDonorsScreen(),
  'impact (charity)': () => const ImpactScreen(),
  'impact (business)': () => const ImpactScreen(donor: true),
  'notifications (charity)': () => const NotificationsScreen(role: Role.charity),
  'notifications (business)': () => const NotificationsScreen(role: Role.donor),
  'offers tab': () => const DonationsScreen(donor: true),
  'requests tab': () => const DonationsScreen(donor: false),
  'describe an offer': () => const DescribeScreen(),
  'offer draft': () => const DraftScreen(),
  'offer draft ready': () => const DraftScreen(ready: true),
  'new offer form': () => const OfferFormScreen(),
  'edit offer form': () => const OfferFormScreen(edit: true),
  for (var i = 0; i < 4; i++) 'offer detail, step ${i + 1}': () => OfferDetailScreen(status: i),
  'new request': () => const NewRequestScreen(),
  'edit request': () => const NewRequestScreen(edit: true),
  for (var i = 0; i < 4; i++) 'request detail, step ${i + 1}': () => RequestDetailScreen(status: i),
  'report a problem': () => const ReportScreen(other: 'Al-Reef Bakery'),
  'volunteering (charity)': () => const VolunteeringScreen(),
  'new volunteer post': () => const NewOpportunityScreen(),
  'edit volunteer post': () => const NewOpportunityScreen(edit: true),
  'volunteer post': () => const OpportunityScreen(),
  'volunteer post, ended': () => const OpportunityScreen(ended: true),
  'volunteer post, full': () => const OpportunityScreen(filled: true),
  'opportunities': () => const OpportunitiesScreen(),
  'my applications': () => const OpportunitiesScreen(mine: true),
  for (var i = 0; i <= 6; i++) 'apply, state $i': () => ApplyScreen(state: i),
  'admin: under review': () => const AdminUnderReviewScreen(),
  'admin: monitoring': () => const AdminMonitoringScreen(),
  'admin: impact factors': () => const AdminFactorsScreen(),
  'admin: tags': () => const AdminTagsScreen(),
  'admin: matches': () => const AdminMatchesScreen(),
  'admin: action log': () => const AdminLogScreen(),
  'admin: all records': () => const AdminRecordsScreen(),
};

/// Scrolls the first scrollable to its end, checking for errors on the way.
Future<void> scrollThrough(WidgetTester t, String what) async {
  expect(t.takeException(), isNull, reason: what);
  final list = find.byType(Scrollable);
  if (list.evaluate().isEmpty) return;
  for (var i = 0; i < 12; i++) {
    await t.drag(list.first, const Offset(0, -500), warnIfMissed: false);
    await settle(t, 2);
    expect(t.takeException(), isNull, reason: '$what, after scrolling ${i + 1} times');
  }
}

void main() {
  setUpAll(loadAppFonts);

  for (final e in screens.entries) {
    for (final lang in ['en', 'ar']) {
      testWidgets('${e.key} opens on sample data ($lang)', (t) async {
        usePhone(t);
        await pumpPage(t, e.value(), lang: lang);
        await scrollThrough(t, e.key);
      });
    }

    testWidgets('${e.key} fits a 360 dp phone (NFR-USAB-04)', (t) async {
      usePhone(t, width: 360, height: 740);
      await pumpPage(t, e.value(), lang: 'ar');
      await scrollThrough(t, e.key);
    });

    testWidgets('${e.key} fits 200% text (NFR-USAB-04)', (t) async {
      usePhone(t);
      await pumpPage(t, e.value(), textScale: 2);
      await scrollThrough(t, e.key);
    });
  }
}
