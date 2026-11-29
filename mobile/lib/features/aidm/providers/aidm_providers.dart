import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/config.dart';
import '../../auth/providers/auth_controller.dart';
import '../data/api_match_repository.dart';
import '../data/match_repository.dart';
import '../data/mock_match_repository.dart';
import '../data/mock_match_store.dart';

final mockMatchStoreProvider = Provider<MockMatchStore>((ref) => MockMatchStore(ref.watch(mockBackendProvider)));

/// One-line switch between the backend and mock data (CLAUDE.md §8).
final matchRepositoryProvider = Provider<MatchRepository>(
  (ref) => AppConfig.useMock ? MockMatchRepository(ref.watch(mockMatchStoreProvider)) : ApiMatchRepository(ref.watch(apiClientProvider)),
);
