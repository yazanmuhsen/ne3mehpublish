import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/config.dart';
import '../../auth/providers/auth_controller.dart';
import '../../dcm/providers/dcm_providers.dart';
import '../data/api_extraction_repository.dart';
import '../data/extraction_repository.dart';
import '../data/mock_extraction_repository.dart';
import '../data/mock_extraction_store.dart';

final mockExtractionStoreProvider = Provider<MockExtractionStore>(
  (ref) => MockExtractionStore(ref.watch(mockBackendProvider), ref.watch(mockOfferStoreProvider)),
);

/// One-line switch between the backend and mock data (CLAUDE.md §8).
final extractionRepositoryProvider = Provider<ExtractionRepository>(
  (ref) => AppConfig.useMock
      ? MockExtractionRepository(ref.watch(mockExtractionStoreProvider))
      : ApiExtractionRepository(ref.watch(apiClientProvider)),
);

/// How often an open extraction screen asks for the status while PROCESSING (SD §4: the app polls).
/// Null disables polling (widget tests refresh by hand).
final extractionPollProvider = Provider<Duration?>((ref) => const Duration(seconds: 2));
