import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../l10n/digits.dart';

/// Shared form behavior from module 2.1 §4 (G1, G3, G7, G8, G10, G11, G12).

/// One registered field: its state key and focus node, so submit can focus the first error (G10).
class FieldEntry {
  FieldEntry(this.name) : key = GlobalKey<FormFieldState<Object?>>(debugLabel: name), focus = FocusNode(debugLabel: name);

  final String name;
  final GlobalKey<FormFieldState<Object?>> key;
  final FocusNode focus;
}

/// Keeps the fields of a form in screen order.
class FormKit {
  final List<FieldEntry> _fields = [];

  FieldEntry field(String name) =>
      _fields.where((f) => f.name == name).firstOrNull ?? (FieldEntry(name).._add(_fields));

  /// G10: after validate() fails, focus and scroll to the first invalid field.
  void focusFirstError() {
    for (final f in _fields) {
      final state = f.key.currentState;
      if (state != null && state.hasError) {
        f.focus.requestFocus();
        final ctx = f.key.currentContext;
        if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 250), alignment: 0.2);
        return;
      }
    }
  }

  void dispose() {
    for (final f in _fields) {
      f.focus.dispose();
    }
  }
}

extension on FieldEntry {
  void _add(List<FieldEntry> list) => list.add(this);
}

/// A text field with the module's rules: checked on blur (G10), trimmed on blur (G11),
/// a live counter from 80 % of the limit (G12), server field errors via [serverError].
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.entry,
    required this.controller,
    required this.label,
    this.validator,
    this.serverError,
    this.maxLength,
    this.keyboardType,
    this.textInputAction,
    this.obscure = false,
    this.normalizeDigitsInput = false,
    this.lowercase = false,
    this.maxLines = 1,
    this.hint,
    this.helper,
    this.forceLtr = false,
    this.onChanged,
    this.enabled = true,
    this.autofillHints,
  });

  final FieldEntry entry;
  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final String? serverError;
  final int? maxLength;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool obscure;
  final bool normalizeDigitsInput;
  final bool lowercase;
  final int maxLines;
  final String? hint;
  final String? helper;
  final bool forceLtr;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final Iterable<String>? autofillHints;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  bool _hidden = true;

  @override
  void initState() {
    super.initState();
    widget.entry.focus.addListener(_onFocus);
  }

  @override
  void dispose() {
    widget.entry.focus.removeListener(_onFocus);
    super.dispose();
  }

  void _onFocus() {
    if (widget.entry.focus.hasFocus || widget.obscure) return;
    final c = widget.controller;
    var v = c.text.trim();
    if (widget.lowercase) v = v.toLowerCase();
    if (v != c.text) c.text = v; // G11
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final max = widget.maxLength;
    return TextFormField(
      key: widget.entry.key,
      focusNode: widget.entry.focus,
      controller: widget.controller,
      enabled: widget.enabled,
      autovalidateMode: AutovalidateMode.onUnfocus,
      validator: widget.validator,
      forceErrorText: widget.serverError,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction ?? (widget.maxLines > 1 ? TextInputAction.newline : TextInputAction.next),
      obscureText: widget.obscure && _hidden,
      maxLines: widget.obscure ? 1 : widget.maxLines,
      minLines: 1,
      autofillHints: widget.autofillHints,
      textDirection: widget.forceLtr ? TextDirection.ltr : null,
      onChanged: widget.onChanged,
      inputFormatters: [
        if (widget.normalizeDigitsInput) const DigitNormalizingFormatter(),
        if (max != null) LengthLimitingTextInputFormatter(max + 50),
      ],
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.hint,
        helperText: widget.helper,
        helperMaxLines: 3,
        errorMaxLines: 3,
        suffixIcon: widget.obscure
            ? IconButton(
                icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                tooltip: _hidden ? l.showPassword : l.hidePassword,
                onPressed: () => setState(() => _hidden = !_hidden),
              )
            : null,
        // G12: the counter appears from 80 % of the limit.
        counterText: max != null && widget.controller.text.length >= (max * 0.8) ? '${widget.controller.text.length}/$max' : null,
      ),
    );
  }
}

/// A scrolling form body that keeps every field built. (A lazy ListView disposes fields that
/// scroll away, so Form.validate() would skip them and the first error could not be focused.)
class FormScroll extends StatelessWidget {
  const FormScroll({super.key, required this.children, this.padding = const EdgeInsets.all(16)});

  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: padding,
        physics: const AlwaysScrollableScrollPhysics(), // pull-to-refresh works on short content

        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );
}

/// G1: a primary button that shows a spinner and ignores taps while [busy].
class BusyButton extends StatelessWidget {
  const BusyButton({super.key, required this.label, required this.busy, required this.onPressed, this.icon, this.outlined = false});

  final String label;
  final bool busy;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final child = busy
        ? SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, semanticsLabel: l.loading))
        : Text(label);
    final onTap = busy ? null : onPressed;
    if (outlined) {
      return icon == null || busy
          ? OutlinedButton(onPressed: onTap, child: child)
          : OutlinedButton.icon(onPressed: onTap, icon: Icon(icon), label: child);
    }
    return icon == null || busy
        ? FilledButton(onPressed: onTap, child: child)
        : FilledButton.icon(onPressed: onTap, icon: Icon(icon), label: child);
  }
}

/// G3: a form-level or network error banner with an optional Retry.
class ErrorBanner extends StatelessWidget {
  const ErrorBanner({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('error-banner'),
        padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 4, 8),
        decoration: BoxDecoration(color: scheme.errorContainer, borderRadius: BorderRadius.circular(8)),
        // Retry sits under the message: beside it, a long label at 200% text has no room (NFR-USAB-04).
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.error_outline, color: scheme.onErrorContainer),
                const SizedBox(width: 8),
                Expanded(child: Text(message, style: TextStyle(color: scheme.onErrorContainer))),
              ],
            ),
            if (onRetry != null)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(key: const Key('banner-retry'), onPressed: onRetry, child: Text(l.retry)),
              ),
          ],
        ),
      ),
    );
  }
}

/// G2: a 3-second confirmation toast.
void showToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 3)));
}

/// G7: Cancel (default) + the action. Returns true when confirmed.
Future<bool> confirmDialog(BuildContext context, {required String message, required String action, Widget? extra}) async {
  final l = AppLocalizations.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(message),
        if (extra != null) ...[const SizedBox(height: 12), extra],
      ]),
      actions: [
        TextButton(key: const Key('dialog-cancel'), onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
        FilledButton(key: const Key('dialog-confirm'), onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
      ],
    ),
  );
  return ok ?? false;
}

/// G8: wraps a form; leaving with unsaved input asks "Discard changes?".
class UnsavedGuard extends StatelessWidget {
  const UnsavedGuard({super.key, required this.dirty, required this.child});

  final bool dirty;
  final Widget child;

  static Future<bool> ask(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(l.discardTitle),
        actions: [
          TextButton(key: const Key('keep-editing'), onPressed: () => Navigator.pop(ctx, false), child: Text(l.keepEditing)),
          FilledButton(key: const Key('discard'), onPressed: () => Navigator.pop(ctx, true), child: Text(l.discard)),
        ],
      ),
    );
    return discard ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await ask(context) && context.mounted) Navigator.of(context).pop();
      },
      child: child,
    );
  }
}

/// Loading / error / empty / data, the four states every screen handles (CLAUDE.md §8).
class StateView extends StatelessWidget {
  const StateView({super.key, required this.loading, this.error, this.onRetry, this.empty = false, this.emptyText, required this.child});

  final bool loading;
  final String? error;
  final VoidCallback? onRetry;
  final bool empty;
  final String? emptyText;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (loading) return Center(child: CircularProgressIndicator(semanticsLabel: l.loading));
    if (error != null) {
      return Center(child: Padding(padding: const EdgeInsets.all(24), child: ErrorBanner(message: error!, onRetry: onRetry)));
    }
    if (empty) {
      return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(emptyText ?? '', key: const Key('empty-state'), textAlign: TextAlign.center)));
    }
    return child;
  }
}

/// A labelled read-only value (profile, admin detail).
class InfoRow extends StatelessWidget {
  const InfoRow({super.key, required this.label, required this.value, this.ltr = false});

  final String label;
  final String? value;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 2),
        Text(value ?? '—', style: theme.textTheme.bodyLarge, textDirection: ltr ? TextDirection.ltr : null),
      ]),
    );
  }
}

/// A status chip or short value at the end of a list row. It never takes more than 40% of the row and
/// shrinks to fit, so a long Arabic label at 200% text cannot push the title out (NFR-USAB-04).
class TileTrailing extends StatelessWidget {
  const TileTrailing({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.4),
      child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerEnd, child: child),
    );
  }
}
