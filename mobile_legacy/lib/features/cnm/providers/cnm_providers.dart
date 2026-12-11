import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/config.dart';
import '../../auth/providers/auth_controller.dart';
import '../data/api_request_repository.dart';
import '../data/mock_request_repository.dart';
import '../data/mock_request_store.dart';
import '../data/request_repository.dart';

final mockRequestStoreProvider = Provider<MockRequestStore>((ref) => MockRequestStore(ref.watch(mockBackendProvider)));

/// One-line switch between the backend and mock data (CLAUDE.md §8).
final requestRepositoryProvider = Provider<RequestRepository>(
  (ref) => AppConfig.useMock ? MockRequestRepository(ref.watch(mockRequestStoreProvider)) : ApiRequestRepository(ref.watch(apiClientProvider)),
);
