import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/config.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/validation.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../core/widgets/settings_sheet.dart';
import '../../../l10n/app_localizations.dart';
import '../providers/auth_controller.dart';

/// S3 — Log in (module 2.1 §4). FR-OVAM-04.1/04.2/04.6, AC-OVAM-14..16, 20.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.initialEmail});

  final String? initialEmail;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _kit = FormKit();
  late final _email = TextEditingController(text: widget.initialEmail);
  final _password = TextEditingController();
  bool _submitting = false;
  ApiException? _error;
  String? _reasonCode;
  DateTime? _lockedUntil;
  Timer? _unlockTimer;

  @override
  void initState() {
    super.initState();
    // Why the previous session ended (suspended, idle, …), shown once on arrival (G5, G6).
    final auth = ref.read(authControllerProvider);
    if (auth is SignedOut) _reasonCode = auth.reasonCode;
  }

  @override
  void dispose() {
    _unlockTimer?.cancel();
    _email.dispose();
    _password.dispose();
    _kit.dispose();
    super.dispose();
  }

  bool get _locked => _lockedUntil != null && _lockedUntil!.isAfter(DateTime.now());

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) {
      _kit.focusFirstError();
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
      _reasonCode = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).login(_email.text.trim().toLowerCase(), _password.text);
      // The router moves on by role and status.
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        if (e.code == 'INVALID_CREDENTIALS') _password.clear(); // email kept, password cleared
        if (e.code == 'ACCOUNT_LOCKED' && e.lockedUntil != null) {
          // The button stays disabled until locked_until (the backend still enforces it).
          _lockedUntil = e.lockedUntil;
          _unlockTimer?.cancel();
          _unlockTimer = Timer(_lockedUntil!.difference(DateTime.now()) + const Duration(seconds: 1), () {
            if (mounted) setState(() => _lockedUntil = null);
          });
        }
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _enterDemo(String email) {
    _email.text = email;
    _password.text = demoPassword;
    _submit();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final message = _error != null ? apiErrorMessage(l, _error!) : (_reasonCode != null ? errorMessage(l, _reasonCode!) : null);

    return Scaffold(
      appBar: AppBar(
        title: Text(l.loginTitle),
        leading: BackButton(onPressed: () => context.go('/welcome')),
        actions: const [SettingsButton()],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _form,
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (message != null) ...[
                        ErrorBanner(
                          key: const Key('login-error'),
                          message: message,
                          onRetry: _error?.code == ApiException.networkError ? _submit : null,
                        ),
                        const SizedBox(height: 16),
                      ],
                      AppTextField(
                        key: const Key('email'),
                        entry: _kit.field('email'),
                        controller: _email,
                        label: l.emailLabel,
                        keyboardType: TextInputType.emailAddress,
                        lowercase: true,
                        forceLtr: true, // emails read left to right in both languages
                        autofillHints: const [AutofillHints.email],
                        enabled: !_submitting,
                        validator: (v) {
                          final code = Validators.email(v);
                          return code == null ? null : fieldMessage(l, code);
                        },
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        key: const Key('password'),
                        entry: _kit.field('password'),
                        controller: _password,
                        label: l.passwordLabel,
                        obscure: true,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.password],
                        enabled: !_submitting,
                        // No strength rules at login (S3).
                        validator: (v) => (v ?? '').isEmpty ? l.fieldRequired : null,
                      ),
                      const SizedBox(height: 24),
                      BusyButton(
                        key: const Key('login-submit'),
                        label: l.loginButton,
                        busy: _submitting,
                        onPressed: _locked ? null : _submit,
                      ),
                      const SizedBox(height: 8),
                      TextButton(key: const Key('forgot-password'), onPressed: () => context.push('/reset'), child: Text(l.forgotPassword)),
                      TextButton(key: const Key('login-register'), onPressed: () => context.push('/register'), child: Text(l.noAccountRegister)),
                      // Demo build only (USE_MOCK=true): one tap enters a sample account. Never part of the real app.
                      if (AppConfig.useMock) _DemoAccounts(enabled: !_submitting, onPick: _enterDemo),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The password of every sample account of the demo build (the mock backend's development password).
const demoPassword = 'Ne3meh-dev-2026';

/// Demo build only: the sample accounts, one per role and status, as one-tap entries.
class _DemoAccounts extends StatelessWidget {
  const _DemoAccounts({required this.enabled, required this.onPick});

  final bool enabled;
  final void Function(String email) onPick;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final accounts = <(String, String, IconData)>[
      ('donator@ne3meh.test', l.homeDonatorTitle, Icons.storefront_outlined),
      ('receiver@ne3meh.test', l.homeReceiverTitle, Icons.volunteer_activism_outlined),
      ('school@ne3meh.test', l.categorySchool, Icons.school_outlined),
      ('volunteer@ne3meh.test', l.demoAccountVolunteerGroup, Icons.groups_outlined),
      ('admin@ne3meh.test', l.homeAdminTitle, Icons.admin_panel_settings_outlined),
      ('pending@ne3meh.test', l.statusPending, Icons.hourglass_empty),
      ('rejected@ne3meh.test', l.statusRejected, Icons.block),
    ];
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 24),
      child: Column(
        key: const Key('demo-accounts'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(),
          const SizedBox(height: 8),
          Text(l.demoAccountsTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(l.demoAccountsHint, style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (email, label, icon) in accounts)
                ActionChip(
                  key: Key('demo-$email'),
                  avatar: Icon(icon, size: 18),
                  label: Text(label),
                  onPressed: enabled ? () => onPick(email) : null,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
