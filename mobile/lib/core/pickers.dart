import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'theme.dart';
import 'widgets.dart';

/// A file the user picked: name and bytes.
typedef Picked = ({String name, List<int> bytes});

/// Opens the system file picker. Documents: PDF/JPG/PNG; images: JPG/PNG (GR-12).
Future<Picked?> pickFile({required bool pdf}) async {
  final files = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: pdf ? const ['pdf', 'jpg', 'jpeg', 'png'] : const ['jpg', 'jpeg', 'png'],
  );
  final f = files.firstOrNull;
  if (f == null) return null;
  return (name: f.name, bytes: await f.xFile.readAsBytes());
}

/// Opens the map and returns the pin the user chose (latitude, longitude).
Future<(double, double)?> pickPin(BuildContext c, {(double, double)? initial}) =>
    Navigator.of(c).push<(double, double)>(MaterialPageRoute(builder: (_) => MapPinScreen(initial: initial)));

/// Map pin picker (OpenStreetMap). Tap the map to move the pin.
class MapPinScreen extends StatefulWidget {
  final (double, double)? initial;
  const MapPinScreen({super.key, this.initial});

  @override
  State<MapPinScreen> createState() => _MapPinScreenState();
}

class _MapPinScreenState extends State<MapPinScreen> {
  // Default: the centre of Amman.
  late LatLng _pin = LatLng(widget.initial?.$1 ?? 31.9539, widget.initial?.$2 ?? 35.9106);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.paper,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 12),
              child: Row(children: [
                RoundIcon(
                  icon: Icons.arrow_back_ios_new_rounded,
                  label: tr(context, 'Back', 'رجوع'),
                  onTap: () => Navigator.of(context).maybePop(),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(tr(context, 'Map pin', 'الموقع على الخريطة'), style: F.display(context, size: 28))),
              ]),
            ),
            Expanded(
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: _pin,
                  initialZoom: 14,
                  onTap: (_, p) => setState(() => _pin = p),
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.ne3meh.ne3meh',
                  ),
                  MarkerLayer(markers: [
                    Marker(
                      point: _pin,
                      width: 48,
                      height: 48,
                      alignment: Alignment.topCenter,
                      child: const Icon(Icons.location_on_rounded, size: 48, color: C.gold),
                    ),
                  ]),
                  const SimpleAttributionWidget(source: Text('OpenStreetMap contributors')),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(tr(context, 'Tap the map to move the pin.', 'اضغط على الخريطة لتحريك الموقع.'),
                    textAlign: TextAlign.center, style: F.body(context, size: 12.5, color: C.muted)),
                const SizedBox(height: 10),
                Btn(tr(context, 'Use this pin', 'استخدم هذا الموقع'),
                    onTap: () => Navigator.pop(context, (_pin.latitude, _pin.longitude))),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}
