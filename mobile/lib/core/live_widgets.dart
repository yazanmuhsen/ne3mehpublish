import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'backend.dart';
import 'theme.dart';
import 'widgets.dart';

/// Tag codes from the server -> the names [tagPills] knows.
List<String> tagNames(Object? tags) => [
      for (final t in (tags as List? ?? const []))
        switch ('${(t as Map)['code']}') {
          'VERIFIED' => 'Verified',
          'HIGHLY_RATED' => 'Highly Rated',
          'PREMIUM' => 'Premium',
          _ => 'Top Contributor',
        },
    ];

/// "★ 4.8" or "No ratings yet".
String ratingText(BuildContext c, Object? rating) {
  if (rating is! Map) return tr(c, 'No ratings yet', 'لا تقييمات بعد');
  return '★ ${rating['average']}';
}

final _files = <String, Future<Uint8List?>>{};

/// A picture kept on the server (logo, offer photo). Needs the session, so it
/// is fetched with the token instead of a plain image address.
Future<Uint8List?> serverImage(String url) => _files.putIfAbsent(url, () async {
      try {
        return Uint8List.fromList(await Backend.download(url));
      } catch (_) {
        return null;
      }
    });

void forgetServerImage(String? url) => _files.remove(url);

/// An organization's logo: its uploaded picture, or its initials on a colour.
class OrgLogo extends StatelessWidget {
  final double size;
  final String name;
  final String? url;
  const OrgLogo({super.key, required this.size, required this.name, this.url});

  @override
  Widget build(BuildContext context) {
    final fallback = LogoRing(size: size, initials: initialsOf(name));
    if (url == null) return fallback;
    return FutureBuilder<Uint8List?>(
      future: serverImage(url!),
      builder: (context, s) => s.data == null
          ? fallback
          : ClipRRect(
              borderRadius: BorderRadius.circular(size * 0.24),
              child: Image.memory(s.data!, width: size, height: size, fit: BoxFit.cover),
            ),
    );
  }
}
