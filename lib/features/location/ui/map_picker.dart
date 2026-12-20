import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/l10n/strings.dart';

/// Map with a pin and the reminder's circle. Tap to move the pin.
/// Tiles you have seen are cached for offline use (see TileCache).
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

  final MapController controller;
  final LatLng? point;
  final double radiusMeters;
  final ValueChanged<LatLng> onTap;
  final VoidCallback? onReady;
  final double height;

  @override
  Widget build(BuildContext context) {
    // The design's geofence green, on the map in both themes.
    const ring = Color(0xFF2E8B57);
    final p = point;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        height: height,
        child: FlutterMap(
          mapController: controller,
          options: MapOptions(
            initialCenter: p ?? fallbackCenter,
            initialZoom: p == null ? 2 : 16,
            onMapReady: onReady,
            onTap: (_, latLng) => onTap(latLng),
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.location_based_reminder',
            ),
            if (p != null)
              CircleLayer(
                circles: [
                  CircleMarker(
                    point: p,
                    radius: radiusMeters,
                    useRadiusInMeter: true,
                    color: ring.withValues(alpha: 0.16),
                    borderColor: ring,
                    borderStrokeWidth: 2,
                  ),
                ],
              ),
            if (p != null)
              MarkerLayer(
                markers: [
                  Marker(
                    point: p,
                    width: 26,
                    height: 26,
                    child: Container(
                      decoration: const BoxDecoration(color: Color(0xFF11402A), shape: BoxShape.circle),
                      alignment: Alignment.center,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(color: Color(0xFFCDEBD9), shape: BoxShape.circle),
                      ),
                    ),
                  ),
                ],
              ),
            SimpleAttributionLayer(
              builder: (context) => Text(
                S.of(context).mapAttribution,
                style: const TextStyle(fontSize: 10),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
