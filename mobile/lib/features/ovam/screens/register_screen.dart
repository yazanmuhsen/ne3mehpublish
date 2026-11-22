import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/language.dart';
import '../../../core/validation.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/data/models.dart';
import '../../auth/providers/auth_controller.dart';
import '../data/models.dart';
import '../providers/ovam_providers.dart';
import '../providers/pickers.dart';
import '../widgets/labels.dart';
import '../widgets/pick_fields.dart';

/// S2 — Register (visitor). FR-OVAM-01, BR-OVAM-01/04, AC-OVAM-02..06, 42–46.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _kit = FormKit();
  final _c = <String, TextEditingController>{
    for (final k in ['name', 'registration_number', 'address_text', 'contact_person_name', 'email', 'phone', 'participant_count', 'password', 'confirm'])
      k: TextEditingController(),
  };

  Category _category = Category.business;
  GeoPoint? _location;
  PickedFile? _document;
  Map<String, String> _server = {};
  String? _locationError;
  String? _documentError;
  String? _banner;
  bool _emailTaken = false;
  bool _busy = false;

  bool get _dirty => _c.values.any((c) => c.text.isNotEmpty) || _location != null || _document != null;

  @override
  void initState() {
    super.initState();
    for (final c in _c.values) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    _kit.dispose();
    super.dispose();
  }

  /// AC-OVAM-46: hidden fields are cleared; shared fields keep their values.
  void _setCategory(Category c) {
    setState(() {
      _category = c;
      if (!c.needsRegistration) {
        _c['registration_number']!.clear();
        _document = null;
        _documentError = null;
      }
      if (!c.isIndependent) _c['participant_count']!.clear();
      if (!c.needsLocation) _locationError = null;
      _server = {};
    });
  }

  String? _v(String? code, {int min = 0, int max = 0}) => code == null ? null : fieldMessage(AppLocalizations.of(context), code, min: min, max: max);

  Future<void> _submit() async {
    final formOk = _form.currentState!.validate();
    setState(() {
      _server = {};
      _banner = null;
      _emailTaken = false;
      _locationError = Validators.location(_location?.latitude, _location?.longitude, required: _category.needsLocation);
      _documentError = _category.needsRegistration && _document == null ? 'DOCUMENT_REQUIRED' : null;
    });
    if (!formOk || _locationError != null || _documentError != null) {
      _kit.focusFirstError(); // G10: nothing is sent
      return;
    }
    setState(() => _busy = true);
    try {
      final account = await ref.read(ovamRepositoryProvider).register(RegistrationInput(
        category: _category,
        name: _c['name']!.text,
        registrationNumber: _category.needsRegistration ? _c['registration_number']!.text : null,
        addressText: _c['address_text']!.text,
        latitude: _location?.latitude,
        longitude: _location?.longitude,
        contactPersonName: _c['contact_person_name']!.text,
        email: _c['email']!.text.trim().toLowerCase(),
        phone: Validators.normalizePhone(_c['phone']!.text),
        password: _c['password']!.text,
        language: ref.read(languageProvider), // BR-OVAM-04: the language chosen when registering
        participantCount: _category.isIndependent ? int.tryParse(Validators.normalizePhone(_c['participant_count']!.text)) : null,
        document: _category.needsRegistration ? _document : null,
      ));
      // 201: the token is kept; S5 replaces S2 (router follows the Pending account).
      await ref.read(authControllerProvider.notifier).signedIn(account);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _applyError(e));
      _kit.focusFirstError();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _applyError(ApiException e) {
    final l = AppLocalizations.of(context);
    switch (e.code) {
      case 'EMAIL_TAKEN':
        _emailTaken = true; // AC-OVAM-42: the retry after a lost response lands here too
        _server = {'email': 'EMAIL_TAKEN'};
      case 'VALIDATION_ERROR':
        for (final f in e.fields) {
          switch (f.field) {
            case 'latitude' || 'longitude':
              _locationError = f.code;
            case 'document':
              _documentError = f.code;
            default:
              _server[f.field] = f.code;
          }
        }
      case 'FILE_TOO_LARGE' || 'FILE_TYPE_NOT_ALLOWED':
        _documentError = e.code;
      default:
        _banner = apiErrorMessage(l, e); // network/server: data and file are kept (G3)
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final f = _kit.field;
    String? server(String key, {int min = 0, int max = 0}) => _server[key] == null ? null : fieldMessage(l, _server[key]!, min: min, max: max);

    return UnsavedGuard(
      dirty: _dirty && !_busy,
      child: Scaffold(
        appBar: AppBar(title: Text(l.registerTitle)),
        body: SafeArea(
          child: Form(
            key: _form,
            child: FormScroll(
              padding: const EdgeInsets.all(16),
              children: [
                if (_banner != null) ...[ErrorBanner(message: _banner!, onRetry: _submit), const SizedBox(height: 12)],
                Text(l.categoryLabel, style: Theme.of(context).textTheme.titleSmall),
                RadioGroup<Category>(
                  groupValue: _category,
                  onChanged: (c) => c == null ? null : _setCategory(c),
                  child: Column(children: [
                    for (final c in Category.values)
                      RadioListTile<Category>(key: Key('category-${c.api}'), value: c, title: Text(l.category(c)), contentPadding: EdgeInsets.zero),
                  ]),
                ),
                const SizedBox(height: 8),
                AppTextField(
                  entry: f('name'),
                  controller: _c['name']!,
                  label: _category.isIndependent ? l.nameLabelIndependent : l.nameLabelOrg,
                  maxLength: 100,
                  validator: (v) => _v(Validators.name(v), min: 2, max: 100),
                  serverError: server('name', min: 2, max: 100),
                ),
                if (_category.needsRegistration) ...[
                  const SizedBox(height: 12),
                  AppTextField(
                    entry: f('registration_number'),
                    controller: _c['registration_number']!,
                    label: l.registrationNumberLabel,
                    maxLength: 50,
                    forceLtr: true,
                    validator: (v) => _v(Validators.registrationNumber(v), min: 3, max: 50),
                    serverError: server('registration_number', min: 3, max: 50),
                  ),
                ],
                const SizedBox(height: 12),
                AppTextField(
                  entry: f('address_text'),
                  controller: _c['address_text']!,
                  label: l.addressLabel,
                  maxLength: 200,
                  validator: (v) => _v(Validators.address(v), max: 200),
                  serverError: server('address_text', max: 200),
                ),
                const SizedBox(height: 12),
                LocationPickField(
                  label: _category.needsLocation ? l.locationLabel : l.locationOptionalLabel,
                  value: _location,
                  errorCode: _locationError,
                  onChanged: (p) => setState(() {
                    _location = p;
                    _locationError = null;
                  }),
                ),
                const SizedBox(height: 12),
                AppTextField(
                  entry: f('contact_person_name'),
                  controller: _c['contact_person_name']!,
                  label: l.contactPersonLabel,
                  maxLength: 100,
                  validator: (v) => _v(Validators.contactPerson(v), min: 2, max: 100),
                  serverError: server('contact_person_name', min: 2, max: 100),
                ),
                const SizedBox(height: 12),
                AppTextField(
                  entry: f('email'),
                  controller: _c['email']!,
                  label: l.emailLabel,
                  keyboardType: TextInputType.emailAddress,
                  lowercase: true,
                  forceLtr: true,
                  autofillHints: const [AutofillHints.email],
                  validator: (v) => _v(Validators.email(v)),
                  serverError: server('email'),
                ),
                if (_emailTaken)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      key: const Key('login-instead'),
                      onPressed: () => context.go(Uri(path: '/login', queryParameters: {'email': _c['email']!.text.trim()}).toString()),
                      child: Text(l.logInInstead),
                    ),
                  ),
                const SizedBox(height: 12),
                AppTextField(
                  entry: f('phone'),
                  controller: _c['phone']!,
                  label: l.phoneLabel,
                  keyboardType: TextInputType.phone,
                  normalizeDigitsInput: true,
                  forceLtr: true,
                  validator: (v) => _v(Validators.phone(v)),
                  serverError: server('phone'),
                ),
                if (_category.needsRegistration) ...[
                  const SizedBox(height: 16),
                  FilePickField(
                    label: l.documentLabel,
                    buttonLabel: l.attachDocument,
                    file: _document,
                    allowPdf: true,
                    required: true,
                    errorCode: _documentError,
                    onChanged: (file) => setState(() {
                      _document = file;
                      _documentError = null;
                    }),
                  ),
                ],
                if (_category.isIndependent) ...[
                  const SizedBox(height: 12),
                  AppTextField(
                    entry: f('participant_count'),
                    controller: _c['participant_count']!,
                    label: l.participantsLabel,
                    keyboardType: TextInputType.number,
                    normalizeDigitsInput: true,
                    validator: (v) => _v(Validators.participants(v)),
                    serverError: server('participant_count'),
                  ),
                ],
                const SizedBox(height: 12),
                AppTextField(
                  entry: f('password'),
                  controller: _c['password']!,
                  label: l.passwordLabel,
                  obscure: true,
                  helper: l.passwordHint,
                  autofillHints: const [AutofillHints.newPassword],
                  validator: (v) => _v(Validators.password(v)),
                  serverError: server('password'),
                ),
                const SizedBox(height: 12),
                AppTextField(
                  entry: f('confirm'),
                  controller: _c['confirm']!,
                  label: l.confirmPasswordLabel,
                  obscure: true,
                  textInputAction: TextInputAction.done,
                  validator: (v) => _v(Validators.confirmPassword(v, _c['password']!.text)),
                ),
                const SizedBox(height: 24),
                BusyButton(key: const Key('register-submit'), label: l.registerButton, busy: _busy, onPressed: _submit),
                const SizedBox(height: 8),
                TextButton(onPressed: () => context.go('/login'), child: Text(l.alreadyHaveAccount)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
