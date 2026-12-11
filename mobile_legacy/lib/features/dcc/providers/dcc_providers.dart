import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/config.dart';
import '../../auth/providers/auth_controller.dart';
import '../data/api_donation_repository.dart';
import '../data/donation_repository.dart';
import '../data/mock_donation_repository.dart';
import '../data/mock_donation_store.dart';

final mockDonationStoreProvider = Provider<MockDonationStore>((ref) => MockDonationStore(ref.watch(mockBackendProvider)));

/// One-line switch between the backend and mock data (CLAUDE.md §8).
final donationRepositoryProvider = Provider<DonationRepository>(
  (ref) => AppConfig.useMock ? MockDonationRepository(ref.watch(mockDonationStoreProvider)) : ApiDonationRepository(ref.watch(apiClientProvider)),
);
