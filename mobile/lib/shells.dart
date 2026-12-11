import 'package:flutter/material.dart';

import 'core/widgets.dart';
import 'modules/accounts/profile_screens.dart';
import 'modules/admin/admin_screens.dart';
import 'modules/donations/donations_screens.dart';
import 'modules/home/home_screens.dart';
import 'modules/notifications/notifications_screen.dart';
import 'modules/volunteering/volunteering_screens.dart';

/// Tabs for a charity (Receiver).
class CharityApp extends StatelessWidget {
  const CharityApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const RoleShell(tabs: [
      TabItem(Icons.home_outlined, 'Home', 'الرئيسية', CharityHome()),
      // Requests tab: 1 Posted · 2 Matched · 3 Accepted · 4 Done (donations_screens.dart)
      TabItem(Icons.assignment_outlined, 'Requests', 'الطلبات', DonationsScreen(donor: false)),
      TabItem(Icons.groups_outlined, 'Volunteers', 'التطوع', VolunteeringScreen(back: false)),
      TabItem(Icons.person_outline_rounded, 'Profile', 'الملف', ProfileScreen(role: Role.charity)),
    ]);
  }
}

/// Tabs for a business (Donator).
class DonorApp extends StatelessWidget {
  const DonorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const RoleShell(tabs: [
      TabItem(Icons.home_outlined, 'Home', 'الرئيسية', DonorHome()),
      // Offers tab: 1 Posted · 2 Matched · 3 Accepted · 4 Done (donations_screens.dart)
      TabItem(Icons.inventory_2_outlined, 'Offers', 'العروض', DonationsScreen(donor: true)),
      TabItem(Icons.person_outline_rounded, 'Profile', 'الملف', ProfileScreen(role: Role.donor)),
    ]);
  }
}

/// Tabs for a school, university or independent volunteer group.
class ProviderApp extends StatelessWidget {
  const ProviderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const RoleShell(tabs: [
      TabItem(Icons.groups_outlined, 'Volunteer', 'التطوع', OpportunitiesScreen()),
      TabItem(Icons.notifications_none_rounded, 'Alerts', 'الإشعارات', NotificationsScreen(back: false, role: Role.provider)),
      TabItem(Icons.person_outline_rounded, 'Profile', 'الملف', ProfileScreen(role: Role.provider)),
    ]);
  }
}

/// Tabs for an administrator (same app, navy bar).
class AdminApp extends StatelessWidget {
  const AdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const RoleShell(dark: true, tabs: [
      TabItem(Icons.space_dashboard_outlined, 'Overview', 'نظرة عامة', AdminHome()),
      TabItem(Icons.badge_outlined, 'Accounts', 'الحسابات', AdminAccounts()),
      TabItem(Icons.flag_outlined, 'Reports', 'البلاغات', AdminReports()),
      TabItem(Icons.tune_rounded, 'Settings', 'الإعدادات', AdminSettings()),
    ]);
  }
}
