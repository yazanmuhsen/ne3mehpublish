import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/formatters.dart';
import '../../../core/l10n/language.dart';
import '../../../core/widgets/settings_sheet.dart';
import '../../../l10n/app_localizations.dart';
import '../../na/widgets/notification_bell.dart';
import '../../ora/widgets/ora_widgets.dart';
import '../data/models.dart';
import '../providers/auth_controller.dart';

/// Home placeholder per role (admin / Donator / Receiver / Volunteer Provider).
/// Modules replace the body with their real home content.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final auth = ref.watch(authControllerProvider);
    if (auth is! SignedIn) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final account = auth.account;
    final language = ref.watch(languageProvider);
    final (title, icon) = switch ((account.role, account.orgType)) {
      (Role.admin, _) => (l.homeAdminTitle, Icons.admin_panel_settings_outlined),
      (_, OrgType.donator) => (l.homeDonatorTitle, Icons.storefront_outlined),
      (_, OrgType.receiver) => (l.homeReceiverTitle, Icons.volunteer_activism_outlined),
      (_, OrgType.volunteerProvider) => (l.homeVolunteerTitle, Icons.groups_outlined),
      _ => (l.appTitle, Icons.home_outlined),
    };

    return Scaffold(
      appBar: AppBar(title: Text(title, key: const Key('home-title')), actions: [
        const NotificationBell(),
        IconButton(
          key: const Key('open-profile'),
          tooltip: l.myProfile,
          icon: const Icon(Icons.account_circle_outlined),
          onPressed: () => context.go('/profile'),
        ),
        const SettingsButton(),
      ]),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsetsDirectional.all(24),
          children: [
            Icon(icon, size: 56, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            // The organization name is shown as entered, never translated (GR-14).
            Text(l.homeGreeting(account.name), style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(l.todayIs(formatLongDate(DateTime.now(), language.name)), key: const Key('today')),
            const SizedBox(height: 24),
            // Module 2.14: active placements on every Approved account's home (FR-ORA-04).
            if (account.role != Role.admin) const HomePlacements(),
            if (account.orgType == OrgType.donator) ...[
              // Module 2.2: the Donator's offers.
              FilledButton.icon(
                key: const Key('home-new-offer'),
                onPressed: () => context.push('/offers/new'),
                icon: const Icon(Icons.add_circle_outline),
                label: Text(l.homeNewOffer),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('home-my-offers'),
                onPressed: () => context.push('/offers'),
                icon: const Icon(Icons.inventory_2_outlined),
                label: Text(l.homeMyOffers),
              ),
              // Module 2.3: describe a donation in free text; Drafts and extractions needing attention.
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('home-describe'),
                onPressed: () => context.push('/describe'),
                icon: const Icon(Icons.auto_awesome),
                label: Text(l.homeDescribe),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('home-drafts'),
                onPressed: () => context.push('/drafts'),
                icon: const Icon(Icons.edit_note),
                label: Text(l.homeDrafts),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('home-attention'),
                onPressed: () => context.push('/extractions'),
                icon: const Icon(Icons.pending_actions_outlined),
                label: Text(l.homeAttention),
              ),
              // Module 2.5: match proposals.
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('home-matches'),
                onPressed: () => context.push('/matches'),
                icon: const Icon(Icons.handshake_outlined),
                label: Text(l.homeMatches),
              ),
              // Module 2.6: active donations (conversation, arrangement, contacts).
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('home-donations'),
                onPressed: () => context.push('/donations'),
                icon: const Icon(Icons.local_shipping_outlined),
                label: Text(l.homeDonations),
              ),
              // Module 2.10: impact figures and reports.
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('home-impact'),
                onPressed: () => context.push('/impact'),
                icon: const Icon(Icons.insights_outlined),
                label: Text(l.homeImpact),
              ),
            ] else if (account.orgType == OrgType.receiver) ...[
              // Module 2.4: the Receiver's requests.
              FilledButton.icon(
                key: const Key('home-new-request'),
                onPressed: () => context.push('/requests/new'),
                icon: const Icon(Icons.add_circle_outline),
                label: Text(l.homeNewRequest),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('home-my-requests'),
                onPressed: () => context.push('/requests'),
                icon: const Icon(Icons.volunteer_activism_outlined),
                label: Text(l.homeMyRequests),
              ),
              // Module 2.5: match proposals.
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('home-matches'),
                onPressed: () => context.push('/matches'),
                icon: const Icon(Icons.handshake_outlined),
                label: Text(l.homeMatches),
              ),
              // Module 2.6: active donations (conversation, arrangement, contacts).
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('home-donations'),
                onPressed: () => context.push('/donations'),
                icon: const Icon(Icons.local_shipping_outlined),
                label: Text(l.homeDonations),
              ),
              // Module 2.10: impact figures and reports.
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('home-impact'),
                onPressed: () => context.push('/impact'),
                icon: const Icon(Icons.insights_outlined),
                label: Text(l.homeImpact),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('home-browse'),
                onPressed: () => context.push('/browse'),
                icon: const Icon(Icons.storefront_outlined),
                label: Text(l.homeBrowse),
              ),
              // Module 2.16: the charity's volunteer opportunities.
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('home-opportunities'),
                onPressed: () => context.push('/opportunities/mine'),
                icon: const Icon(Icons.groups_outlined),
                label: Text(l.homeOpportunities),
              ),
            ] else if (account.orgType == OrgType.volunteerProvider) ...[
              // Module 2.16: browse opportunities and my applications.
              FilledButton.icon(
                key: const Key('home-find-opportunities'),
                onPressed: () => context.push('/volunteer'),
                icon: const Icon(Icons.search),
                label: Text(l.homeFindOpportunities),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('home-my-applications'),
                onPressed: () => context.push('/applications/mine'),
                icon: const Icon(Icons.assignment_outlined),
                label: Text(l.homeMyApplications),
              ),
            ] else
              Card(
                child: Padding(
                  padding: const EdgeInsetsDirectional.all(16),
                  child: Text(l.homePlaceholder, style: theme.textTheme.bodyLarge),
                ),
              ),
            // Module 2.14: top donors, for every Approved organization (FR-ORA-02).
            if (account.role != Role.admin) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('home-top-donors'),
                onPressed: () => context.push('/recognition'),
                icon: const Icon(Icons.emoji_events_outlined),
                label: Text(l.topDonorsTitle),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
