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
    final scheme = Theme.of(context).colorScheme;
    final p = point;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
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
                    color: scheme.primary.withValues(alpha: 0.18),
                    borderColor: scheme.primary,
                    borderStrokeWidth: 2,
                  ),
                ],
              ),
            if (p != null)
              MarkerLayer(
                markers: [
                  Marker(
                    point: p,
                    width: 44,
                    height: 44,
                    alignment: Alignment.topCenter,
                    child: Icon(Icons.location_pin, size: 44, color: scheme.error),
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
