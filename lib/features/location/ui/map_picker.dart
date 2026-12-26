import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gm;
import 'package:latlong2/latlong.dart';

/// Lets the editor move the map once it is up.
class MapPickerController {
  gm.GoogleMapController? _map;

  Future<void> move(LatLng p, double zoom) async {
    await _map?.animateCamera(gm.CameraUpdate.newLatLngZoom(gm.LatLng(p.latitude, p.longitude), zoom));
  }

  void dispose() {
    _map?.dispose();
    _map = null;
  }
}

/// Google map with a pin and the reminder's circle. Tap to move the pin.
class MapPicker extends StatelessWidget {
  const MapPicker({
    super.key,
    required this.controller,
    required this.point,
    required this.radiusMeters,
    required this.onTap,
    this.onReady,
    this.height = 280,
  });

  /// Shown when nothing is picked and the location is unknown.
  static const fallbackCenter = LatLng(20, 0);

  final MapPickerController controller;
  final LatLng? point;
  final double radiusMeters;
  final ValueChanged<LatLng> onTap;
  final VoidCallback? onReady;
  final double height;

  // The design's geofence green, on the map in both themes.
  static const ringColor = Color(0xFF2E8B57);

  @override
  Widget build(BuildContext context) {
    final p = point;
    final at = p == null ? null : gm.LatLng(p.latitude, p.longitude);
    final start = at ?? gm.LatLng(fallbackCenter.latitude, fallbackCenter.longitude);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        height: height,
        child: gm.GoogleMap(
          initialCameraPosition: gm.CameraPosition(target: start, zoom: p == null ? 2 : 16),
          onMapCreated: (map) {
            controller._map = map;
            onReady?.call();
          },
          onTap: (ll) => onTap(LatLng(ll.latitude, ll.longitude)),
          style: dark ? darkStyle : null,
          // The map sits in a scrolling form: let it take drags and pinches.
          gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new)},
          rotateGesturesEnabled: false,
          tiltGesturesEnabled: false,
          zoomControlsEnabled: false,
          mapToolbarEnabled: false,
          myLocationButtonEnabled: false,
          compassEnabled: false,
          circles: {
            if (at != null)
              gm.Circle(
                circleId: const gm.CircleId('radius'),
                center: at,
                radius: radiusMeters,
                fillColor: ringColor.withValues(alpha: 0.16),
                strokeColor: ringColor,
                strokeWidth: 2,
              ),
          },
          markers: {
            if (at != null)
              gm.Marker(
                markerId: const gm.MarkerId('pin'),
                position: at,
                icon: gm.BitmapDescriptor.defaultMarkerWithHue(gm.BitmapDescriptor.hueGreen),
              ),
          },
        ),
      ),
    );
  }

  /// Google's standard "Night" look, so the map is not a white block in
  /// dark mode.
  static const darkStyle = '''
[
  {"elementType":"geometry","stylers":[{"color":"#242f3e"}]},
  {"elementType":"labels.text.stroke","stylers":[{"color":"#242f3e"}]},
  {"elementType":"labels.text.fill","stylers":[{"color":"#746855"}]},
  {"featureType":"administrative.locality","elementType":"labels.text.fill","stylers":[{"color":"#d59563"}]},
  {"featureType":"poi","elementType":"labels.text.fill","stylers":[{"color":"#d59563"}]},
  {"featureType":"poi.park","elementType":"geometry","stylers":[{"color":"#263c3f"}]},
  {"featureType":"poi.park","elementType":"labels.text.fill","stylers":[{"color":"#6b9a76"}]},
  {"featureType":"road","elementType":"geometry","stylers":[{"color":"#38414e"}]},
  {"featureType":"road","elementType":"geometry.stroke","stylers":[{"color":"#212a37"}]},
  {"featureType":"road","elementType":"labels.text.fill","stylers":[{"color":"#9ca5b3"}]},
  {"featureType":"road.highway","elementType":"geometry","stylers":[{"color":"#746855"}]},
  {"featureType":"road.highway","elementType":"geometry.stroke","stylers":[{"color":"#1f2835"}]},
  {"featureType":"road.highway","elementType":"labels.text.fill","stylers":[{"color":"#f3d19c"}]},
  {"featureType":"transit","elementType":"geometry","stylers":[{"color":"#2f3948"}]},
  {"featureType":"transit.station","elementType":"labels.text.fill","stylers":[{"color":"#d59563"}]},
  {"featureType":"water","elementType":"geometry","stylers":[{"color":"#17263c"}]},
  {"featureType":"water","elementType":"labels.text.fill","stylers":[{"color":"#515c6d"}]},
  {"featureType":"water","elementType":"labels.text.stroke","stylers":[{"color":"#17263c"}]}
]
''';
}
