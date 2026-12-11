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
import '../widgets/pick_fields.dart';

/// S6b — Request a name / registration-number change (Approved Business, Charity, School,
/// University). FR-OVAM-05.2, BR-OVAM-12, AC-OVAM-33/34.
class ChangeRequestScreen extends ConsumerStatefulWidget {
  const ChangeRequestScreen({super.key});

  @override
  ConsumerState<ChangeRequestScreen> createState() => _ChangeRequestScreenState();
}

class _ChangeRequestScreenState extends ConsumerState<ChangeRequestScreen> {
  final _form = GlobalKey<FormState>();
  final _kit = FormKit();
  final _name = TextEditingController();
  final _number = TextEditingController();
  PickedFile? _document;
  String? _documentError;
  Map<String, String> _server = {};
  String? _banner;
  bool _busy = false;

  late final Account _account = (ref.read(authControllerProvider) as SignedIn).account;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
    _number.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _number.dispose();
    _kit.dispose();
    super.dispose();
  }

  bool get _dirty => _name.text.isNotEmpty || _number.text.isNotEmpty || _document != null;

  /// BR-OVAM-12.2: at least one new value that differs from the current one.
  String? _nothingChanged() {
    final n = _name.text.trim();
    final r = _number.text.trim();
    final changes = (n.isNotEmpty && n != _account.name) || (r.isNotEmpty && r != _account.registrationNumber);
    return changes ? null : 'CHANGE_NOTHING_CHANGED';
  }

  Future<void> _submit() async {
    final l = AppLocalizations.of(context);
    final ok = _form.currentState!.validate();
    final numberChanges = _number.text.trim().isNotEmpty && _number.text.trim() != _account.registrationNumber;
    setState(() {
      _server = {};
      _banner = null;
      final nothing = _nothingChanged();
      if (nothing != null) _server['requested_name'] = nothing;
      _documentError = numberChanges && _document == null ? 'DOCUMENT_REQUIRED' : null;
    });
    if (!ok || _server.isNotEmpty || _documentError != null) {
      _kit.focusFirstError();
      return;
    }
    if (!await confirmDialog(context, message: l.submitRequestConfirm, action: l.submitRequest)) return;
    setState(() => _busy = true);
    try {
      await ref.read(ovamRepositoryProvider).submitChangeRequest(
            requestedName: _name.text,
            requestedRegistrationNumber: _number.text,
            document: _document,
          );
      await ref.read(authControllerProvider.notifier).refresh();
      if (!mounted) return;
      showToast(context, l.requestSubmitted);
      context.go('/profile');
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'CHANGE_REQUEST_PENDING') {
        showToast(context, apiErrorMessage(l, e));
        context.go('/profile');
        return;
      }
      setState(() {
        switch (e.code) {
          case 'VALIDATION_ERROR':
            for (final f in e.fields) {
              if (f.field == 'document') {
                _documentError = f.code;
              } else {
                _server[f.field] = f.code;
              }
            }
          case 'FILE_TOO_LARGE' || 'FILE_TYPE_NOT_ALLOWED':
            _documentError = e.code;
          default:
            _banner = apiErrorMessage(l, e);
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    String? server(String key, {int min = 0, int max = 0}) => _server[key] == null ? null : fieldMessage(l, _server[key]!, min: min, max: max);
    return UnsavedGuard(
      dirty: _dirty && !_busy,
      child: Scaffold(
        appBar: AppBar(title: Text(l.changeRequestTitle)),
        body: SafeArea(
          child: Form(
            key: _form,
            child: FormScroll(
              padding: const EdgeInsets.all(16),
              children: [
                if (_banner != null) ...[ErrorBanner(message: _banner!, onRetry: _submit), const SizedBox(height: 12)],
                InfoRow(label: l.currentNameLabel, value: _account.name),
                InfoRow(label: l.currentNumberLabel, value: _account.registrationNumber, ltr: true),
                const SizedBox(height: 12),
                AppTextField(
                  entry: _kit.field('requested_name'),
                  controller: _name,
                  label: l.newNameLabel,
                  maxLength: 100,
                  validator: (v) {
                    final code = Validators.optionalName(v);
                    return code == null ? null : fieldMessage(l, code, min: 2, max: 100);
                  },
                  serverError: server('requested_name', min: 2, max: 100),
                ),
                const SizedBox(height: 12),
                AppTextField(
                  entry: _kit.field('requested_registration_number'),
                  controller: _number,
                  label: l.newNumberLabel,
                  maxLength: 50,
                  forceLtr: true,
                  validator: (v) {
                    final code = Validators.optionalRegistrationNumber(v);
                    return code == null ? null : fieldMessage(l, code, min: 3, max: 50);
                  },
                  serverError: server('requested_registration_number', min: 3, max: 50),
                ),
                const SizedBox(height: 16),
                FilePickField(
                  label: l.documentLabel,
                  buttonLabel: l.attachDocument,
                  file: _document,
                  allowPdf: true,
                  errorCode: _documentError,
                  onChanged: (file) => setState(() {
                    _document = file;
                    _documentError = null;
                  }),
                ),
                const SizedBox(height: 16),
                Text(l.changeInfo, style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 24),
                BusyButton(key: const Key('submit-change'), label: l.submitRequest, busy: _busy, onPressed: _submit),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
