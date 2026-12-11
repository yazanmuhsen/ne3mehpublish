import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/form_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../providers/pickers.dart';

/// S2-M: OpenStreetMap with a movable pin, "Use my location", Confirm / Cancel (Q-12).
class MapPickerScreen extends StatefulWidget {
  const MapPickerScreen({super.key, this.initial});

  final GeoPoint? initial;

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  static const _amman = LatLng(31.9539, 35.9106);

  final _map = MapController();
  late LatLng _pin = widget.initial == null ? _amman : LatLng(widget.initial!.latitude, widget.initial!.longitude);
  bool _locating = false;
  String? _message;

  Future<void> _useMyLocation() async {
    final l = AppLocalizations.of(context);
    setState(() {
      _locating = true;
      _message = null;
    });
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        setState(() => _message = l.locationPermissionDenied);
        return;
      }
      final p = await Geolocator.getCurrentPosition();
      setState(() => _pin = LatLng(p.latitude, p.longitude));
      _map.move(_pin, 16);
    } catch (_) {
      setState(() => _message = l.locationPermissionDenied);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.mapTitle)),
      body: Column(
        children: [
          Expanded(
            child: FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: _pin,
                initialZoom: 14,
                onTap: (_, point) => setState(() => _pin = point),
              ),
              children: [
                TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.ne3meh.ne3meh'),
                MarkerLayer(markers: [
                  Marker(point: _pin, width: 48, height: 48, alignment: Alignment.topCenter, child: const Icon(Icons.location_pin, size: 48, color: Colors.red)),
                ]),
                const SimpleAttributionWidget(source: Text('OpenStreetMap contributors')),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(l.mapHint, textAlign: TextAlign.center),
                if (_message != null) ...[const SizedBox(height: 8), ErrorBanner(message: _message!)],
                const SizedBox(height: 12),
                BusyButton(label: l.useMyLocation, busy: _locating, outlined: true, icon: Icons.my_location, onPressed: _useMyLocation),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      key: const Key('map-confirm'),
                      onPressed: () => Navigator.pop(context, GeoPoint(_pin.latitude, _pin.longitude)),
                      child: Text(l.confirm),
                    ),
                  ),
                ]),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
