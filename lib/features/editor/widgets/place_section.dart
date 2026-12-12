import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../app/app_scope.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/section_card.dart';
import '../../location/ui/map_picker.dart';
import '../../location/ui/place_search_field.dart';
import '../../reminders/model/reminder.dart';
import 'time_window_editor.dart';

/// Where and when for a place reminder: search, map, radius, arrive/leave,
/// "every time" and active hours.
class PlaceSection extends StatelessWidget {
  const PlaceSection({
    super.key,
    required this.mapController,
    required this.point,
    required this.placeName,
    required this.radius,
    required this.trigger,
    required this.repeat,
    required this.window,
    required this.locating,
    required this.onPointChanged,
    required this.onPlaceNamed,
    required this.onRadiusChanged,
    required this.onTriggerChanged,
    required this.onRepeatChanged,
    required this.onWindowChanged,
    required this.onUseMyLocation,
    required this.onMapReady,
  });

  final MapController mapController;
  final LatLng? point;
  final TextEditingController placeName;
  final double radius;
  final TriggerType trigger;
  final bool repeat;
  final TimeWindow? window;
  final bool locating;
  final ValueChanged<LatLng> onPointChanged;
  final void Function(LatLng point, String name) onPlaceNamed;
  final ValueChanged<double> onRadiusChanged;
  final ValueChanged<TriggerType> onTriggerChanged;
  final ValueChanged<bool> onRepeatChanged;
  final ValueChanged<TimeWindow?> onWindowChanged;
  final VoidCallback onUseMyLocation;
  final VoidCallback onMapReady;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final pos = app.monitor.lastPosition;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          children: [
            PlaceSearchField(
              nearLat: point?.latitude ?? pos?.latitude,
              nearLng: point?.longitude ?? pos?.longitude,
              onSelected: (r) => onPlaceNamed(LatLng(r.latitude, r.longitude), r.name),
            ),
            const SizedBox(height: 12),
            MapPicker(
              controller: mapController,
              point: point,
              radiusMeters: radius,
              onTap: onPointChanged,
              onReady: onMapReady,
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(child: Text(s.tapMapHint, style: TextStyle(color: scheme.onSurfaceVariant))),
                TextButton.icon(
                  onPressed: locating ? null : onUseMyLocation,
                  icon: locating
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.my_location),
                  label: Text(s.useMyLocation),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: placeName,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: s.placeName, prefixIcon: const Icon(Icons.label_outline)),
            ),
            const SizedBox(height: 16),
            Text(s.radius(radius.round()), style: Theme.of(context).textTheme.titleSmall),
            Slider(
              value: radius,
              min: 50,
              max: 1000,
              divisions: 19,
              label: s.radius(radius.round()),
              onChanged: onRadiusChanged,
            ),
          ],
        ),
        const SizedBox(height: 12),
        SectionCard(
          children: [
            SegmentedButton<TriggerType>(
              segments: [
                ButtonSegment(value: TriggerType.arrive, icon: const Icon(Icons.login), label: Text(s.whenArrive)),
                ButtonSegment(value: TriggerType.leave, icon: const Icon(Icons.logout), label: Text(s.whenLeave)),
              ],
              selected: {trigger},
              onSelectionChanged: (v) => onTriggerChanged(v.first),
            ),
            const SizedBox(height: 4),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s.keepAfterDone),
              subtitle: Text(s.keepAfterDoneHint),
              value: repeat,
              onChanged: onRepeatChanged,
            ),
            TimeWindowEditor(value: window, onChanged: onWindowChanged),
          ],
        ),
      ],
    );
  }
}
