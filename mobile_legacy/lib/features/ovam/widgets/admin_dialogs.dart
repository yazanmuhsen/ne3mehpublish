import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/validation.dart';
import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../data/models.dart';

/// S10 — Reason dialog (reject, suspend, deactivate). Confirm is disabled while the trimmed
/// reason is empty; a spinner while the request runs; errors show inside the dialog (AC-OVAM-47).
/// [onConfirm] runs the request; the dialog returns true when it succeeded.
Future<bool> showReasonDialog(
  BuildContext context, {
  required String title,
  String? warning,
  required Future<void> Function(String reason) onConfirm,
  bool reasonRequired = true,
  String? confirmLabel,
}) async {
  final done = await showDialog<bool>(
    context: context,
    barrierDismissible: false, // never closes by tapping outside while its request runs (G7)
    builder: (_) => _ReasonDialog(title: title, warning: warning, onConfirm: onConfirm, reasonRequired: reasonRequired, confirmLabel: confirmLabel),
  );
  return done ?? false;
}

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({required this.title, required this.warning, required this.onConfirm, this.reasonRequired = true, this.confirmLabel});

  final String title;
  final String? warning;
  final Future<void> Function(String reason) onConfirm;
  /// False for an optional reason (e.g. cancelling an offer, FR-DCM-04): Confirm works with it blank.
  final bool reasonRequired;
  final String? confirmLabel;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _reason = TextEditingController();
  final _focus = FocusNode();
  bool _busy = false;
  bool _touched = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reason.addListener(() => setState(() {}));
    _focus.addListener(() {
      if (!_focus.hasFocus) setState(() => _touched = true); // checked on blur
    });
  }

  @override
  void dispose() {
    _reason.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onConfirm(_reason.text.trim());
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _error = e.code == 'VALIDATION_ERROR' && e.fieldCode('reason') != null
            ? fieldMessage(AppLocalizations.of(context), e.fieldCode('reason')!, max: 500)
            : apiErrorMessage(AppLocalizations.of(context), e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final code = widget.reasonRequired ? Validators.reason(_reason.text) : Validators.optionalReason(_reason.text);
    final showFieldError = _touched && code != null;
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (widget.warning != null) ...[Text(widget.warning!), const SizedBox(height: 12)],
          TextField(
            key: const Key('reason-field'),
            controller: _reason,
            focusNode: _focus,
            enabled: !_busy,
            minLines: 2,
            maxLines: 5,
            decoration: InputDecoration(
              labelText: widget.reasonRequired ? l.reasonLabel : l.reasonOptionalLabel,
              errorText: showFieldError ? fieldMessage(l, code, max: 500) : null,
              counterText: _reason.text.length >= 400 ? '${_reason.text.length}/500' : null,
            ),
          ),
          if (_error != null) ...[const SizedBox(height: 12), ErrorBanner(message: _error!)],
        ]),
      ),
      actions: [
        TextButton(key: const Key('reason-cancel'), onPressed: _busy ? null : () => Navigator.pop(context, false), child: Text(l.cancel)),
        BusyButton(key: const Key('reason-confirm'), label: widget.confirmLabel ?? l.confirm, busy: _busy, onPressed: code == null ? _confirm : null),
      ],
    );
  }
}

/// In-app viewer for a registration or change-request document: images inline, PDF via pdfrx.
class DocumentViewerScreen extends StatelessWidget {
  const DocumentViewerScreen({super.key, required this.file});

  final DownloadedFile file;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.documentTitle)),
      body: file.isPdf
          ? PdfViewer.data(file.bytes, sourceName: 'document.pdf')
          : InteractiveViewer(child: Center(child: Image.memory(file.bytes, key: const Key('document-image')))),
    );
  }
}

/// Downloads with a spinner and opens the viewer; errors show with Retry (S9 "View document").
class ViewDocumentButton extends StatefulWidget {
  const ViewDocumentButton({super.key, required this.load});

  final Future<DownloadedFile> Function() load;

  @override
  State<ViewDocumentButton> createState() => _ViewDocumentButtonState();
}

class _ViewDocumentButtonState extends State<ViewDocumentButton> {
  bool _busy = false;
  String? _error;

  Future<void> _open() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = await widget.load();
      if (mounted) await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DocumentViewerScreen(file: file)));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = apiErrorMessage(AppLocalizations.of(context), e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      BusyButton(key: const Key('view-document'), label: l.viewDocument, icon: Icons.description_outlined, outlined: true, busy: _busy, onPressed: _open),
      if (_error != null) ...[const SizedBox(height: 8), ErrorBanner(message: _error!, onRetry: _open)],
    ]);
  }
}
