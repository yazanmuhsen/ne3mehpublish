import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_client.dart';
import '../../../core/config.dart';
import '../../auth/providers/auth_controller.dart';
import '../data/api_offer_repository.dart';
import '../data/mock_offer_repository.dart';
import '../data/mock_offer_store.dart';
import '../data/offer_repository.dart';

/// The mock offers live next to the shared mock backend (sessions, accounts, clock).
final mockOfferStoreProvider = Provider<MockOfferStore>((ref) => MockOfferStore(ref.watch(mockBackendProvider)));

/// One-line switch between the backend and mock data (CLAUDE.md §8).
final offerRepositoryProvider = Provider<OfferRepository>(
  (ref) => AppConfig.useMock ? MockOfferRepository(ref.watch(mockOfferStoreProvider)) : ApiOfferRepository(ref.watch(apiClientProvider)),
);

/// "Now" for form feedback (UTC). The backend decides; in mock mode the mock backend's clock.
final offerNowProvider = Provider<DateTime Function()>(
  (ref) => AppConfig.useMock ? () => ref.read(mockBackendProvider).now : () => DateTime.now().toUtc(),
);

typedef DatePick = Future<DateTime?> Function(BuildContext context, {required DateTime initial, required DateTime first, required DateTime last});
typedef TimePick = Future<String?> Function(BuildContext context, {required String initial});

/// The system date picker (tests replace it).
final datePickerProvider = Provider<DatePick>((ref) => (context, {required initial, required first, required last}) =>
    showDatePicker(context: context, initialDate: initial, firstDate: first, lastDate: last));

/// The system time picker, as HH:MM (tests replace it).
final timePickerProvider = Provider<TimePick>((ref) => (context, {required initial}) async {
      final p = initial.split(':');
      final t = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1])),
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
      );
      if (t == null) return null;
      return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    });

/// A random UUID v4 for `client_request_id` (GR-08), kept for the life of one form.
String newClientRequestId() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  String h(int i) => b[i].toRadixString(16).padLeft(2, '0');
  final s = List.generate(16, h).join();
  return '${s.substring(0, 8)}-${s.substring(8, 12)}-${s.substring(12, 16)}-${s.substring(16, 20)}-${s.substring(20)}';
}
