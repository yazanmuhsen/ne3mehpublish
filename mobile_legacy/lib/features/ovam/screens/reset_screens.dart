import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/validation.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../providers/ovam_providers.dart';

/// S4a — Request a reset link. Same answer whether the email is registered (BR-OVAM-05.5).
class ResetRequestScreen extends ConsumerStatefulWidget {
  const ResetRequestScreen({super.key});

  @override
  ConsumerState<ResetRequestScreen> createState() => _ResetRequestScreenState();
}

class _ResetRequestScreenState extends ConsumerState<ResetRequestScreen> {
  final _form = GlobalKey<FormState>();
  final _kit = FormKit();
  final _email = TextEditingController();
  bool _busy = false;
  bool _sent = false;
  String? _banner;
  String? _serverField;

  @override
  void dispose() {
    _email.dispose();
    _kit.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) {
      _kit.focusFirstError();
      return;
    }
    setState(() {
      _busy = true;
      _banner = null;
      _serverField = null;
    });
    try {
      await ref.read(ovamRepositoryProvider).requestPasswordReset(_email.text.trim().toLowerCase());
      if (mounted) setState(() => _sent = true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.code == 'VALIDATION_ERROR') {
          _serverField = e.fieldCode('email');
        } else {
          _banner = apiErrorMessage(AppLocalizations.of(context), e);
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.resetRequestTitle), leading: BackButton(onPressed: () => context.go('/login'))),
      body: SafeArea(
        child: FormScroll(
          padding: const EdgeInsets.all(24),
          children: [
            if (_sent) ...[
              Text(l.resetSentMessage, key: const Key('reset-sent'), style: Theme.of(context).textTheme.bodyLarge),
              const SizedBox(height: 24),
              FilledButton(onPressed: () => context.go('/login'), child: Text(l.backToLogin)),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: () => setState(() => _sent = false), child: Text(l.sendAgain)),
              const SizedBox(height: 8),
              TextButton(onPressed: () => context.go('/reset/confirm'), child: Text(l.setNewPasswordTitle)),
            ] else
              Form(
                key: _form,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (_banner != null) ...[ErrorBanner(message: _banner!, onRetry: _send), const SizedBox(height: 12)],
                  AppTextField(
                    entry: _kit.field('email'),
                    controller: _email,
                    label: l.emailLabel,
                    keyboardType: TextInputType.emailAddress,
                    lowercase: true,
                    forceLtr: true,
                    validator: (v) => Validators.email(v) == null ? null : fieldMessage(l, Validators.email(v)!),
                    serverError: _serverField == null ? null : fieldMessage(l, _serverField!),
                  ),
                  const SizedBox(height: 24),
                  BusyButton(key: const Key('send-reset'), label: l.sendResetLink, busy: _busy, onPressed: _send),
                ]),
              ),
          ],
        ),
      ),
    );
  }
}

/// S4b — Set a new password with the token from the link (deep link `ne3meh://reset?token=`).
/// The token field is filled from the link; it can also be pasted (Q-14). Never logs anyone in.
class ResetConfirmScreen extends ConsumerStatefulWidget {
  const ResetConfirmScreen({super.key, this.token});

  final String? token;

  @override
  ConsumerState<ResetConfirmScreen> createState() => _ResetConfirmScreenState();
}

class _ResetConfirmScreenState extends ConsumerState<ResetConfirmScreen> {
  final _form = GlobalKey<FormState>();
  final _kit = FormKit();
  late final _token = TextEditingController(text: widget.token);
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _invalidToken = false;
  String? _banner;
  String? _passwordServer;

  @override
  void dispose() {
    _token.dispose();
    _password.dispose();
    _confirm.dispose();
    _kit.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) {
      _kit.focusFirstError();
      return;
    }
    setState(() {
      _busy = true;
      _banner = null;
      _invalidToken = false;
      _passwordServer = null;
    });
    try {
      await ref.read(ovamRepositoryProvider).confirmPasswordReset(_token.text.trim(), _password.text);
      if (!mounted) return;
      showToast(context, AppLocalizations.of(context).passwordUpdated);
      context.go('/login');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        switch (e.code) {
          case 'INVALID_OR_EXPIRED_TOKEN':
            _invalidToken = true;
          case 'VALIDATION_ERROR':
            _passwordServer = e.fieldCode('new_password');
          default:
            _banner = apiErrorMessage(AppLocalizations.of(context), e);
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.setNewPasswordTitle), leading: BackButton(onPressed: () => context.go('/login'))),
      body: SafeArea(
        child: Form(
          key: _form,
          child: FormScroll(
            padding: const EdgeInsets.all(24),
            children: [
              if (_invalidToken) ...[
                ErrorBanner(key: const Key('invalid-token'), message: l.errorInvalidOrExpiredToken),
                TextButton(onPressed: () => context.go('/reset'), child: Text(l.requestNewLink)),
                const SizedBox(height: 12),
              ],
              if (_banner != null) ...[ErrorBanner(message: _banner!, onRetry: _submit), const SizedBox(height: 12)],
              AppTextField(
                entry: _kit.field('token'),
                controller: _token,
                label: l.resetCodeLabel,
                helper: l.resetCodeHint,
                forceLtr: true,
                validator: (v) => (v ?? '').trim().isEmpty ? l.fieldRequired : null,
              ),
              const SizedBox(height: 12),
              AppTextField(
                entry: _kit.field('new_password'),
                controller: _password,
                label: l.newPasswordLabel,
                obscure: true,
                helper: l.passwordHint,
                validator: (v) => Validators.password(v) == null ? null : fieldMessage(l, Validators.password(v)!),
                serverError: _passwordServer == null ? null : fieldMessage(l, _passwordServer!),
              ),
              const SizedBox(height: 12),
              AppTextField(
                entry: _kit.field('confirm'),
                controller: _confirm,
                label: l.confirmNewPasswordLabel,
                obscure: true,
                textInputAction: TextInputAction.done,
                validator: (v) {
                  final code = Validators.confirmPassword(v, _password.text);
                  return code == null ? null : fieldMessage(l, code);
                },
              ),
              const SizedBox(height: 24),
              BusyButton(key: const Key('set-password'), label: l.setNewPasswordButton, busy: _busy, onPressed: _submit),
            ],
          ),
        ),
      ),
    );
  }
}
