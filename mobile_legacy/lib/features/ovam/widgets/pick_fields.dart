import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/error_messages.dart';
import '../../../core/l10n/formatters.dart';
import '../../../core/validation.dart';
import '../../../l10n/app_localizations.dart';
import '../data/models.dart';
import '../providers/pickers.dart';

/// "Attach document" / "Change logo" with name, size, Remove, and the error under it.
/// The file is checked at once (type from content, ≤ 5 MB); a bad file is not attached (S2).
class FilePickField extends ConsumerStatefulWidget {
  const FilePickField({
    super.key,
    required this.label,
    required this.buttonLabel,
    required this.file,
    required this.onChanged,
    required this.allowPdf,
    this.errorCode,
    this.required = false,
  });

  final String label;
  final String buttonLabel;
  final PickedFile? file;
  final ValueChanged<PickedFile?> onChanged;
  final bool allowPdf;
  final String? errorCode;
  final bool required;

  @override
  ConsumerState<FilePickField> createState() => _FilePickFieldState();
}

class _FilePickFieldState extends ConsumerState<FilePickField> {
  String? _localError;

  Future<void> _pick() async {
    final picked = await ref.read(filePickerProvider)(allowPdf: widget.allowPdf);
    if (picked == null) return;
    final code = FileRules.check(picked.bytes, allowPdf: widget.allowPdf);
    setState(() => _localError = code);
    if (code == null) widget.onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final code = _localError ?? widget.errorCode;
    final types = widget.allowPdf ? 'PDF, JPG, PNG' : 'JPG, PNG';
    final f = widget.file;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(widget.label, style: theme.textTheme.titleSmall),
      const SizedBox(height: 6),
      if (f == null)
        OutlinedButton.icon(
          key: Key('pick-${widget.label}'),
          onPressed: _pick,
          icon: const Icon(Icons.attach_file),
          label: Text(widget.buttonLabel),
        )
      else
        Row(children: [
          const Icon(Icons.insert_drive_file_outlined),
          const SizedBox(width: 8),
          Expanded(
            child: Text('${f.name} · ${formatNumber((f.size / 1024).ceil(), Localizations.localeOf(context).languageCode)} KB',
                overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr),
          ),
          TextButton(
            onPressed: () {
              setState(() => _localError = null);
              widget.onChanged(null);
            },
            child: Text(l.removeFile),
          ),
        ]),
      if (code != null)
        Padding(
          padding: const EdgeInsetsDirectional.only(top: 4, start: 12),
          child: Text(fieldMessage(l, code, types: types), style: TextStyle(color: theme.colorScheme.error), key: Key('error-${widget.label}')),
        ),
    ]);
  }
}

/// "Choose on map" → S2-M, then "Location selected ✓", with the field error under it.
class LocationPickField extends ConsumerWidget {
  const LocationPickField({super.key, required this.label, required this.value, required this.onChanged, this.errorCode});

  final String label;
  final GeoPoint? value;
  final ValueChanged<GeoPoint?> onChanged;
  final String? errorCode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: theme.textTheme.titleSmall),
      const SizedBox(height: 6),
      OutlinedButton.icon(
        key: const Key('choose-on-map'),
        onPressed: () async {
          final p = await ref.read(locationPickerProvider)(context, value);
          if (p != null) onChanged(p);
        },
        icon: const Icon(Icons.map_outlined),
        label: Text(value == null ? l.chooseOnMap : l.locationSelected),
      ),
      if (errorCode != null)
        Padding(
          padding: const EdgeInsetsDirectional.only(top: 4, start: 12),
          child: Text(fieldMessage(l, errorCode!), style: TextStyle(color: theme.colorScheme.error), key: const Key('error-location')),
        ),
    ]);
  }
}
