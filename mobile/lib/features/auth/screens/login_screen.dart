import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/widgets/settings_sheet.dart';
import '../../../l10n/app_localizations.dart';
import '../providers/auth_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _submitting = false;
  bool _obscure = true;
  String? _errorCode;

  @override
  void initState() {
    super.initState();
    // Why the previous session ended (suspended, idle, …), shown once on arrival.
    final auth = ref.read(authControllerProvider);
    if (auth is SignedOut) _errorCode = auth.reasonCode;
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _errorCode = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).login(_email.text, _password.text);
      // The router moves on by role and status.
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorCode = e.code);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    String? required(String? v) => (v == null || v.trim().isEmpty) ? l.fieldRequired : null;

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
                      TextFormField(
                        key: const Key('email'),
                        controller: _email,
                        decoration: InputDecoration(labelText: l.emailLabel),
                        keyboardType: TextInputType.emailAddress,
                        textDirection: TextDirection.ltr, // emails read left to right in both languages
                        autofillHints: const [AutofillHints.email],
                        textInputAction: TextInputAction.next,
                        validator: required,
                        enabled: !_submitting,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        key: const Key('password'),
                        controller: _password,
                        decoration: InputDecoration(
                          labelText: l.passwordLabel,
                          suffixIcon: IconButton(
                            icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                            tooltip: _obscure ? l.showPassword : l.hidePassword,
                            onPressed: () => setState(() => _obscure = !_obscure),
                          ),
                        ),
                        obscureText: _obscure,
                        autofillHints: const [AutofillHints.password],
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _submit(),
                        validator: required,
                        enabled: !_submitting,
                      ),
                      if (_errorCode != null) ...[
                        const SizedBox(height: 16),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            errorMessage(l, _errorCode!),
                            key: const Key('login-error'),
                            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.error),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      FilledButton(
                        key: const Key('login-submit'),
                        onPressed: _submitting ? null : _submit,
                        child: _submitting
                            ? SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, semanticsLabel: l.loading),
                              )
                            : Text(l.loginButton),
                      ),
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
