import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/config.dart';
import '../../auth/providers/auth_controller.dart';
import '../../dcc/providers/dcc_providers.dart';
import '../data/admin_repository.dart';
import '../data/api_admin_repository.dart';
import '../data/mock_admin_repository.dart';
import '../data/mock_admin_store.dart';

final mockAdminStoreProvider = Provider<MockAdminStore>((ref) => MockAdminStore(ref.watch(mockBackendProvider), ref.watch(mockDonationStoreProvider)));

/// One-line switch between the backend and mock data (CLAUDE.md §8).
final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => AppConfig.useMock ? MockAdminRepository(ref.watch(mockAdminStoreProvider)) : ApiAdminRepository(ref.watch(apiClientProvider)),
);
