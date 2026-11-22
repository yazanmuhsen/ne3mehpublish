import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/config.dart';
import '../../../core/storage/token_store.dart';
import '../../auth/providers/auth_controller.dart';
import '../data/api_ovam_repository.dart';
import '../data/mock_ovam_repository.dart';
import '../data/ovam_repository.dart';

/// One-line switch between the backend and mock data (CLAUDE.md §8). The mock shares the auth
/// mock's backend, so a registration made here can log in there.
/// Logo bytes per `logo_url`; null when it cannot be loaded (the avatar then shows the initial).
final logoBytesProvider = FutureProvider.autoDispose.family<Uint8List?, String>((ref, url) async {
  try {
    return (await ref.watch(ovamRepositoryProvider).logo(url)).bytes;
  } catch (_) {
    return null;
  }
});

final ovamRepositoryProvider = Provider<OvamRepository>(
  (ref) => AppConfig.useMock
      ? MockOvamRepository(ref.watch(mockBackendProvider))
      : ApiOvamRepository(ref.watch(apiClientProvider), ref.watch(tokenStoreProvider)),
);
