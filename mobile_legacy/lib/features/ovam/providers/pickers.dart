import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../screens/map_picker_screen.dart';

/// A map point (BR-OVAM-04: latitude −90..90, longitude −180..180).
class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);

  final double latitude;
  final double longitude;
}

typedef FilePick = Future<PickedFile?> Function({required bool allowPdf});
typedef LocationPick = Future<GeoPoint?> Function(BuildContext context, GeoPoint? initial);

/// Opens the system file picker (PDF/JPG/PNG for documents, JPG/PNG for logos).
final filePickerProvider = Provider<FilePick>((ref) => ({required bool allowPdf}) async {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: allowPdf ? const ['pdf', 'jpg', 'jpeg', 'png'] : const ['jpg', 'jpeg', 'png'],
      );
      final f = files.firstOrNull;
      if (f == null) return null;
      return PickedFile(name: f.name, bytes: await f.xFile.readAsBytes());
    });

/// Opens S2-M (the OpenStreetMap pin picker).
final locationPickerProvider = Provider<LocationPick>((ref) => (context, initial) =>
    Navigator.of(context).push<GeoPoint>(MaterialPageRoute(builder: (_) => MapPickerScreen(initial: initial))));
