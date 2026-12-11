import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/data/models.dart';
import '../../auth/providers/auth_controller.dart';
import '../providers/ovam_providers.dart';
import '../widgets/labels.dart';
import '../widgets/logo_avatar.dart';

/// S6 — My profile (Approved; administrators see a reduced version). FR-OVAM-05, BR-OVAM-12.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _loading = false;
  String? _error;
  bool _cancelling = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_reload);
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).refresh();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _cancelRequest() async {
    final l = AppLocalizations.of(context);
    if (!await confirmDialog(context, message: l.cancelRequestConfirm, action: l.cancelRequest)) return;
    setState(() => _cancelling = true);
    try {
      await ref.read(ovamRepositoryProvider).cancelChangeRequest();
      if (mounted) showToast(context, l.requestCancelled);
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.code == 'INVALID_STATUS' ? l.alreadyDecided : apiErrorMessage(l, e));
    } finally {
      if (mounted) setState(() => _cancelling = false);
      await _reload();
    }
  }

  Future<void> _logout() async {
    final l = AppLocalizations.of(context);
    if (await confirmDialog(context, message: l.logoutConfirm, action: l.logout)) {
      await ref.read(authControllerProvider.notifier).logout(); // → S1
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final auth = ref.watch(authControllerProvider);
    final account = auth is SignedIn ? auth.account : null;
    final lang = Localizations.localeOf(context).languageCode;

    return Scaffold(
      appBar: AppBar(title: Text(l.myProfile)),
      body: SafeArea(
        child: StateView(
          loading: account == null || (_loading && account.name.isEmpty),
          error: _error,
          onRetry: _reload,
          child: account == null
              ? const SizedBox.shrink()
              : RefreshIndicator(
                  onRefresh: _reload,
                  child: FormScroll(
                    padding: const EdgeInsets.all(16),
                    children: account.isAdmin ? _adminView(l, account) : _orgView(l, theme, account, lang),
                  ),
                ),
        ),
      ),
    );
  }

  List<Widget> _adminView(AppLocalizations l, Account a) => [
    InfoRow(label: l.nameLabelOrg, value: a.name),
    InfoRow(label: l.emailLabel, value: a.email, ltr: true),
    InfoRow(label: l.languageLabel, value: a.language.name == 'ar' ? l.languageArabic : l.languageEnglish),
    const SizedBox(height: 24),
    OutlinedButton.icon(key: const Key('profile-logout'), onPressed: _logout, icon: const Icon(Icons.logout), label: Text(l.logout)),
  ];

  List<Widget> _orgView(AppLocalizations l, ThemeData theme, Account a, String lang) {
    final pending = a.pendingChangeRequest;
    return [
      Row(children: [
        LogoAvatar(name: a.name, logoUrl: a.logoUrl, radius: 32),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a.name, style: theme.textTheme.titleLarge, key: const Key('profile-name')),
            if (a.category != null) Text(l.category(a.category!)),
            if (a.orgType != null) Text(l.typeAndKind(a.orgType!, a.kind)),
          ]),
        ),
      ]),
      const SizedBox(height: 12),
      Chip(label: Text(l.status(a.status))),
      if (pending != null) ...[
        const SizedBox(height: 12),
        Card(
          key: const Key('pending-change-banner'),
          color: theme.colorScheme.secondaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.changePendingTitle, style: theme.textTheme.titleSmall),
              if (pending.requestedName != null) Text(l.changeNameTo(pending.requestedName!)),
              if (pending.requestedRegistrationNumber != null) Text(l.changeNumberTo(pending.requestedRegistrationNumber!)),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: _cancelling
                    ? const Padding(padding: EdgeInsets.all(8), child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)))
                    : TextButton(key: const Key('cancel-change'), onPressed: _cancelRequest, child: Text(l.cancelRequest)),
              ),
            ]),
          ),
        ),
      ],
      const SizedBox(height: 8),
      if (a.registrationNumber != null) InfoRow(label: l.registrationNumberLabel, value: a.registrationNumber, ltr: true),
      InfoRow(label: l.descriptionLabel, value: a.description),
      InfoRow(label: l.addressLabel, value: a.addressText),
      if (a.hasLocation)
        InfoRow(label: l.locationLabel, value: '${formatNumber(a.latitude!, 'en')}, ${formatNumber(a.longitude!, 'en')}', ltr: true),
      InfoRow(label: l.phoneLabel, value: a.phone, ltr: true),
      InfoRow(label: l.contactPersonLabel, value: a.contactPersonName),
      InfoRow(label: l.emailLabel, value: a.email, ltr: true),
      if (a.category?.isIndependent ?? false)
        InfoRow(label: l.participantsLabel, value: a.participantCount == null ? null : formatNumber(a.participantCount!, lang)),
      InfoRow(label: l.languageLabel, value: a.language.name == 'ar' ? l.languageArabic : l.languageEnglish),
      const SizedBox(height: 16),
      FilledButton.icon(key: const Key('edit-profile'), onPressed: () => context.go('/profile/edit'), icon: const Icon(Icons.edit_outlined), label: Text(l.editProfile)),
      if (a.category?.usesChangeRequest ?? false) ...[
        const SizedBox(height: 8),
        OutlinedButton(
          key: const Key('request-change'),
          onPressed: pending == null ? () => context.go('/profile/change') : null,
          child: Text(l.requestChange, textAlign: TextAlign.center),
        ),
        if (pending != null)
          Padding(padding: const EdgeInsets.only(top: 4), child: Text(l.requestPendingHint, textAlign: TextAlign.center, style: theme.textTheme.bodySmall)),
      ],
      const SizedBox(height: 8),
      OutlinedButton.icon(key: const Key('profile-logout'), onPressed: _logout, icon: const Icon(Icons.logout), label: Text(l.logout)),
    ];
  }
}
