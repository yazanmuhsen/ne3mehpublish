import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/api/api_client.dart';
import '../../../core/config.dart';
import '../../auth/providers/auth_controller.dart';
import '../data/api_impact_repository.dart';
import '../data/impact_repository.dart';
import '../data/mock_impact_repository.dart';
import '../data/mock_impact_store.dart';

final mockImpactStoreProvider = Provider<MockImpactStore>((ref) => MockImpactStore(ref.watch(mockBackendProvider)));

/// One-line switch between the backend and mock data (CLAUDE.md §8).
final impactRepositoryProvider = Provider<ImpactRepository>(
  (ref) => AppConfig.useMock ? MockImpactRepository(ref.watch(mockImpactStoreProvider)) : ApiImpactRepository(ref.watch(apiClientProvider)),
);

/// D-32: hands a generated report to the phone's share sheet. Replaced in widget tests.
typedef ShareFile = Future<void> Function(List<int> bytes, String fileName, String mimeType);

final shareFileProvider = Provider<ShareFile>((ref) => (bytes, fileName, mimeType) async {
  await SharePlus.instance.share(ShareParams(files: [XFile.fromData(Uint8List.fromList(bytes), mimeType: mimeType, name: fileName)],
      fileNameOverrides: [fileName]));
});
