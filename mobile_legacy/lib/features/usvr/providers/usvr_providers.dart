import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/config.dart';
import '../../auth/providers/auth_controller.dart';
import '../data/api_volunteer_repository.dart';
import '../data/mock_volunteer_repository.dart';
import '../data/mock_volunteer_store.dart';
import '../data/volunteer_repository.dart';

final mockVolunteerStoreProvider = Provider<MockVolunteerStore>((ref) => MockVolunteerStore(ref.watch(mockBackendProvider)));

/// One-line switch between the backend and mock data (CLAUDE.md §8).
final volunteerRepositoryProvider = Provider<VolunteerRepository>(
  (ref) => AppConfig.useMock ? MockVolunteerRepository(ref.watch(mockVolunteerStoreProvider)) : ApiVolunteerRepository(ref.watch(apiClientProvider)),
);
