import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/config.dart';
import '../../dcc/providers/dcc_providers.dart';
import '../data/api_thc_repository.dart';
import '../data/mock_thc_repository.dart';
import '../data/thc_repository.dart';

/// One-line switch between the backend and mock data (CLAUDE.md §8). The mock shares 2.6's donation store.
final thcRepositoryProvider = Provider<ThcRepository>(
  (ref) => AppConfig.useMock ? MockThcRepository(ref.watch(mockDonationStoreProvider)) : ApiThcRepository(ref.watch(apiClientProvider)),
);
