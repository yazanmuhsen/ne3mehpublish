import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/config.dart';
import '../../aidm/providers/aidm_providers.dart';
import '../../auth/providers/auth_controller.dart';
import '../data/api_recognition_repository.dart';
import '../data/mock_recognition_repository.dart';
import '../data/mock_recognition_store.dart';
import '../data/recognition_repository.dart';

final mockRecognitionStoreProvider = Provider<MockRecognitionStore>(
  (ref) => MockRecognitionStore(ref.watch(mockBackendProvider), matches: ref.watch(mockMatchStoreProvider)),
);

/// One-line switch between the backend and mock data (CLAUDE.md §8).
final recognitionRepositoryProvider = Provider<RecognitionRepository>(
  (ref) => AppConfig.useMock
      ? MockRecognitionRepository(ref.watch(mockRecognitionStoreProvider))
      : ApiRecognitionRepository(ref.watch(apiClientProvider)),
);
