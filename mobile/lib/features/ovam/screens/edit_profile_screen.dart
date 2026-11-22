import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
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

/// S6a — Edit profile (Approved) or "Edit and resubmit" (Rejected). FR-OVAM-05.1, 02.4.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key, required this.resubmitMode});

  final bool resubmitMode;

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _kit = FormKit();
  late Account _original; // the saved values; a patch sends only what differs from them
  late final Map<String, TextEditingController> _c;
  late Category _category;
  GeoPoint? _location;
  PickedFile? _logo;
  PickedFile? _document;
  Map<String, String> _server = {};
  String? _locationError;
  String? _documentError;
  String? _logoError;
  String? _banner;
  bool _busy = false;

  // Resubmit: after a failure the next tap continues from the failed step. A saved patch moves
  // [_original] forward, so it is not sent again; an uploaded document is remembered here.
  bool _documentDone = false;

  @override
  void initState() {
    super.initState();
    final auth = ref.read(authControllerProvider);
    _original = (auth as SignedIn).account;
    final a = _original;
    _category = a.category ?? Category.business;
    _location = a.hasLocation ? GeoPoint(a.latitude!, a.longitude!) : null;
    _c = {
      'name': TextEditingController(text: a.name),
      'registration_number': TextEditingController(text: a.registrationNumber),
      'description': TextEditingController(text: a.description),
      'address_text': TextEditingController(text: a.addressText),
      'phone': TextEditingController(text: a.phone),
      'contact_person_name': TextEditingController(text: a.contactPersonName),
      'participant_count': TextEditingController(text: a.participantCount?.toString()),
    };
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

  bool get _independent => _category.isIndependent;
  bool get _rejected => widget.resubmitMode;

  /// Only changed fields are sent (endpoint 7, partial update; null clears).
  ProfilePatch _patch() {
    final a = _original;
    final p = <String, Object?>{};
    void text(String key, String? original, {bool nullable = false}) {
      final v = _c[key]!.text.trim();
      if (v != (original ?? '')) p[key] = (v.isEmpty && nullable) ? null : v;
    }

    text('description', a.description, nullable: true);
    text('address_text', a.addressText);
    text('contact_person_name', a.contactPersonName);
    final phone = Validators.normalizePhone(_c['phone']!.text);
    if (phone != (a.phone ?? '')) p['phone'] = phone;
    if (_location?.latitude != a.latitude || _location?.longitude != a.longitude) {
      p['latitude'] = _location?.latitude;
      p['longitude'] = _location?.longitude;
    }
    if (_rejected || _independent) text('name', a.name);
    if (_independent) {
      final n = int.tryParse(Validators.normalizePhone(_c['participant_count']!.text));
      if (n != a.participantCount) p['participant_count'] = n;
    }
    if (_rejected) {
      if (_category != a.category) p['category'] = _category.api;
      if (_category.needsRegistration) text('registration_number', a.registrationNumber);
    }
    return ProfilePatch(p);
  }

  bool get _dirty => !_patch().isEmpty || _logo != null || _document != null;

  void _setCategory(Category c) => setState(() {
        _category = c;
        if (!c.needsRegistration) {
          _c['registration_number']!.clear();
          _document = null;
        }
        if (!c.isIndependent) _c['participant_count']!.clear();
        if (!c.needsLocation) _locationError = null;
      });

  String? _v(String? code, {int min = 0, int max = 0}) => code == null ? null : fieldMessage(AppLocalizations.of(context), code, min: min, max: max);

  Future<void> _submit() async {
    final l = AppLocalizations.of(context);
    final ok = _form.currentState!.validate();
    setState(() {
      _server = {};
      _banner = null;
      _locationError = Validators.location(_location?.latitude, _location?.longitude, required: _category.needsLocation);
      _documentError = _rejected && _category.needsRegistration && _document == null && !(_original.hasDocument && _category == _original.category)
          ? 'DOCUMENT_REQUIRED'
          : null;
    });
    if (!ok || _locationError != null || _documentError != null) {
      _kit.focusFirstError();
      return;
    }
    setState(() => _busy = true);
    final repo = ref.read(ovamRepositoryProvider);
    try {
      final patch = _patch();
      if (!patch.isEmpty) _original = await repo.updateProfile(patch);
      if (_logo != null) {
        await repo.uploadLogo(_logo!);
        _logo = null;
      }
      if (_rejected) {
        if (!_documentDone && _document != null) await repo.uploadDocument(_document!);
        _documentDone = true;
        final updated = await repo.resubmit();
        await ref.read(authControllerProvider.notifier).signedIn(updated); // → S5 (Pending)
        if (mounted) showToast(context, l.resubmitted);
      } else {
        await ref.read(authControllerProvider.notifier).refresh();
        if (!mounted) return;
        showToast(context, l.profileUpdated);
        context.go('/profile');
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'NOT_EDITABLE_IN_STATUS') {
        await ref.read(authControllerProvider.notifier).refresh(); // → S5
        return;
      }
      setState(() {
        switch (e.code) {
          case 'VALIDATION_ERROR' || 'USE_CHANGE_REQUEST' || 'FIELD_NOT_EDITABLE':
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
            if (e.fields.isEmpty) _banner = apiErrorMessage(l, e);
          case 'FILE_TOO_LARGE' || 'FILE_TYPE_NOT_ALLOWED':
            if (_logo != null) {
              _logoError = e.code;
            } else {
              _documentError = e.code;
            }
          default:
            _banner = apiErrorMessage(l, e);
        }
      });
      _kit.focusFirstError();
    } finally {
      if (mounted) setState(() => _busy = false);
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
        appBar: AppBar(title: Text(_rejected ? l.editAndResubmit : l.editProfile)),
        body: SafeArea(
          child: Form(
            key: _form,
            child: FormScroll(
              padding: const EdgeInsets.all(16),
              children: [
                if (_banner != null) ...[ErrorBanner(message: _banner!, onRetry: _submit), const SizedBox(height: 12)],
                FilePickField(
                  label: l.changeLogo,
                  buttonLabel: l.changeLogo,
                  file: _logo,
                  allowPdf: false,
                  errorCode: _logoError,
                  onChanged: (file) => setState(() {
                    _logo = file;
                    _logoError = null;
                  }),
                ),
                if (_rejected) ...[
                  const SizedBox(height: 16),
                  Text(l.categoryLabel, style: Theme.of(context).textTheme.titleSmall),
                  RadioGroup<Category>(
                    groupValue: _category,
                    onChanged: (c) => c == null ? null : _setCategory(c),
                    child: Column(children: [
                      for (final c in Category.values)
                        RadioListTile<Category>(key: Key('category-${c.api}'), value: c, title: Text(l.category(c)), contentPadding: EdgeInsets.zero),
                    ]),
                  ),
                ],
                if (_rejected || _independent) ...[
                  const SizedBox(height: 12),
                  AppTextField(
                    entry: f('name'),
                    controller: _c['name']!,
                    label: _independent ? l.nameLabelIndependent : l.nameLabelOrg,
                    maxLength: 100,
                    validator: (v) => _v(Validators.name(v), min: 2, max: 100),
                    serverError: server('name', min: 2, max: 100),
                  ),
                ],
                if (_rejected && _category.needsRegistration) ...[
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
                  entry: f('description'),
                  controller: _c['description']!,
                  label: l.descriptionLabel,
                  maxLength: 500,
                  maxLines: 4,
                  validator: (v) => _v(Validators.description(v), max: 500),
                  serverError: server('description', max: 500),
                ),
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
                  entry: f('phone'),
                  controller: _c['phone']!,
                  label: l.phoneLabel,
                  keyboardType: TextInputType.phone,
                  normalizeDigitsInput: true,
                  forceLtr: true,
                  validator: (v) => _v(Validators.phone(v)),
                  serverError: server('phone'),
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
                if (_independent) ...[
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
                if (_rejected && _category.needsRegistration) ...[
                  const SizedBox(height: 16),
                  FilePickField(
                    label: l.documentLabel,
                    buttonLabel: l.replaceDocument,
                    file: _document,
                    allowPdf: true,
                    errorCode: _documentError,
                    onChanged: (file) => setState(() {
                      _document = file;
                      _documentError = null;
                      _documentDone = false;
                    }),
                  ),
                ],
                const SizedBox(height: 24),
                BusyButton(
                  key: const Key('profile-submit'),
                  label: _rejected ? l.resubmitForReview : l.save,
                  busy: _busy,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
