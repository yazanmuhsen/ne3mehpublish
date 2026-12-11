import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/ovam_providers.dart';

/// An organization's logo, loaded through the authenticated logo endpoint; the initial letter
/// while it loads, when there is none, or when it cannot be loaded.
class LogoAvatar extends ConsumerWidget {
  const LogoAvatar({super.key, required this.name, required this.logoUrl, this.radius = 24});

  final String name;
  final String? logoUrl;
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = logoUrl;
    final bytes = url == null ? null : ref.watch(logoBytesProvider(url)).value;
    if (bytes == null) return InitialAvatar(name: name, radius: radius);
    return Semantics(
      label: name,
      image: true,
      child: CircleAvatar(
        key: const Key('logo-image'),
        radius: radius,
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        backgroundImage: MemoryImage(bytes),
      ),
    );
  }
}

class InitialAvatar extends StatelessWidget {
  const InitialAvatar({super.key, required this.name, this.radius = 24});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: radius,
      backgroundColor: scheme.primaryContainer,
      child: Text(name.isEmpty ? '?' : name.characters.first, style: TextStyle(fontSize: radius * 0.8, color: scheme.onPrimaryContainer)),
    );
  }
}
