import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/config.dart';
import '../../dcc/providers/dcc_providers.dart';
import '../data/api_review_repository.dart';
import '../data/mock_review_repository.dart';
import '../data/mock_review_store.dart';
import '../data/review_repository.dart';

final mockReviewStoreProvider = Provider<MockReviewStore>((ref) => MockReviewStore(ref.watch(mockDonationStoreProvider)));

/// One-line switch between the backend and mock data (CLAUDE.md §8).
final reviewRepositoryProvider = Provider<ReviewRepository>(
  (ref) => AppConfig.useMock ? MockReviewRepository(ref.watch(mockReviewStoreProvider)) : ApiReviewRepository(ref.watch(apiClientProvider)),
);
